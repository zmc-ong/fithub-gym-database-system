USE fithub;

-- 1. Clear production & log tables in reverse FK order so script is re-runnable
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE bookings;
TRUNCATE TABLE payments;
TRUNCATE TABLE memberships;
TRUNCATE TABLE classes;
TRUNCATE TABLE trainers;
TRUNCATE TABLE plans;
TRUNCATE TABLE members;
TRUNCATE TABLE import_rejects;
TRUNCATE TABLE cleaning_log;
SET FOREIGN_KEY_CHECKS = 1;

-- 2. Plans & Trainers
INSERT INTO plans (plan_code, plan_name, price, duration_months)
SELECT TRIM(plan_code), TRIM(plan_name), CAST(TRIM(price) AS DECIMAL(10,2)), CAST(TRIM(duration_months) AS UNSIGNED)
FROM stg_plans;

INSERT INTO trainers (trainer_code, full_name, specialty, hire_date, hourly_rate)
SELECT TRIM(trainer_code), TRIM(full_name), TRIM(specialty), STR_TO_DATE(TRIM(hire_date), '%Y-%m-%d'), CAST(TRIM(hourly_rate) AS DECIMAL(10,2))
FROM stg_trainers;

-- 3. Members (Log 3 duplicate member_codes; trim spaces; lowercase emails; '' -> NULL; parse dates)
INSERT INTO import_rejects (source_file, raw_record, reject_reason)
SELECT 'members.csv',
       CONCAT_WS(',', member_code, full_name, email, phone, birth_date, join_date),
       'Duplicate member_code record'
FROM (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY TRIM(member_code) ORDER BY LENGTH(TRIM(full_name)) ASC) AS rn
    FROM stg_members
) ranked
WHERE rn > 1;

INSERT INTO members (member_code, full_name, email, phone, birth_date, join_date)
SELECT
    TRIM(member_code),
    TRIM(full_name),
    NULLIF(LOWER(TRIM(email)), ''),
    TRIM(phone),
    CASE
        WHEN TRIM(birth_date) LIKE '%/%' THEN STR_TO_DATE(TRIM(birth_date), '%m/%d/%Y')
        ELSE STR_TO_DATE(TRIM(birth_date), '%Y-%m-%d')
    END,
    CASE
        WHEN TRIM(join_date) LIKE '%/%' THEN STR_TO_DATE(TRIM(join_date), '%m/%d/%Y')
        ELSE STR_TO_DATE(TRIM(join_date), '%Y-%m-%d')
    END
FROM (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY TRIM(member_code) ORDER BY LENGTH(TRIM(full_name)) ASC) AS rn
    FROM stg_members
) ranked
WHERE rn = 1;

-- 4. Classes (Case-insensitive trainer_name match -> trainer_code FK)
INSERT INTO classes (class_id, class_name, trainer_code, day_of_week, start_time, duration_min, room, capacity)
SELECT
    CAST(TRIM(s.class_id) AS UNSIGNED),
    TRIM(s.class_name),
    t.trainer_code,
    TRIM(s.day_of_week),
    STR_TO_DATE(TRIM(s.start_time), '%H:%i'),
    CAST(TRIM(s.duration_min) AS UNSIGNED),
    TRIM(s.room),
    CAST(TRIM(s.capacity) AS UNSIGNED)
FROM stg_class_schedule s
JOIN trainers t ON LOWER(TRIM(s.trainer_name)) = LOWER(t.full_name);

-- 5. Memberships (Log 2 orphan member_codes; normalize status; normalize plan_name -> plan_code)
INSERT INTO import_rejects (source_file, raw_record, reject_reason)
SELECT 'memberships.csv',
       CONCAT_WS(',', membership_id, member_code, member_name, plan_name, plan_price, start_date, end_date, status),
       'Foreign key violation: member_code does not exist in members'
FROM stg_memberships s
WHERE NOT EXISTS (SELECT 1 FROM members m WHERE m.member_code = TRIM(s.member_code));

INSERT INTO memberships (membership_id, member_code, plan_code, start_date, end_date, status)
SELECT
    CAST(TRIM(s.membership_id) AS UNSIGNED),
    TRIM(s.member_code),
    p.plan_code,
    STR_TO_DATE(TRIM(s.start_date), '%Y-%m-%d'),
    STR_TO_DATE(TRIM(s.end_date), '%Y-%m-%d'),
    CASE LOWER(TRIM(s.status))
        WHEN 'active'  THEN 'Active'
        WHEN 'expired' THEN 'Expired'
    END
FROM stg_memberships s
JOIN members m ON m.member_code = TRIM(s.member_code)
JOIN plans p   ON LOWER(p.plan_name) = LOWER(TRIM(s.plan_name));

-- 6. Payments (Log 1 orphan member_code; strip commas from amount; normalize method)
INSERT INTO import_rejects (source_file, raw_record, reject_reason)
SELECT 'payments.csv',
       CONCAT_WS(',', payment_id, member_code, payment_date, amount, method),
       'Foreign key violation: member_code does not exist in members'
FROM stg_payments s
WHERE NOT EXISTS (SELECT 1 FROM members m WHERE m.member_code = TRIM(s.member_code));

