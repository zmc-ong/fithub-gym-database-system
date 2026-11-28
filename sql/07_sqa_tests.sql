USE fithub;

-- ============================================================================
-- TC-01: Verify post-import row counts match cleaning log & import_rejects
-- Expected: members=120, plans=5, trainers=8, classes=15, memberships=674,
--           payments=730, bookings=2384, import_rejects=14
-- ============================================================================
SELECT 'members' AS table_name, COUNT(*) AS actual_count, 120 AS expected_count FROM members
UNION ALL SELECT 'plans',          COUNT(*), 5    FROM plans
UNION ALL SELECT 'trainers',       COUNT(*), 8    FROM trainers
UNION ALL SELECT 'classes',        COUNT(*), 15   FROM classes
UNION ALL SELECT 'memberships',    COUNT(*), 674  FROM memberships
UNION ALL SELECT 'payments',       COUNT(*), 730  FROM payments
UNION ALL SELECT 'bookings',       COUNT(*), 2384 FROM bookings
UNION ALL SELECT 'import_rejects', COUNT(*), 14   FROM import_rejects;

-- ============================================================================
-- TC-02: Booking into a full class is refused by trigger
-- Expected: Error 1644 (45000): Class session is already full. Booking refused.
-- ============================================================================
INSERT IGNORE INTO bookings (class_id, member_code, class_date, status) VALUES
(2, 'M0001', '2026-12-07', 'Booked'), (2, 'M0002', '2026-12-07', 'Booked'),
(2, 'M0003', '2026-12-07', 'Booked'), (2, 'M0004', '2026-12-07', 'Booked'),
(2, 'M0005', '2026-12-07', 'Booked'), (2, 'M0006', '2026-12-07', 'Booked'),
(2, 'M0007', '2026-12-07', 'Booked'), (2, 'M0008', '2026-12-07', 'Booked'),
(2, 'M0009', '2026-12-07', 'Booked'), (2, 'M0010', '2026-12-07', 'Booked'),
(2, 'M0011', '2026-12-07', 'Booked'), (2, 'M0012', '2026-12-07', 'Booked');

-- Attempt 13th booking (run highlighted statement to verify Error 1644):
INSERT INTO bookings (class_id, member_code, class_date, status)
VALUES (2, 'M0020', '2026-12-07', 'Booked');

-- Cleanup TC-02 test bookings
SET SQL_SAFE_UPDATES = 0;
DELETE FROM bookings WHERE class_id = 2 AND class_date = '2026-12-07';
SET SQL_SAFE_UPDATES = 1;

-- ============================================================================
-- TC-03: Changing a payment amount writes an entry into payment_audit
-- Expected: 1 row logged in payment_audit with old_amount, new_amount, user, time
-- ============================================================================
UPDATE payments SET amount = 1300.00 WHERE payment_id = 5001;
SELECT * FROM payment_audit WHERE payment_id = 5001;

-- Revert test change and clear test audit row
UPDATE payments SET amount = 3300.00 WHERE payment_id = 5001;
SET SQL_SAFE_UPDATES = 0;
DELETE FROM payment_audit WHERE payment_id = 5001;
SET SQL_SAFE_UPDATES = 1;

-- ============================================================================
-- TC-04: sp_table_count refuses a fake table name / SQL injection string
-- Expected: Error 1644 (45000): Invalid table name: table does not exist...
-- ============================================================================
CALL sp_table_count('members');             -- Valid: returns 120
CALL sp_table_count('fake_table_name');     -- Invalid: raises Error 1644
CALL sp_table_count('members; DROP TABLE plans;'); -- Injection blocked: Error 1644

-- ============================================================================
-- TC-05: Booking for a member who doesn't exist is refused by FK
-- Expected: Error 1452: Cannot add or update a child row (fk_bookings_member)
-- ============================================================================
INSERT INTO bookings (class_id, member_code, class_date, status)
VALUES (1, 'M9999', '2026-12-07', 'Booked');

-- ============================================================================
-- TC-06: Same member cannot book the same class session twice
-- Expected: Error 1062: Duplicate entry for key 'bookings.uq_member_class_session'
-- ============================================================================
INSERT INTO bookings (class_id, member_code, class_date, status)
VALUES (1, 'M0001', '2026-12-14', 'Booked');
INSERT INTO bookings (class_id, member_code, class_date, status)
VALUES (1, 'M0001', '2026-12-14', 'Booked');

-- Cleanup TC-06 test row
SET SQL_SAFE_UPDATES = 0;
DELETE FROM bookings WHERE class_id = 1 AND member_code = 'M0001' AND class_date = '2026-12-14';
SET SQL_SAFE_UPDATES = 1;

-- ============================================================================
-- TC-07: Payment of 0 is refused by CHECK constraint
-- Expected: Error 3819: Check constraint 'payments_chk_1' is violated
-- ============================================================================
INSERT INTO payments (member_code, payment_date, amount, method)
VALUES ('M0001', '2026-11-30', 0.00, 'Cash');

-- ============================================================================
-- TC-08 & TC-09: Restricted User Privilege Refusals
-- (Run TC-08 while connected as fithub_report; TC-09 as fithub_frontdesk)
-- ============================================================================
-- TC-08 (as fithub_report) -> Expected Error 1142: SELECT command denied
-- SELECT * FROM fithub.members;

-- TC-09 (as fithub_frontdesk) -> Expected Error 1142: DELETE command denied
-- DELETE FROM fithub.bookings WHERE booking_id = 20001;

-- ============================================================================
-- TC-10: Restored database (fithub_restore) matches original (fithub)
-- Expected: Identical checksums and total payment sum (1,636,000.00)
-- ============================================================================
SELECT 'fithub' AS db, COUNT(*) AS rows_cnt, SUM(amount) AS total_revenue FROM fithub.payments
UNION ALL
SELECT 'fithub_restore', COUNT(*), SUM(amount) FROM fithub_restore.payments;

CHECKSUM TABLE
    fithub.members, fithub_restore.members,
    fithub.plans, fithub_restore.plans,
    fithub.trainers, fithub_restore.trainers,
    fithub.classes, fithub_restore.classes,
    fithub.memberships, fithub_restore.memberships,
    fithub.payments, fithub_restore.payments,
    fithub.bookings, fithub_restore.bookings;

-- ============================================================================
-- TC-11: Accented UTF-8mb4 characters preserved properly
-- Expected: Gabriel Peña, Chloé Aquino, Zoë Ibáñez
-- ============================================================================
SELECT member_code, full_name
FROM members
WHERE member_code IN ('M0002', 'M0014', 'M0029')
ORDER BY member_code;