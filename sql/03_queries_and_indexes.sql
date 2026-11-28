USE fithub;

-- Q1: How many members are active today (2026-11-30), per plan?
SELECT p.plan_code, p.plan_name, COUNT(DISTINCT ms.member_code) AS active_members
FROM plans p
LEFT JOIN memberships ms
    ON p.plan_code = ms.plan_code
   AND '2026-11-30' BETWEEN ms.start_date AND ms.end_date
GROUP BY p.plan_code, p.plan_name
ORDER BY active_members DESC;

-- Q2: What was the revenue per month from September to November 2026?
SELECT DATE_FORMAT(payment_date, '%Y-%m') AS revenue_month,
       COUNT(*) AS payment_count,
       SUM(amount) AS total_revenue
FROM payments
WHERE payment_date BETWEEN '2026-09-01' AND '2026-11-30'
GROUP BY DATE_FORMAT(payment_date, '%Y-%m')
ORDER BY revenue_month;

-- Q3: What was the revenue per payment method in 2026?
SELECT method,
       COUNT(*) AS payment_count,
       SUM(amount) AS total_revenue
FROM payments
WHERE YEAR(payment_date) = 2026
GROUP BY method
ORDER BY total_revenue DESC;

-- Q4: Which 5 classes had the most attendances?
SELECT c.class_id, c.class_name, c.day_of_week,
       COUNT(*) AS total_attendances
FROM classes c
JOIN bookings b ON c.class_id = b.class_id
WHERE b.status = 'Attended'
GROUP BY c.class_id, c.class_name, c.day_of_week
ORDER BY total_attendances DESC
LIMIT 5;

-- Q5: What is the no-show rate of each class (no-shows / (attended + no-shows)), worst first?
SELECT c.class_id, c.class_name,
       SUM(b.status = 'No-show') AS no_shows,
       SUM(b.status = 'Attended') AS attended,
       ROUND(
           SUM(b.status = 'No-show') / NULLIF(SUM(b.status IN ('Attended', 'No-show')), 0) * 100,
           2
       ) AS no_show_rate_pct
FROM classes c
LEFT JOIN bookings b ON c.class_id = b.class_id
GROUP BY c.class_id, c.class_name
ORDER BY no_show_rate_pct DESC;

-- Q6: For each trainer: how many weekly classes do they teach, and how many attendances did they get?
SELECT t.trainer_code, t.full_name,
       COUNT(DISTINCT c.class_id) AS weekly_classes,
       SUM(CASE WHEN b.status = 'Attended' THEN 1 ELSE 0 END) AS total_attendances
FROM trainers t
LEFT JOIN classes c  ON t.trainer_code = c.trainer_code
LEFT JOIN bookings b ON c.class_id = b.class_id
GROUP BY t.trainer_code, t.full_name
ORDER BY total_attendances DESC;

-- Q7: Which members made no bookings at all?
SELECT m.member_code, m.full_name, m.email, m.join_date
FROM members m
LEFT JOIN bookings b ON m.member_code = b.member_code
WHERE b.booking_id IS NULL
ORDER BY m.member_code;

-- Q8: Whose memberships end in the next 30 days (1–30 December 2026)? Show their email for a renewal reminder.
SELECT m.member_code, m.full_name, m.email, p.plan_name, ms.end_date
FROM memberships ms
JOIN members m ON ms.member_code = m.member_code
JOIN plans p   ON ms.plan_code = p.plan_code
WHERE ms.end_date BETWEEN '2026-12-01' AND '2026-12-30'
ORDER BY ms.end_date ASC;

-- Q9: What is the average age of today's active members, per plan?
SELECT p.plan_code, p.plan_name,
       COUNT(DISTINCT m.member_code) AS active_members,
       ROUND(AVG(TIMESTAMPDIFF(YEAR, m.birth_date, '2026-11-30')), 1) AS avg_age_years
FROM memberships ms
JOIN members m ON ms.member_code = m.member_code
JOIN plans p   ON ms.plan_code = p.plan_code
WHERE '2026-11-30' BETWEEN ms.start_date AND ms.end_date
GROUP BY p.plan_code, p.plan_name
ORDER BY avg_age_years DESC;

-- Q10: Who are the 10 members who attended the most classes?
SELECT m.member_code, m.full_name, COUNT(*) AS classes_attended
FROM members m
JOIN bookings b ON m.member_code = b.member_code
WHERE b.status = 'Attended'
GROUP BY m.member_code, m.full_name
ORDER BY classes_attended DESC, m.member_code ASC
LIMIT 10;

-- Q11: How many bookings (not counting cancelled) does each day of the week get?
SELECT c.day_of_week, COUNT(*) AS active_bookings
FROM classes c
JOIN bookings b ON c.class_id = b.class_id
WHERE b.status <> 'Cancelled'
GROUP BY c.day_of_week
ORDER BY FIELD(c.day_of_week, 'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday');

-- Q12: Which members have no membership today, but had one that ended between 1 September and 29 November 2026? (Win-back list)
SELECT m.member_code, m.full_name, m.email, m.phone,
       MAX(ms.end_date) AS last_membership_end
FROM members m
JOIN memberships ms ON m.member_code = ms.member_code
WHERE NOT EXISTS (
    SELECT 1
    FROM memberships active_ms
    WHERE active_ms.member_code = m.member_code
      AND '2026-11-30' BETWEEN active_ms.start_date AND active_ms.end_date
)
GROUP BY m.member_code, m.full_name, m.email, m.phone
HAVING MAX(ms.end_date) BETWEEN '2026-09-01' AND '2026-11-29'
ORDER BY last_membership_end DESC;

-- ============================================================================
-- INDEXING & EXPLAIN COMPARISON
-- ============================================================================

-- Run EXPLAIN BEFORE adding indexes:
EXPLAIN SELECT DATE_FORMAT(payment_date, '%Y-%m') AS revenue_month, SUM(amount)
FROM payments WHERE payment_date BETWEEN '2026-09-01' AND '2026-11-30'
GROUP BY DATE_FORMAT(payment_date, '%Y-%m');

EXPLAIN SELECT m.member_code, m.full_name, m.email, ms.end_date
FROM memberships ms JOIN members m ON ms.member_code = m.member_code
WHERE ms.end_date BETWEEN '2026-12-01' AND '2026-12-30';

-- Create 3 targeted composite/range indexes:
CREATE INDEX idx_payments_date_method ON payments (payment_date, method, amount);
CREATE INDEX idx_memberships_dates    ON memberships (end_date, start_date, member_code, plan_code);
CREATE INDEX idx_bookings_status_cls  ON bookings (status, class_id, member_code);

-- Run EXPLAIN AFTER adding indexes:
EXPLAIN SELECT DATE_FORMAT(payment_date, '%Y-%m') AS revenue_month, SUM(amount)
FROM payments WHERE payment_date BETWEEN '2026-09-01' AND '2026-11-30'
GROUP BY DATE_FORMAT(payment_date, '%Y-%m');

EXPLAIN SELECT m.member_code, m.full_name, m.email, ms.end_date
FROM memberships ms JOIN members m ON ms.member_code = m.member_code
WHERE ms.end_date BETWEEN '2026-12-01' AND '2026-12-30';