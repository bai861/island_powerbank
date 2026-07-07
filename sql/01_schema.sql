DROP DATABASE IF EXISTS island_powerbank;
CREATE DATABASE island_powerbank DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE island_powerbank;

CREATE TABLE roles (
    role_id INT PRIMARY KEY AUTO_INCREMENT,
    role_name VARCHAR(30) NOT NULL UNIQUE,
    description VARCHAR(200)
) ENGINE=InnoDB;

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    role_id INT NOT NULL,
    real_name VARCHAR(40) NOT NULL,
    phone VARCHAR(20) NOT NULL UNIQUE,
    password_hash VARCHAR(128) NOT NULL DEFAULT 'demo',
    carbon_points INT NOT NULL DEFAULT 0,
    credit_score INT NOT NULL DEFAULT 100,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles(role_id),
    CONSTRAINT ck_users_credit CHECK (credit_score BETWEEN 0 AND 100),
    CONSTRAINT ck_users_points CHECK (carbon_points >= 0)
) ENGINE=InnoDB;

CREATE TABLE stations (
    station_id INT PRIMARY KEY AUTO_INCREMENT,
    station_name VARCHAR(80) NOT NULL UNIQUE,
    island_area VARCHAR(60) NOT NULL,
    location_detail VARCHAR(160) NOT NULL,
    capacity INT NOT NULL,
    available_slots INT NOT NULL DEFAULT 0,
    manager_id INT,
    status ENUM('运营中','维护中','停用') NOT NULL DEFAULT '运营中',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_stations_manager FOREIGN KEY (manager_id) REFERENCES users(user_id),
    CONSTRAINT ck_station_capacity CHECK (capacity > 0),
    CONSTRAINT ck_station_slots CHECK (available_slots >= 0)
) ENGINE=InnoDB;

CREATE TABLE powerbanks (
    powerbank_id INT PRIMARY KEY AUTO_INCREMENT,
    serial_no VARCHAR(40) NOT NULL UNIQUE,
    station_id INT,
    battery_level INT NOT NULL DEFAULT 100,
    health_score INT NOT NULL DEFAULT 100,
    status ENUM('可租借','租借中','低电量','维修中','报废') NOT NULL DEFAULT '可租借',
    purchase_date DATE NOT NULL,
    last_seen_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_powerbanks_station FOREIGN KEY (station_id) REFERENCES stations(station_id),
    CONSTRAINT ck_powerbank_battery CHECK (battery_level BETWEEN 0 AND 100),
    CONSTRAINT ck_powerbank_health CHECK (health_score BETWEEN 0 AND 100),
    CONSTRAINT ck_powerbank_station_status CHECK (
        (status = '租借中' AND station_id IS NULL) OR
        (status <> '租借中' AND station_id IS NOT NULL)
    )
) ENGINE=InnoDB;

CREATE TABLE rental_orders (
    order_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    powerbank_id INT NOT NULL,
    start_station_id INT NOT NULL,
    end_station_id INT,
    start_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    end_time DATETIME,
    fee DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    carbon_saved DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    status ENUM('租借中','已归还','异常') NOT NULL DEFAULT '租借中',
    CONSTRAINT fk_orders_user FOREIGN KEY (user_id) REFERENCES users(user_id),
    CONSTRAINT fk_orders_powerbank FOREIGN KEY (powerbank_id) REFERENCES powerbanks(powerbank_id),
    CONSTRAINT fk_orders_start_station FOREIGN KEY (start_station_id) REFERENCES stations(station_id),
    CONSTRAINT fk_orders_end_station FOREIGN KEY (end_station_id) REFERENCES stations(station_id)
) ENGINE=InnoDB;

