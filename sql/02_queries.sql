USE island_powerbank;

-- 1. 查询各站点实时库存与运营总览
SELECT * FROM v_station_operation ORDER BY revenue DESC;

-- 2. 查询低电量或待调度设备
SELECT * FROM v_low_battery_devices ORDER BY battery_level ASC;

-- 3. 查询用户低碳账户排行
SELECT * FROM v_user_carbon_account ORDER BY carbon_points DESC;

-- 4. 查询近 7 天站点收入与减碳量
SELECT
    m.metric_date,
    s.station_name,
    m.rental_count,
    m.return_count,
    m.revenue,
    m.carbon_saved
FROM station_daily_metrics m
JOIN stations s ON s.station_id = m.station_id
WHERE m.metric_date >= DATE_SUB(CURDATE(), INTERVAL 7 DAY)
ORDER BY m.metric_date DESC, m.revenue DESC;

-- 5. 查询维修工单与设备健康状态
SELECT
    t.ticket_id,
    p.serial_no,
    s.station_name,
    t.fault_type,
    t.priority,
    t.status,
    p.health_score,
    t.created_at
FROM repair_tickets t
JOIN powerbanks p ON p.powerbank_id = t.powerbank_id
JOIN stations s ON s.station_id = t.station_id
ORDER BY FIELD(t.priority, '紧急','高','中','低'), t.created_at DESC;

-- 6. 查询每个区域可租借设备密度
SELECT
    s.island_area,
    COUNT(p.powerbank_id) AS device_count,
    SUM(p.status = '可租借') AS rentable_count,
    ROUND(SUM(p.status = '可租借') / NULLIF(SUM(s.capacity), 0) * 100, 2) AS rentable_capacity_ratio
FROM stations s
LEFT JOIN powerbanks p ON p.station_id = s.station_id
GROUP BY s.island_area;

-- 7. 演示存储过程：用户从设备所在站点借出
-- CALL sp_borrow_powerbank(4, 1);

-- 8. 演示存储过程：完成租借订单归还
-- CALL sp_finish_rental(1, 2);

-- 9. 演示存储过程：创建维修工单
-- CALL sp_create_repair_ticket(8, 2, '电量异常', '中', '电量下降过快，需要检测电芯');
