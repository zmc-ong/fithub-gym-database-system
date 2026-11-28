USE fithub;

-- 1. View: v_active_members (today = 2026-11-30)
CREATE OR REPLACE VIEW v_active_members AS
SELECT
    m.member_code,
    m.full_name,
    m.email,
    p.plan_name,
    ms.start_date,
    ms.end_date,
    DATEDIFF(ms.end_date, '2026-11-30') AS days_left
FROM memberships ms
JOIN members m ON ms.member_code = m.member_code
JOIN plans p   ON ms.plan_code = p.plan_code
WHERE '2026-11-30' BETWEEN ms.start_date AND ms.end_date;

-- 2. View: v_class_attendance
CREATE OR REPLACE VIEW v_class_attendance AS
SELECT
    c.class_id,
    c.class_name,
    b.class_date,
    t.full_name AS trainer_name,
    c.capacity,
    SUM(b.status <> 'Cancelled') AS booked,
    SUM(b.status = 'Attended')   AS attended,
    SUM(b.status = 'No-show')    AS no_shows,
    ROUND((SUM(b.status = 'Attended') / c.capacity) * 100, 2) AS fill_rate_pct
FROM bookings b
JOIN classes c  ON b.class_id = c.class_id
JOIN trainers t ON c.trainer_code = t.trainer_code
GROUP BY c.class_id, c.class_name, b.class_date, t.full_name, c.capacity;

DELIMITER //

-- 3. Procedure: sp_member_history
DROP PROCEDURE IF EXISTS sp_member_history //
CREATE PROCEDURE sp_member_history(IN p_member_code VARCHAR(10))
BEGIN
    -- Result Set 1: Member's memberships
    SELECT ms.membership_id, p.plan_name, p.price, ms.start_date, ms.end_date, ms.status
    FROM memberships ms
    JOIN plans p ON ms.plan_code = p.plan_code
    WHERE ms.member_code = p_member_code
    ORDER BY ms.start_date DESC;

    -- Result Set 2: Count of bookings by status
    SELECT status, COUNT(*) AS booking_count
    FROM bookings
    WHERE member_code = p_member_code
    GROUP BY status;
END //

-- 4. Procedure: sp_revenue_report
DROP PROCEDURE IF EXISTS sp_revenue_report //
CREATE PROCEDURE sp_revenue_report(IN p_start_date DATE, IN p_end_date DATE)
BEGIN
    SELECT
        COALESCE(method, 'GRAND TOTAL') AS payment_method,
        COUNT(*) AS payment_count,
        SUM(amount) AS total_revenue
    FROM payments
    WHERE payment_date BETWEEN p_start_date AND p_end_date
    GROUP BY method WITH ROLLUP;
END //

-- 5. Procedure: sp_table_count (Dynamic SQL with whitelist validation)
DROP PROCEDURE IF EXISTS sp_table_count //
CREATE PROCEDURE sp_table_count(IN p_table_name VARCHAR(64))
BEGIN
    DECLARE v_exists INT DEFAULT 0;

    SELECT COUNT(*) INTO v_exists
    FROM information_schema.tables
    WHERE table_schema = 'fithub'
      AND table_type = 'BASE TABLE'
      AND table_name = p_table_name;

    IF v_exists = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid table name: table does not exist in fithub database.';
    END IF;

    SET @sql = CONCAT('SELECT ''', p_table_name, ''' AS table_name, COUNT(*) AS total_rows FROM `fithub`.`', p_table_name, '`');
    PREPARE stmt FROM @sql;
    EXECUTE stmt;
    DEALLOCATE PREPARE stmt;
END //

-- 6. Trigger on bookings: Refuse new booking if class session is already full
DROP TRIGGER IF EXISTS trg_bookings_check_capacity //
CREATE TRIGGER trg_bookings_check_capacity
BEFORE INSERT ON bookings
FOR EACH ROW
BEGIN
    DECLARE v_capacity INT;
    DECLARE v_booked   INT;

    IF NEW.status <> 'Cancelled' THEN
        SELECT capacity INTO v_capacity
        FROM classes
        WHERE class_id = NEW.class_id;

        SELECT COUNT(*) INTO v_booked
        FROM bookings
        WHERE class_id = NEW.class_id
          AND class_date = NEW.class_date
          AND status <> 'Cancelled';

        IF v_booked >= v_capacity THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Class session is already full. Booking refused.';
        END IF;
    END IF;
END //

-- 7. Trigger on payments: Audit changes to payment amount
DROP TRIGGER IF EXISTS trg_payments_amount_audit //
CREATE TRIGGER trg_payments_amount_audit
AFTER UPDATE ON payments
FOR EACH ROW
BEGIN
    IF OLD.amount <> NEW.amount THEN
        INSERT INTO payment_audit (payment_id, old_amount, new_amount, changed_by, changed_at)
        VALUES (NEW.payment_id, OLD.amount, NEW.amount, CURRENT_USER(), NOW());
    END IF;
END //

DELIMITER ;