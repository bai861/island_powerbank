import pymysql
from flask import Blueprint, flash, redirect, render_template, request, url_for

from .db import execute, fetch_all, fetch_one, get_connection

bp = Blueprint("main", __name__)


def db_error_message(exc):
    text = str(exc)
    if isinstance(exc, pymysql.err.IntegrityError):
        if "Duplicate entry" in text and "station_name" in text:
            return "站点名称已存在，请换一个名称后再新增"
        if "Duplicate entry" in text and "serial_no" in text:
            return "设备编号已存在，请换一个编号"
        if "foreign key constraint" in text.lower():
            return "关联数据正在被使用，不能直接删除或修改"
    if "容量不足" in text:
        return "目标站点容量不足，不能归还或投放设备"
    if "不可租借" in text:
        return "该充电宝当前不可租借"
    if "未归还订单" in text:
        return "该用户已有未归还订单，请先归还"
    return "操作失败：" + text


def option_data():
    return {
        "stations": fetch_all("SELECT station_id, station_name FROM stations ORDER BY station_id"),
        "users": fetch_all("SELECT user_id, real_name, role_id FROM users ORDER BY role_id, real_name"),
        "powerbanks": fetch_all(
            "SELECT powerbank_id, serial_no, status FROM powerbanks ORDER BY serial_no"
        ),
    }


@bp.app_context_processor
def inject_now():
    return {"system_name": "海岛低碳共享充电宝巡检与碳积分管理系统"}


@bp.route("/")
def dashboard():
    stats = {
        "stations": fetch_one("SELECT COUNT(*) AS value FROM stations")["value"],
        "devices": fetch_one("SELECT COUNT(*) AS value FROM powerbanks")["value"],
        "in_station": fetch_one("SELECT COUNT(*) AS value FROM powerbanks WHERE station_id IS NOT NULL")["value"],
        "renting": fetch_one("SELECT COUNT(*) AS value FROM rental_orders WHERE status='租借中'")["value"],
        "today_orders": fetch_one(
            "SELECT COUNT(*) AS value FROM rental_orders WHERE DATE(start_time)=CURDATE()"
        )["value"],
        "carbon": fetch_one(
            "SELECT COALESCE(SUM(carbon_saved),0) AS value FROM station_daily_metrics"
        )["value"],
        "low_battery": fetch_one(
            "SELECT COUNT(*) AS value FROM powerbanks WHERE battery_level < 25 OR status='低电量'"
        )["value"],
        "tickets": fetch_one(
            "SELECT COUNT(*) AS value FROM repair_tickets WHERE status IN ('待处理','处理中')"
        )["value"],
    }
    stations = fetch_all("SELECT * FROM v_station_operation ORDER BY station_id")
    alerts = fetch_all(
        """
        SELECT a.*, s.station_name, p.serial_no
        FROM operation_alerts a
        LEFT JOIN stations s ON s.station_id=a.station_id
        LEFT JOIN powerbanks p ON p.powerbank_id=a.powerbank_id
        ORDER BY a.handled ASC, a.created_at DESC
        LIMIT 8
        """
    )
    return render_template("dashboard.html", stats=stats, stations=stations, alerts=alerts)


@bp.route("/stations", methods=["GET", "POST"])
def stations():
    if request.method == "POST":
        try:
            execute(
                """
                INSERT INTO stations(station_name, island_area, location_detail, capacity, manager_id, status)
                VALUES (%s,%s,%s,%s,%s,%s)
                """,
                (
                    request.form["station_name"],
                    request.form["island_area"],
                    request.form["location_detail"],
                    request.form["capacity"],
                    request.form.get("manager_id") or None,
                    request.form["status"],
                ),
            )
            flash("站点已新增，空槽数量已按容量自动初始化")
        except pymysql.MySQLError as exc:
            flash(db_error_message(exc))
        return redirect(url_for("main.stations"))

    rows = fetch_all(
        """
        SELECT v.*, u.real_name AS manager_name
        FROM v_station_operation v
        LEFT JOIN stations s ON s.station_id=v.station_id
        LEFT JOIN users u ON u.user_id=s.manager_id
        ORDER BY v.station_id
        """
    )
    return render_template("stations.html", rows=rows, opts=option_data())


