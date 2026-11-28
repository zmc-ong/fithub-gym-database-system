USE fithub;

-- 1. Reset staging tables so this script is 100% repeatable
DROP TABLE IF EXISTS stg_members, stg_plans, stg_trainers, stg_class_schedule, stg_memberships, stg_payments, stg_bookings;

CREATE TABLE stg_members (
    member_code TEXT, full_name TEXT, email TEXT, phone TEXT, birth_date TEXT, join_date TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_plans (
    plan_code TEXT, plan_name TEXT, price TEXT, duration_months TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_trainers (
    trainer_code TEXT, full_name TEXT, specialty TEXT, hire_date TEXT, hourly_rate TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_class_schedule (
    class_id TEXT, class_name TEXT, trainer_name TEXT, day_of_week TEXT,
    start_time TEXT, duration_min TEXT, room TEXT, capacity TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_memberships (
    membership_id TEXT, member_code TEXT, member_name TEXT, plan_name TEXT,
    plan_price TEXT, start_date TEXT, end_date TEXT, status TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_payments (
    payment_id TEXT, member_code TEXT, payment_date TEXT, amount TEXT, method TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE TABLE stg_bookings (
    booking_id TEXT, class_id TEXT, member_code TEXT, class_date TEXT, status TEXT
) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- 2. Load all 7 CSVs from secure_file_priv Uploads directory (UTF-8mb4)
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/members.csv'
INTO TABLE stg_members CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/plans.csv'
INTO TABLE stg_plans CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/trainers.csv'
INTO TABLE stg_trainers CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/class_schedule.csv'
INTO TABLE stg_class_schedule CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/memberships.csv'
INTO TABLE stg_memberships CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/payments.csv'
INTO TABLE stg_payments CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/bookings.csv'
INTO TABLE stg_bookings CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 ROWS;

-- 3. Clean Windows \r line endings on the last column of each staging table
SET SQL_SAFE_UPDATES = 0;
UPDATE stg_members        SET join_date       = REPLACE(join_date, '\r', '');
UPDATE stg_plans          SET duration_months = REPLACE(duration_months, '\r', '');
UPDATE stg_trainers       SET hourly_rate     = REPLACE(hourly_rate, '\r', '');
UPDATE stg_class_schedule SET capacity        = REPLACE(capacity, '\r', '');
UPDATE stg_memberships    SET status          = REPLACE(status, '\r', '');
UPDATE stg_payments       SET method          = REPLACE(method, '\r', '');
UPDATE stg_bookings       SET status          = REPLACE(status, '\r', '');
SET SQL_SAFE_UPDATES = 1;

-- 4. Verify Staging Row Counts (Expected: 123, 5, 8, 15, 676, 731, 2392)
SELECT 'stg_members' AS tbl, COUNT(*) AS rows_loaded FROM stg_members
UNION ALL SELECT 'stg_plans',          COUNT(*) FROM stg_plans
UNION ALL SELECT 'stg_trainers',       COUNT(*) FROM stg_trainers
UNION ALL SELECT 'stg_class_schedule', COUNT(*) FROM stg_class_schedule
UNION ALL SELECT 'stg_memberships',    COUNT(*) FROM stg_memberships
UNION ALL SELECT 'stg_payments',       COUNT(*) FROM stg_payments
UNION ALL SELECT 'stg_bookings',       COUNT(*) FROM stg_bookings;