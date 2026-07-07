# 海岛低碳共享充电宝巡检与碳积分管理系统

数据库课程设计实验项目，使用 MySQL + Flask + PyMySQL + HTML/CSS 实现。

## 选题说明

本系统面向海岛景区、码头、校园驿站等场景，管理共享充电宝站点、设备租借、巡检维护、用户碳积分与异常告警。相比常见的图书馆、超市、学生宿舍选题，本项目更强调低碳运营、设备健康、业务流水和数据库自动化约束。

## 功能

- 首页运营看板：站点数、设备数、今日订单、碳减排、低电量设备、维修工单。
- 站点管理：新增、删除站点，查看容量、当前设备、可借设备、借出中设备和空槽。
- 设备管理：新增设备，筛选状态，维护电量、站点和投放时间。
- 用户借还：按站点展示可借设备，点击借出或归还，数据库自动联动站点库存、订单、积分和报表。
- 巡检工单：创建、完成工单，并自动维护设备状态。
- 碳积分：查看用户积分和积分流水。
- 数据报表：站点运营视图、低电量设备视图、用户碳账户视图。

## 数据库要求覆盖

- 创建数据库：`sql/01_schema.sql`
- 创建表：10 张业务表，包含主键、外键、唯一约束、检查约束。
- 查询：`sql/02_queries.sql`
- 视图：`v_station_operation`、`v_low_battery_devices`、`v_user_carbon_account`
- 索引：站点、设备状态、电量、订单时间、工单状态等索引。
- 存储过程：`sp_borrow_powerbank`、`sp_finish_rental`、`sp_create_repair_ticket`
- 触发器：站点空槽初始化、设备入站/出站库存联动、工单创建/完成、积分流水变更等触发器。

## 运行步骤

1. 打开 Anaconda Prompt 或 VS Code 终端：

```powershell
conda activate wcy
cd /d "D:\Desktop\bai.vs.code\阿克\Database Design\island_powerbank"
pip install -r requirements.txt
```

2. 复制配置：

```powershell
copy .env.example .env
```

按本机 MySQL 用户名和密码修改 `.env`。

3. 初始化数据库。任选一种方式：

在 Navicat Premium 或 MySQL 命令行执行：

```sql
source D:/Desktop/bai.vs.code/阿克/Database Design/island_powerbank/sql/01_schema.sql;
source D:/Desktop/bai.vs.code/阿克/Database Design/island_powerbank/sql/02_queries.sql;
```

或在终端执行：

```powershell
python init_db.py
```

只执行 `01_schema.sql` 或 `python init_db.py` 后系统即可运行，`02_queries.sql` 用于展示课程设计查询结果。

4. 启动：

```powershell
python run.py
```

浏览器打开 `http://127.0.0.1:5000`。
"# island_powerbank" 