@bp.route("/stations/<int:station_id>/delete", methods=["POST"])
def delete_station(station_id):
    try:
        execute("DELETE FROM stations WHERE station_id=%s", (station_id,))
        flash("站点已删除")
    except pymysql.MySQLError as exc:
        flash(db_error_message(exc))
    return redirect(url_for("main.stations"))


@bp.route("/devices", methods=["GET", "POST"])
def devices():
    if request.method == "POST":
        try:
            execute(
                """
                INSERT INTO powerbanks(serial_no, station_id, battery_level, health_score, status, purchase_date)
                VALUES (%s,%s,%s,%s,%s,%s)
                """,
                (
                    request.form["serial_no"],
                    request.form.get("station_id") or None,
                    request.form["battery_level"],
                    request.form["health_score"],
                    request.form["status"],
                    request.form["purchase_date"],
                ),
            )
            flash("设备已入库，所属站点当前设备数和空槽已自动联动")
        except pymysql.MySQLError as exc:
            flash(db_error_message(exc))
        return redirect(url_for("main.devices"))

    status = request.args.get("status", "")
    where = "WHERE p.status=%s" if status else ""
    args = (status,) if status else ()
    rows = fetch_all(
        f"""
        SELECT p.*, s.station_name
        FROM powerbanks p LEFT JOIN stations s ON s.station_id=p.station_id
        {where}
        ORDER BY p.status, p.station_id, p.serial_no
        """,
        args,
    )
    return render_template("devices.html", rows=rows, status=status, opts=option_data())


@bp.route("/orders", methods=["GET"])
def orders():
    users = fetch_all("SELECT user_id, real_name, role_id FROM users ORDER BY role_id, user_id")
    selected_user_id = request.args.get("user_id", type=int)
    if not selected_user_id and users:
        selected_user_id = users[0]["user_id"]

    station_rows = fetch_all("SELECT * FROM v_station_operation ORDER BY station_id")
    rentable_rows = fetch_all(
        """
        SELECT p.powerbank_id, p.serial_no, p.station_id, p.battery_level, p.health_score,
               s.station_name, s.island_area
        FROM powerbanks p
        JOIN stations s ON s.station_id=p.station_id
        WHERE p.status='可租借' AND p.battery_level >= 20 AND s.status <> '停用'
        ORDER BY s.station_id, p.serial_no
        """
    )
    available_by_station = {}
    for device in rentable_rows:
        available_by_station.setdefault(device["station_id"], []).append(device)

    current_orders = fetch_all(
        """
        SELECT o.*, u.real_name, p.serial_no, ss.station_name AS start_station
        FROM rental_orders o
        JOIN users u ON u.user_id=o.user_id
        JOIN powerbanks p ON p.powerbank_id=o.powerbank_id
        JOIN stations ss ON ss.station_id=o.start_station_id
        WHERE o.user_id=%s AND o.status='租借中'
        ORDER BY o.start_time DESC
        """,
        (selected_user_id,),
    )
    history = fetch_all(
        """
        SELECT o.*, u.real_name, p.serial_no, ss.station_name AS start_station, es.station_name AS end_station
        FROM rental_orders o
        JOIN users u ON u.user_id=o.user_id
        JOIN powerbanks p ON p.powerbank_id=o.powerbank_id
        JOIN stations ss ON ss.station_id=o.start_station_id
        LEFT JOIN stations es ON es.station_id=o.end_station_id
        ORDER BY o.order_id DESC
        LIMIT 30
        """
    )
    return render_template(
        "orders.html",
        users=users,
        selected_user_id=selected_user_id,
        station_rows=station_rows,
        available_by_station=available_by_station,
        current_orders=current_orders,
        history=history,
        opts=option_data(),
    )


