DROP USER IF EXISTS 'fithub_admin'@'localhost';
DROP USER IF EXISTS 'fithub_frontdesk'@'localhost';
DROP USER IF EXISTS 'fithub_report'@'localhost';

CREATE USER 'fithub_admin'@'localhost'     IDENTIFIED BY 'AdminPass#2026';
CREATE USER 'fithub_frontdesk'@'localhost' IDENTIFIED BY 'FrontDesk#2026';
CREATE USER 'fithub_report'@'localhost'    IDENTIFIED BY 'ReportPass#2026';

-- 1. fithub_admin: Full privileges on fithub
GRANT ALL PRIVILEGES ON fithub.* TO 'fithub_admin'@'localhost';

-- 2. fithub_frontdesk: Read all tables; INSERT/UPDATE on members, bookings, payments; EXECUTE sp_member_history; NO DELETES
GRANT SELECT ON fithub.* TO 'fithub_frontdesk'@'localhost';
GRANT INSERT, UPDATE ON fithub.members  TO 'fithub_frontdesk'@'localhost';
GRANT INSERT, UPDATE ON fithub.bookings TO 'fithub_frontdesk'@'localhost';
GRANT INSERT, UPDATE ON fithub.payments TO 'fithub_frontdesk'@'localhost';
GRANT EXECUTE ON PROCEDURE fithub.sp_member_history TO 'fithub_frontdesk'@'localhost';

-- 3. fithub_report: Read the two views and run sp_revenue_report ONLY
GRANT SELECT ON fithub.v_active_members   TO 'fithub_report'@'localhost';
GRANT SELECT ON fithub.v_class_attendance TO 'fithub_report'@'localhost';
GRANT EXECUTE ON PROCEDURE fithub.sp_revenue_report TO 'fithub_report'@'localhost';

FLUSH PRIVILEGES;

-- Verify Grants
SHOW GRANTS FOR 'fithub_admin'@'localhost';
SHOW GRANTS FOR 'fithub_frontdesk'@'localhost';
SHOW GRANTS FOR 'fithub_report'@'localhost';