CREATE TABLE inspections (
    inspection_id INT PRIMARY KEY AUTO_INCREMENT,
    station_id INT NOT NULL,
    inspector_id INT NOT NULL,
    inspection_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    weather VARCHAR(30) NOT NULL,
    device_count INT NOT NULL,
    low_battery_count INT NOT NULL DEFAULT 0,
    abnormal_count INT NOT NULL DEFAULT 0,
    note VARCHAR(300),
    CONSTRAINT fk_inspections_station FOREIGN KEY (station_id) REFERENCES stations(station_id),
    CONSTRAINT fk_inspections_user FOREIGN KEY (inspector_id) REFERENCES users(user_id),
    CONSTRAINT ck_inspection_counts CHECK (device_count >= 0 AND low_battery_count >= 0 AND abnormal_count >= 0)
) ENGINE=InnoDB;

CREATE TABLE repair_tickets (
    ticket_id INT PRIMARY KEY AUTO_INCREMENT,
    powerbank_id INT NOT NULL,
    station_id INT NOT NULL,
    reporter_id INT NOT NULL,
    fault_type ENUM('电量异常','外壳破损','无法归还','离线','其他') NOT NULL,
    priority ENUM('低','中','高','紧急') NOT NULL DEFAULT '中',
    status ENUM('待处理','处理中','已完成','已关闭') NOT NULL DEFAULT '待处理',
    description VARCHAR(300) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at DATETIME,
    CONSTRAINT fk_tickets_powerbank FOREIGN KEY (powerbank_id) REFERENCES powerbanks(powerbank_id),
    CONSTRAINT fk_tickets_station FOREIGN KEY (station_id) REFERENCES stations(station_id),
    CONSTRAINT fk_tickets_reporter FOREIGN KEY (reporter_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

CREATE TABLE carbon_ledger (
    ledger_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    order_id INT,
    change_points INT NOT NULL,
    reason VARCHAR(160) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ledger_user FOREIGN KEY (user_id) REFERENCES users(user_id),
    CONSTRAINT fk_ledger_order FOREIGN KEY (order_id) REFERENCES rental_orders(order_id)
) ENGINE=InnoDB;

CREATE TABLE operation_alerts (
    alert_id INT PRIMARY KEY AUTO_INCREMENT,
    station_id INT,
    powerbank_id INT,
    alert_type ENUM('低电量','容量不足','设备离线','维修超时','库存过载') NOT NULL,
    alert_level ENUM('提示','一般','严重') NOT NULL DEFAULT '一般',
    message VARCHAR(240) NOT NULL,
    handled TINYINT(1) NOT NULL DEFAULT 0,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_alert_station FOREIGN KEY (station_id) REFERENCES stations(station_id),
    CONSTRAINT fk_alert_powerbank FOREIGN KEY (powerbank_id) REFERENCES powerbanks(powerbank_id)
) ENGINE=InnoDB;

CREATE TABLE station_daily_metrics (
    metric_date DATE NOT NULL,
    station_id INT NOT NULL,
    rental_count INT NOT NULL DEFAULT 0,
    return_count INT NOT NULL DEFAULT 0,
    revenue DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    carbon_saved DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (metric_date, station_id),
    CONSTRAINT fk_metrics_station FOREIGN KEY (station_id) REFERENCES stations(station_id)
) ENGINE=InnoDB;

CREATE INDEX idx_station_area_status ON stations(island_area, status);
CREATE INDEX idx_powerbank_station_status ON powerbanks(station_id, status);
CREATE INDEX idx_powerbank_battery ON powerbanks(battery_level);
CREATE INDEX idx_order_user_status ON rental_orders(user_id, status);
CREATE INDEX idx_order_status_time ON rental_orders(status, start_time);
CREATE INDEX idx_ticket_status_priority ON repair_tickets(status, priority);
CREATE INDEX idx_ledger_user_time ON carbon_ledger(user_id, created_at);

DELIMITER //

CREATE TRIGGER trg_station_before_insert
BEFORE INSERT ON stations
FOR EACH ROW
BEGIN
    SET NEW.available_slots = NEW.capacity;
END//

CREATE TRIGGER trg_station_before_update
BEFORE UPDATE ON stations
FOR EACH ROW
BEGIN
    DECLARE v_device_count INT DEFAULT 0;
    SELECT COUNT(*) INTO v_device_count FROM powerbanks WHERE station_id = OLD.station_id;
    IF NEW.capacity < v_device_count THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '站点容量不能小于当前在站设备数';
    END IF;
    SET NEW.available_slots = NEW.capacity - v_device_count;
END//

CREATE TRIGGER trg_powerbank_before_insert
BEFORE INSERT ON powerbanks
FOR EACH ROW
BEGIN
    DECLARE v_capacity INT DEFAULT 0;
    DECLARE v_device_count INT DEFAULT 0;
    DECLARE v_station_status VARCHAR(10);

    IF NEW.status = '租借中' AND NEW.station_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '租借中设备不能绑定站点';
    END IF;
    IF NEW.status <> '租借中' AND NEW.station_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '非租借中设备必须绑定站点';
    END IF;
    IF NEW.status = '可租借' AND NEW.battery_level < 20 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '低电量设备不能设为可租借';
    END IF;
    IF NEW.station_id IS NOT NULL THEN
        SELECT capacity, status INTO v_capacity, v_station_status FROM stations WHERE station_id = NEW.station_id;
        IF v_station_status = '停用' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '停用站点不能投放设备';
        END IF;
        SELECT COUNT(*) INTO v_device_count FROM powerbanks WHERE station_id = NEW.station_id;
        IF v_device_count >= v_capacity THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '站点容量不足，不能继续投放设备';
        END IF;
    END IF;
END//

CREATE TRIGGER trg_powerbank_after_insert
AFTER INSERT ON powerbanks
FOR EACH ROW
BEGIN
    IF NEW.station_id IS NOT NULL THEN
        UPDATE stations SET available_slots = GREATEST(0, available_slots - 1)
        WHERE station_id = NEW.station_id;
    END IF;
END//

CREATE TRIGGER trg_powerbank_before_update
BEFORE UPDATE ON powerbanks
FOR EACH ROW
BEGIN
    DECLARE v_capacity INT DEFAULT 0;
    DECLARE v_device_count INT DEFAULT 0;
    DECLARE v_station_status VARCHAR(10);

    IF NEW.status = '租借中' AND NEW.station_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '租借中设备不能绑定站点';
    END IF;
    IF NEW.status <> '租借中' AND NEW.station_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '非租借中设备必须绑定站点';
    END IF;
    IF NEW.status = '可租借' AND NEW.battery_level < 20 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '低电量设备不能设为可租借';
    END IF;
    IF NEW.station_id IS NOT NULL AND (OLD.station_id IS NULL OR OLD.station_id <> NEW.station_id) THEN
        SELECT capacity, status INTO v_capacity, v_station_status FROM stations WHERE station_id = NEW.station_id;
        IF v_station_status = '停用' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '停用站点不能接收设备';
        END IF;
        SELECT COUNT(*) INTO v_device_count FROM powerbanks WHERE station_id = NEW.station_id;
        IF v_device_count >= v_capacity THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '归还失败：目标站点容量不足';
        END IF;
    END IF;
END//

CREATE TRIGGER trg_powerbank_after_update
AFTER UPDATE ON powerbanks
FOR EACH ROW
BEGIN
    IF OLD.station_id IS NOT NULL AND (NEW.station_id IS NULL OR OLD.station_id <> NEW.station_id) THEN
        UPDATE stations SET available_slots = LEAST(capacity, available_slots + 1)
        WHERE station_id = OLD.station_id;
    END IF;
    IF NEW.station_id IS NOT NULL AND (OLD.station_id IS NULL OR OLD.station_id <> NEW.station_id) THEN
        UPDATE stations SET available_slots = GREATEST(0, available_slots - 1)
        WHERE station_id = NEW.station_id;
    END IF;
END//

CREATE TRIGGER trg_ledger_after_insert
AFTER INSERT ON carbon_ledger
FOR EACH ROW
BEGIN
    UPDATE users
    SET carbon_points = GREATEST(0, carbon_points + NEW.change_points)
    WHERE user_id = NEW.user_id;
END//

CREATE TRIGGER trg_ticket_after_insert
AFTER INSERT ON repair_tickets
FOR EACH ROW
BEGIN
    UPDATE powerbanks SET status = '维修中' WHERE powerbank_id = NEW.powerbank_id;
END//

CREATE TRIGGER trg_ticket_after_update
AFTER UPDATE ON repair_tickets
FOR EACH ROW
BEGIN
    IF OLD.status <> '已完成' AND NEW.status = '已完成' THEN
        UPDATE powerbanks
        SET status = IF(battery_level < 20, '低电量', '可租借'),
            health_score = LEAST(100, health_score + 5),
            last_seen_at = NOW()
        WHERE powerbank_id = NEW.powerbank_id;
    END IF;
END//

CREATE PROCEDURE sp_borrow_powerbank(
    IN p_user_id INT,
    IN p_powerbank_id INT
)
BEGIN
    DECLARE v_station_id INT;
    DECLARE v_status VARCHAR(10);
    DECLARE v_battery INT;
    DECLARE v_open_order_count INT DEFAULT 0;

    SELECT station_id, status, battery_level
    INTO v_station_id, v_status, v_battery
    FROM powerbanks
    WHERE powerbank_id = p_powerbank_id
    FOR UPDATE;

    IF v_station_id IS NULL OR v_status <> '可租借' OR v_battery < 20 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '该充电宝当前不可租借';
    END IF;

    SELECT COUNT(*) INTO v_open_order_count
    FROM rental_orders
    WHERE user_id = p_user_id AND status = '租借中';
    IF v_open_order_count >= 2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '该用户已有未归还订单，请先归还';
    END IF;

    INSERT INTO rental_orders(user_id, powerbank_id, start_station_id)
    VALUES (p_user_id, p_powerbank_id, v_station_id);

    UPDATE powerbanks
    SET station_id = NULL,
        status = '租借中',
        last_seen_at = NOW()
    WHERE powerbank_id = p_powerbank_id;

    INSERT INTO station_daily_metrics(metric_date, station_id, rental_count)
    VALUES (CURDATE(), v_station_id, 1)
    ON DUPLICATE KEY UPDATE rental_count = rental_count + 1;
END//

CREATE PROCEDURE sp_finish_rental(
    IN p_order_id INT,
    IN p_end_station_id INT
)
BEGIN
    DECLARE v_start DATETIME;
    DECLARE v_user_id INT;
    DECLARE v_powerbank_id INT;
    DECLARE v_minutes INT;
    DECLARE v_new_battery INT;
    DECLARE v_new_status VARCHAR(10);
    DECLARE v_fee DECIMAL(10,2);
    DECLARE v_carbon DECIMAL(10,2);
    DECLARE v_station_status VARCHAR(10);
    DECLARE v_capacity INT;
    DECLARE v_device_count INT;
    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '订单不存在或已归还';
    END;

    SELECT user_id, powerbank_id, start_time
    INTO v_user_id, v_powerbank_id, v_start
    FROM rental_orders
    WHERE order_id = p_order_id AND status = '租借中'
    FOR UPDATE;

    SELECT capacity, status INTO v_capacity, v_station_status FROM stations WHERE station_id = p_end_station_id;
    IF v_station_status = '停用' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '停用站点不能归还';
    END IF;
    SELECT COUNT(*) INTO v_device_count FROM powerbanks WHERE station_id = p_end_station_id;
    IF v_device_count >= v_capacity THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '归还失败：目标站点容量不足';
    END IF;

    SET v_minutes = GREATEST(1, TIMESTAMPDIFF(MINUTE, v_start, NOW()));
    SET v_fee = ROUND(1.50 + CEIL(v_minutes / 30) * 1.20, 2);
    SET v_carbon = ROUND(v_minutes * 0.18, 2);

    SELECT GREATEST(5, battery_level - CEIL(v_minutes / 30)) INTO v_new_battery
    FROM powerbanks WHERE powerbank_id = v_powerbank_id;
    SET v_new_status = IF(v_new_battery < 20, '低电量', '可租借');

    UPDATE rental_orders
    SET end_station_id = p_end_station_id,
        end_time = NOW(),
        fee = v_fee,
        carbon_saved = v_carbon,
        status = '已归还'
    WHERE order_id = p_order_id;

    UPDATE powerbanks
    SET station_id = p_end_station_id,
        battery_level = v_new_battery,
        status = v_new_status,
        last_seen_at = NOW()
    WHERE powerbank_id = v_powerbank_id;

    INSERT INTO carbon_ledger(user_id, order_id, change_points, reason)
    VALUES (v_user_id, p_order_id, FLOOR(v_carbon), '归还充电宝获得低碳积分');

    INSERT INTO station_daily_metrics(metric_date, station_id, return_count, revenue, carbon_saved)
    VALUES (CURDATE(), p_end_station_id, 1, v_fee, v_carbon)
    ON DUPLICATE KEY UPDATE
        return_count = return_count + 1,
        revenue = revenue + v_fee,
        carbon_saved = carbon_saved + v_carbon;
END//

CREATE PROCEDURE sp_create_repair_ticket(
    IN p_powerbank_id INT,
    IN p_reporter_id INT,
    IN p_fault_type VARCHAR(20),
    IN p_priority VARCHAR(10),
    IN p_description VARCHAR(300)
)
BEGIN
    DECLARE v_station_id INT;
    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '设备不存在';
    END;

    SELECT station_id INTO v_station_id FROM powerbanks WHERE powerbank_id = p_powerbank_id;
    IF v_station_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '租借中的设备不能直接创建站点维修单';
    END IF;

    INSERT INTO repair_tickets(powerbank_id, station_id, reporter_id, fault_type, priority, description)
    VALUES (p_powerbank_id, v_station_id, p_reporter_id, p_fault_type, p_priority, p_description);
END//

DELIMITER ;

CREATE VIEW v_station_operation AS
SELECT
    s.station_id,
    s.station_name,
    s.island_area,
    s.location_detail,
    s.capacity,
    s.available_slots,
    s.status,
    COALESCE(p.device_total, 0) AS device_total,
    COALESCE(p.rentable_count, 0) AS rentable_count,
    COALESCE(r.renting_count, 0) AS renting_count,
    COALESCE(p.low_battery_count, 0) AS low_battery_count,
    COALESCE(p.avg_battery, 0) AS avg_battery,
    COALESCE(m.rental_count, 0) AS rental_count,
    COALESCE(m.return_count, 0) AS return_count,
    COALESCE(m.revenue, 0) AS revenue,
    COALESCE(m.carbon_saved, 0) AS carbon_saved
FROM stations s
LEFT JOIN (
    SELECT
        station_id,
        COUNT(*) AS device_total,
        SUM(status = '可租借') AS rentable_count,
        SUM(status = '低电量') AS low_battery_count,
        ROUND(AVG(battery_level), 1) AS avg_battery
    FROM powerbanks
    WHERE station_id IS NOT NULL
    GROUP BY station_id
) p ON p.station_id = s.station_id
LEFT JOIN (
    SELECT start_station_id AS station_id, COUNT(*) AS renting_count
    FROM rental_orders
    WHERE status = '租借中'
    GROUP BY start_station_id
) r ON r.station_id = s.station_id
LEFT JOIN (
    SELECT
        station_id,
        SUM(rental_count) AS rental_count,
        SUM(return_count) AS return_count,
        SUM(revenue) AS revenue,
        SUM(carbon_saved) AS carbon_saved
    FROM station_daily_metrics
    GROUP BY station_id
) m ON m.station_id = s.station_id;

CREATE VIEW v_low_battery_devices AS
SELECT
    p.powerbank_id,
    p.serial_no,
    s.station_name,
    s.island_area,
    p.battery_level,
    p.health_score,
    p.status,
    p.last_seen_at
FROM powerbanks p
LEFT JOIN stations s ON s.station_id = p.station_id
WHERE p.battery_level < 25 OR p.status = '低电量';

CREATE VIEW v_user_carbon_account AS
SELECT
    u.user_id,
    u.real_name,
    u.phone,
    u.carbon_points,
    COUNT(o.order_id) AS order_count,
    COALESCE(SUM(o.fee), 0) AS total_fee,
    COALESCE(SUM(o.carbon_saved), 0) AS total_carbon_saved
FROM users u
LEFT JOIN rental_orders o ON o.user_id = u.user_id AND o.status = '已归还'
GROUP BY u.user_id, u.real_name, u.phone, u.carbon_points;

INSERT INTO roles(role_name, description) VALUES
('管理员','维护基础数据和查看全部报表'),
('巡检员','负责站点巡检、维修和异常处理'),
('游客用户','租借充电宝并获得碳积分');

INSERT INTO users(role_id, real_name, phone, carbon_points, credit_score) VALUES
(1, '林屿', '13800000001', 0, 100),
(2, '周澜', '13800000002', 0, 98),
(2, '许舟', '13800000003', 0, 96),
(3, '陈一诺', '13800000011', 12, 95),
(3, '苏问晴', '13800000012', 20, 99),
(3, '顾南星', '13800000013', 8, 92);

INSERT INTO stations(station_name, island_area, location_detail, capacity, manager_id, status) VALUES
('蓝湾码头低碳驿站', '东港片区', '蓝湾客运码头出口右侧', 6, 2, '运营中'),
('海岬灯塔观景站', '灯塔片区', '灯塔步道游客服务点', 5, 2, '运营中'),
('珊瑚书屋共享站', '文创片区', '珊瑚书屋一楼收银台旁', 5, 3, '运营中'),
('潮汐露营补能站', '西湾片区', '露营地公共淋浴房外侧', 4, 3, '维护中');

INSERT INTO powerbanks(serial_no, station_id, battery_level, health_score, status, purchase_date) VALUES
('PB-ISL-2026-001', 1, 96, 99, '可租借', '2026-03-01'),
('PB-ISL-2026-002', 1, 82, 96, '可租借', '2026-03-01'),
('PB-ISL-2026-003', 1, 18, 91, '低电量', '2026-03-05'),
('PB-ISL-2026-004', 2, 74, 93, '可租借', '2026-03-08'),
('PB-ISL-2026-005', 2, 65, 94, '可租借', '2026-03-08'),
('PB-ISL-2026-006', 2, 22, 88, '低电量', '2026-03-12'),
('PB-ISL-2026-007', 3, 90, 98, '可租借', '2026-04-01'),
('PB-ISL-2026-008', 3, 41, 89, '可租借', '2026-04-01'),
('PB-ISL-2026-009', 4, 57, 84, '维修中', '2026-04-15'),
('PB-ISL-2026-010', 4, 30, 86, '可租借', '2026-04-15');

INSERT INTO inspections(station_id, inspector_id, weather, device_count, low_battery_count, abnormal_count, note) VALUES
(1, 2, '晴', 3, 1, 0, '码头客流高峰前补充满电设备'),
(2, 2, '多云', 3, 1, 0, '灯塔步道信号稳定'),
(4, 3, '小雨', 2, 0, 1, '一台设备外壳松动，已登记维修');

INSERT INTO repair_tickets(powerbank_id, station_id, reporter_id, fault_type, priority, status, description) VALUES
(9, 4, 3, '外壳破损', '高', '处理中', '露营地设备外壳卡扣损坏，需更换外壳');

INSERT INTO operation_alerts(station_id, powerbank_id, alert_type, alert_level, message) VALUES
(1, 3, '低电量', '一般', '蓝湾码头 PB-ISL-2026-003 电量低于 20%'),
(2, 6, '低电量', '一般', '海岬灯塔 PB-ISL-2026-006 需调度充电');

INSERT INTO station_daily_metrics(metric_date, station_id, rental_count, return_count, revenue, carbon_saved) VALUES
('2026-07-01', 1, 18, 16, 96.40, 81.20),
('2026-07-01', 2, 12, 12, 68.00, 53.50),
('2026-07-02', 1, 21, 20, 121.60, 96.40),
('2026-07-02', 3, 9, 8, 42.20, 31.80),
('2026-07-03', 4, 7, 6, 33.80, 24.70);