@bp.route("/orders/borrow", methods=["POST"])
def borrow_order():
    user_id = request.form["user_id"]
    powerbank_id = request.form["powerbank_id"]
    with get_connection() as conn:
        try:
            with conn.cursor() as cursor:
                cursor.callproc("sp_borrow_powerbank", (user_id, powerbank_id))
            conn.commit()
            flash("借出成功：系统已自动读取设备所在站点，并联动扣减该站点当前设备数")
        except Exception as exc:
            conn.rollback()
            flash(db_error_message(exc))
    return redirect(url_for("main.orders", user_id=user_id))


@bp.route("/orders/<int:order_id>/finish", methods=["POST"])
def finish_order(order_id):
    user_id = request.form.get("user_id")
    end_station_id = request.form["end_station_id"]
    with get_connection() as conn:
        try:
            with conn.cursor() as cursor:
                cursor.callproc("sp_finish_rental", (order_id, end_station_id))
            conn.commit()
            flash("归还成功：目标站点当前设备数、空槽、订单费用、减碳量和积分已自动联动")
        except Exception as exc:
            conn.rollback()
            flash(db_error_message(exc))
    return redirect(url_for("main.orders", user_id=user_id))


@bp.route("/tickets", methods=["GET", "POST"])
def tickets():
    if request.method == "POST":
        with get_connection() as conn:
            try:
                with conn.cursor() as cursor:
                    cursor.callproc(
                        "sp_create_repair_ticket",
                        (
                            request.form["powerbank_id"],
                            request.form["reporter_id"],
                            request.form["fault_type"],
                            request.form["priority"],
                            request.form["description"],
                        ),
                    )
                conn.commit()
                flash("维修工单已创建，触发器已将设备设为维修中")
            except Exception as exc:
                conn.rollback()
                flash(db_error_message(exc))
        return redirect(url_for("main.tickets"))

    rows = fetch_all(
        """
        SELECT t.*, p.serial_no, s.station_name, u.real_name AS reporter
        FROM repair_tickets t
        JOIN powerbanks p ON p.powerbank_id=t.powerbank_id
        JOIN stations s ON s.station_id=t.station_id
        JOIN users u ON u.user_id=t.reporter_id
        ORDER BY FIELD(t.status,'待处理','处理中','已完成','已关闭'), t.created_at DESC
        """
    )
    return render_template("tickets.html", rows=rows, opts=option_data())


@bp.route("/tickets/<int:ticket_id>/finish", methods=["POST"])
def finish_ticket(ticket_id):
    try:
        execute("UPDATE repair_tickets SET status='已完成', finished_at=NOW() WHERE ticket_id=%s", (ticket_id,))
        flash("工单已完成，触发器已恢复设备状态")
    except pymysql.MySQLError as exc:
        flash(db_error_message(exc))
    return redirect(url_for("main.tickets"))


@bp.route("/carbon")
def carbon():
    accounts = fetch_all("SELECT * FROM v_user_carbon_account ORDER BY carbon_points DESC")
    ledger = fetch_all(
        """
        SELECT l.*, u.real_name, o.order_id
        FROM carbon_ledger l
        JOIN users u ON u.user_id=l.user_id
        LEFT JOIN rental_orders o ON o.order_id=l.order_id
        ORDER BY l.created_at DESC
        LIMIT 50
        """
    )
    return render_template("carbon.html", accounts=accounts, ledger=ledger)


@bp.route("/reports")
def reports():
    low = fetch_all("SELECT * FROM v_low_battery_devices ORDER BY battery_level ASC")
    operation = fetch_all("SELECT * FROM v_station_operation ORDER BY station_id")
    daily = fetch_all(
        """
        SELECT m.*, s.station_name
        FROM station_daily_metrics m JOIN stations s ON s.station_id=m.station_id
        ORDER BY m.metric_date DESC, m.revenue DESC
        """
    )
    return render_template("reports.html", low=low, operation=operation, daily=daily)
