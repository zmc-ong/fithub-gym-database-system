# FitHub Gym Database System

A normalized MySQL 8.0 database and front-desk CLI application built to replace FitHub Gym's legacy spreadsheets. The system enforces data integrity at the database layer using constraints, views, stored procedures, triggers, and role-based user permissions, paired with a Python front-desk client for checking class schedules, booking members, and viewing member history.

**Section:** CS321-2  
**Author:** Zophie Ong  
**Reference Date:** November 30, 2026  

---

## Database Architecture (3NF)

The seven raw CSV spreadsheets were normalized to **Third Normal Form (3NF)** across seven core tables and three audit/logging tables:

```
┌─────────┐       ┌─────────────┐       ┌─────────┐
│  plans  │──1:N──│ memberships │──N:1──│ members │
└─────────┘       └─────────────┘       └────┬────┘
│
┌────────────────────┼────────────────────┐
│1:N                                      │1:N
▼                                         ▼
┌──────────┐                              ┌──────────┐
│ payments │                              │ bookings │
└──────────┘                              └────┬─────┘
│N:1
┌──────────┐       ┌─────────────┐             │
│ trainers │──1:N──│   classes   │◄────────────┘
└──────────┘       └─────────────┘
```

Support / Audit Tables: payment_audit | import_rejects | cleaning_log

### Database Roles

| MySQL User         | Password          | Access Scope                                                                                                             |
| ------------------ | ----------------- | ------------------------------------------------------------------------------------------------------------------------ |
| `fithub_admin`     | `AdminPass#2026`  | Full privileges (`ALL PRIVILEGES`) on `fithub.*`                                                                         |
| `fithub_frontdesk` | `FrontDesk#2026`  | `SELECT` all tables; `INSERT`/`UPDATE` on `members`, `bookings`, `payments`; `EXECUTE` `sp_member_history` (no `DELETE`) |
| `fithub_report`    | `ReportPass#2026` | `SELECT` on `v_active_members` & `v_class_attendance`; `EXECUTE` `sp_revenue_report` only                                |

---

## Setup

Requires **MySQL 8.0+**, **MySQL Workbench**, and **Python 3.10+**.

### 1. Build & Populate the Database

Run the numbered SQL scripts in order inside MySQL Workbench (or via the `mysql` CLI):

1. Copy the 7 raw CSV files into MySQL's `secure_file_priv` `Uploads/` directory.
2. Run `sql/01_schema.sql` — creates the `fithub` database (`utf8mb4_unicode_ci`) and all 10 tables.
3. Run `sql/02a_staging_and_load.sql` — loads raw CSVs into all-text staging tables.
4. Run `sql/02b_clean_and_insert.sql` — cleans dates, casing, whitespace, and formats; loads 3NF tables; logs rejected rows.
5. Run `sql/03_queries_and_indexes.sql` — runs the 12 business queries and adds performance indexes.
6. Run `sql/04_views_procs_triggers.sql` — creates views, stored procedures, and capacity/audit triggers.
7. Run `sql/05_security.sql` — creates the three least-privilege MySQL user accounts.

### 2. Run the Front-Desk Application

```bash
# 1. Create and activate a virtual environment
python -m venv venv

# Windows (PowerShell)
venv\Scripts\Activate.ps1
# Windows (cmd)
venv\Scripts\activate.bat
# macOS / Linux
source venv/bin/activate

# 2. Install dependencies
pip install -r requirements.txt

# 3. Run the app (connects as fithub_frontdesk)
python app/fithub_app.py
```

---

## Project structure

```
fithub-db/
├── app/
│   └── fithub_app.py               # Python CLI front-desk app (parameterized queries)
├── data/                           # Original unedited CSV exports (7 files)
│   ├── members.csv
│   ├── plans.csv
│   ├── trainers.csv
│   ├── class_schedule.csv
│   ├── memberships.csv
│   ├── payments.csv
│   └── bookings.csv
├── diagram/
│   ├── fithub_erd.mwb              # MySQL Workbench EER model
│   └── fithub_erd.png              # Exported Crow's Foot ER diagram
├── exports/                        # CSV query exports from Part I
│   ├── query2_monthly_revenue.csv
│   └── nov2026_class_attendance.csv
├── sql/
│   ├── 01_schema.sql               # DDL: database, 3NF tables, PK/FK/CHECK/ENUM
│   ├── 02a_staging_and_load.sql    # All-text staging tables & LOAD DATA INFILE
│   ├── 02b_clean_and_insert.sql    # SQL data cleaning, import_rejects & cleaning_log
│   ├── 03_queries_and_indexes.sql  # 12 business queries + composite indexes & EXPLAIN
│   ├── 04_views_procs_triggers.sql # Views, stored procedures (incl. dynamic SQL) & triggers
│   ├── 05_security.sql             # Least-privilege MySQL users & GRANTs
│   ├── 06_backup_verify.sql        # Restore verification (checksums, totals, routines)
│   └── 07_sqa_tests.sql            # 11 SQA test cases
├── .gitignore
├── requirements.txt
└── README.md
```

---

## User manual (short version)

1. **Launch** `python app/fithub_app.py` — the client connects automatically using the restricted `fithub_frontdesk` account.
2. **Check class availability (Option 1)** enter a date (`YYYY-MM-DD`) to list all scheduled classes for that day of the week along with remaining spots (`places_left / capacity`).
3. **Book a member (Option 2)** — enter a member code (e.g., `M0001`), class ID, and date (`YYYY-MM-DD`). If the session is already at capacity, the database trigger (`trg_bookings_check_capacity`) blocks the insert and the app displays a friendly refusal message instead of crashing.
4. **View member history (Option 3)** — enter a member code to call `sp_member_history` and display their past/active memberships and booking counts by status.
5. **Troubleshooting** — if the app refuses to connect, verify MySQL 8.0 is running on `localhost:3306` and that `sql/05_security.sql` has been executed.

---

## Demo video

[LINK](https://youtu.be/_qZCAP-V3s8)

---

## Limitations

- CLI-based interface designed for single-terminal front-desk use (no web UI).
- Single gym branch; does not track multi-location room schedules or trainer shift conflicts.
- Uses static reference date (2026-11-30) for active membership and analytics queries per project specification.
- Database credentials for fithub_frontdesk are stored in local app configuration rather than environment variables or SSO.