INSERT INTO payments (payment_id, member_code, payment_date, amount, method)
SELECT
    CAST(TRIM(s.payment_id) AS UNSIGNED),
    TRIM(s.member_code),
    STR_TO_DATE(TRIM(s.payment_date), '%Y-%m-%d'),
    CAST(REPLACE(TRIM(s.amount), ',', '') AS DECIMAL(10,2)),
    CASE LOWER(TRIM(s.method))
        WHEN 'cash'        THEN 'Cash'
        WHEN 'card'        THEN 'Card'
        WHEN 'credit card' THEN 'Card'
        WHEN 'ewallet'     THEN 'E-Wallet'
        WHEN 'e-wallet'    THEN 'E-Wallet'
    END
FROM stg_payments s
JOIN members m ON m.member_code = TRIM(s.member_code);

-- 7. Bookings (Log & deduplicate 8 duplicate session bookings)
INSERT INTO import_rejects (source_file, raw_record, reject_reason)
SELECT 'bookings.csv',
       CONCAT_WS(',', booking_id, class_id, member_code, class_date, status),
       'Duplicate booking for same member, class, and date'
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY TRIM(class_id), TRIM(member_code), TRIM(class_date)
               ORDER BY CAST(TRIM(booking_id) AS UNSIGNED) ASC
           ) AS rn
    FROM stg_bookings
) ranked
WHERE rn > 1;

INSERT INTO bookings (booking_id, class_id, member_code, class_date, status)
SELECT
    CAST(TRIM(booking_id) AS UNSIGNED),
    CAST(TRIM(class_id) AS UNSIGNED),
    TRIM(member_code),
    STR_TO_DATE(TRIM(class_date), '%Y-%m-%d'),
    CONCAT(UCASE(LEFT(TRIM(status), 1)), LCASE(SUBSTRING(TRIM(status), 2)))
FROM (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY TRIM(class_id), TRIM(member_code), TRIM(class_date)
               ORDER BY CAST(TRIM(booking_id) AS UNSIGNED) ASC
           ) AS rn
    FROM stg_bookings
) ranked
WHERE rn = 1;

-- 8. Record all cleaning actions in cleaning_log
INSERT INTO cleaning_log (source_file, issue_found, rows_affected, fix_applied) VALUES
('members.csv',        'Duplicate member_code entries (M0007, M0052, M0098)', 3,   'Kept canonical row via ROW_NUMBER(); logged duplicates to import_rejects'),
('members.csv',        'Leading/trailing whitespace in full_name and uppercase emails', 6, 'Applied TRIM(full_name) and LOWER(TRIM(email))'),
('members.csv',        'Missing email addresses stored as empty strings', 4,        'Converted empty strings to NULL via NULLIF() to enforce UNIQUE email constraint'),
('members.csv',        'Mixed date formats (MM/DD/YYYY vs YYYY-MM-DD) in birth_date & join_date', 74, 'Parsed slash dates with STR_TO_DATE(..., ''%m/%d/%Y'')'),
('class_schedule.csv', 'Inconsistent capitalization in trainer_name (carlo mendoza, chloé dubois, CARLO MENDOZA)', 3, 'Matched case-insensitively to trainers table and replaced with trainer_code FK'),
('memberships.csv',    'Orphan member_codes (M0998, M0999) not in members.csv', 2, 'Rejected rows into import_rejects with reason'),
('memberships.csv',    'Inconsistent status casing (EXPIRED/expired/Expired, ACTIVE/active/Active)', 674, 'Normalized to ENUM(''Active'',''Expired'')'),
('memberships.csv',    'Redundant member_name and plan_price columns', 674, 'Dropped redundant columns in 3NF and mapped plan_name to plan_code FK'),
('payments.csv',       'Orphan member_code (M0999) on payment_id 5732', 1,        'Rejected row into import_rejects with reason'),
('payments.csv',       'Numbers stored as text with comma separators (e.g., 3,300.00)', 139, 'Stripped commas with REPLACE() and cast to DECIMAL(10,2)'),
('payments.csv',       'Inconsistent payment method spellings (Credit Card, card, ewallet, CASH, etc.)', 730, 'Standardized via CASE expression to ENUM(''Cash'',''Card'',''E-Wallet'')'),
('bookings.csv',       'Duplicate bookings for the same member, class, and date (IDs 22385-22392)', 8, 'Retained earliest booking_id; logged duplicates to import_rejects');

-- 9. Final Verification Queries 
SELECT 'members' AS tbl, COUNT(*) AS clean_rows FROM members
UNION ALL SELECT 'plans',       COUNT(*) FROM plans
UNION ALL SELECT 'trainers',    COUNT(*) FROM trainers
UNION ALL SELECT 'classes',     COUNT(*) FROM classes
UNION ALL SELECT 'memberships', COUNT(*) FROM memberships
UNION ALL SELECT 'payments',    COUNT(*) FROM payments
UNION ALL SELECT 'bookings',    COUNT(*) FROM bookings
UNION ALL SELECT 'import_rejects', COUNT(*) FROM import_rejects;

SELECT member_code, full_name FROM members WHERE full_name REGEXP 'Zoë|Peña|Ibáñez|Chloé';
SELECT * FROM import_rejects;
SELECT * FROM cleaning_log;