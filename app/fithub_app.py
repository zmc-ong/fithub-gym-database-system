import datetime
import mysql.connector
from mysql.connector import Error

DB_CONFIG = {
    "host": "localhost",
    "user": "fithub_frontdesk",
    "password": "FrontDesk#2026",
    "database": "fithub",
    "charset": "utf8mb4",
}

def get_connection():
    return mysql.connector.connect(**DB_CONFIG)

def show_classes_on_date():
    date_str = input("Enter date (YYYY-MM-DD): ").strip()
    try:
        dt = datetime.date.fromisoformat(date_str)
    except ValueError:
        print("Invalid date format. Please use YYYY-MM-DD.\n")
        return

    day_name = dt.strftime("%A")
    sql = """
        SELECT
            c.class_id,
            c.class_name,
            t.full_name AS trainer,
            TIME_FORMAT(c.start_time, '%H:%i') AS start_time,
            c.room,
            c.capacity,
            (c.capacity - COUNT(b.booking_id)) AS places_left
        FROM classes c
        JOIN trainers t ON c.trainer_code = t.trainer_code
        LEFT JOIN bookings b
            ON c.class_id = b.class_id
           AND b.class_date = %s
           AND b.status <> 'Cancelled'
        WHERE c.day_of_week = %s
        GROUP BY c.class_id, c.class_name, t.full_name, c.start_time, c.room, c.capacity
        ORDER BY c.start_time;
    """
    conn = get_connection()
    try:
        with conn.cursor(dictionary=True) as cur:
            cur.execute(sql, (date_str, day_name))
            rows = cur.fetchall()
            if not rows:
                print(f"No classes scheduled on {date_str} ({day_name}).\n")
                return
            print(f"\nClasses on {date_str} ({day_name}):")
            print(f"{'ID':<4} {'Class':<22} {'Trainer':<18} {'Time':<6} {'Room':<14} {'Left':<6}")
            print("-" * 74)
            for r in rows:
                print(f"{r['class_id']:<4} {r['class_name']:<22} {r['trainer']:<18} "
                      f"{r['start_time']:<6} {r['room']:<14} {r['places_left']}/{r['capacity']}")
            print()
    finally:
        conn.close()

def book_member_into_class():
    member_code = input("Enter Member Code (e.g., M0001): ").strip().upper()
    class_id_str = input("Enter Class ID: ").strip()
    date_str = input("Enter Class Date (YYYY-MM-DD): ").strip()

    if not class_id_str.isdigit():
        print("Class ID must be a number.\n")
        return

    sql = """
        INSERT INTO bookings (class_id, member_code, class_date, status)
        VALUES (%s, %s, %s, 'Booked');
    """
    conn = get_connection()
    try:
        with conn.cursor() as cur:
            cur.execute(sql, (int(class_id_str), member_code, date_str))
            conn.commit()
            print(f"Success! Booking #{cur.lastrowid} confirmed for {member_code}.\n")
    except Error as err:
        conn.rollback()
        if err.sqlstate == "45000":
            # Friendly message raised by trg_bookings_check_capacity
            print(f"Booking Refused: {err.msg}\n")
        elif err.errno == 1062:
            print("Booking Refused: This member is already booked into that class session.\n")
        elif err.errno == 1452:
            print("Booking Refused: Invalid Member Code or Class ID.\n")
        else:
            print(f"Database error: {err.msg}\n")
    finally:
        conn.close()

def show_member_history():
    member_code = input("Enter Member Code (e.g., M0001): ").strip().upper()
    conn = get_connection()
    try:
        with conn.cursor(dictionary=True) as cur:
            cur.execute("CALL sp_member_history(%s)", (member_code,))
            memberships = cur.fetchall()

            bookings = []
            if cur.nextset():
                bookings = cur.fetchall()

            print(f"\n--- Memberships for {member_code} ---")
            if not memberships:
                print("No memberships found.")
            else:
                for ms in memberships:
                    print(f"ID {ms['membership_id']}: {ms['plan_name']} (PHP {ms['price']}) | "
                          f"{ms['start_date']} to {ms['end_date']} [{ms['status']}]")

            print(f"\n--- Booking Summary for {member_code} ---")
            if not bookings:
                print("No bookings found.")
            else:
                for b in bookings:
                    print(f"{b['status']}: {b['booking_count']}")
            print()
    except Error as err:
        print(f"Error retrieving history: {err.msg}\n")
    finally:
        conn.close()

def main():
    while True:
        print("=== FitHub Front Desk System ===")
        print("1. Show classes on a date (with places left)")
        print("2. Book a member into a class")
        print("3. Show member history")
        print("4. Exit")
        choice = input("Select an option (1-4): ").strip()

        if choice == "1":
            show_classes_on_date()
        elif choice == "2":
            book_member_into_class()
        elif choice == "3":
            show_member_history()
        elif choice == "4":
            print("Goodbye!")
            break
        else:
            print("Invalid choice.\n")

if __name__ == "__main__":
    main()