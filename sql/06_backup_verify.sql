-- Compare row counts across both databases
SELECT table_schema, table_name, table_rows
FROM information_schema.tables
WHERE table_schema IN ('fithub', 'fithub_restore')
  AND table_type = 'BASE TABLE'
ORDER BY table_name, table_schema;

-- Compare total payments
SELECT 'fithub' AS db, COUNT(*) AS cnt, SUM(amount) AS total_paid FROM fithub.payments
UNION ALL
SELECT 'fithub_restore' AS db, COUNT(*) AS cnt, SUM(amount) AS total_paid FROM fithub_restore.payments;

-- Compare CHECKSUM TABLE across all core tables
CHECKSUM TABLE
    fithub.members, fithub_restore.members,
    fithub.plans, fithub_restore.plans,
    fithub.trainers, fithub_restore.trainers,
    fithub.classes, fithub_restore.classes,
    fithub.memberships, fithub_restore.memberships,
    fithub.payments, fithub_restore.payments,
    fithub.bookings, fithub_restore.bookings;

-- Verify triggers and procedures exist in fithub_restore
SHOW TRIGGERS FROM fithub_restore;
SHOW PROCEDURE STATUS WHERE Db = 'fithub_restore';