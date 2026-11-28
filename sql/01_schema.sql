DROP DATABASE IF EXISTS fithub;
CREATE DATABASE fithub
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE fithub;

CREATE TABLE members (
    member_code VARCHAR(10) PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL,
    email       VARCHAR(150) NULL UNIQUE,
    phone       VARCHAR(25)  NOT NULL,
    birth_date  DATE         NOT NULL,
    join_date   DATE         NOT NULL
) ENGINE=InnoDB;

CREATE TABLE plans (
    plan_code       VARCHAR(10)   PRIMARY KEY,
    plan_name       VARCHAR(50)   NOT NULL UNIQUE,
    price           DECIMAL(10,2) NOT NULL CHECK (price > 0),
    duration_months INT           NOT NULL CHECK (duration_months > 0)
) ENGINE=InnoDB;

CREATE TABLE trainers (
    trainer_code VARCHAR(10)   PRIMARY KEY,
    full_name    VARCHAR(100)  NOT NULL UNIQUE,
    specialty    VARCHAR(50)   NOT NULL,
    hire_date    DATE          NOT NULL,
    hourly_rate  DECIMAL(10,2) NOT NULL CHECK (hourly_rate > 0)
) ENGINE=InnoDB;

CREATE TABLE classes (
    class_id     INT          PRIMARY KEY,
    class_name   VARCHAR(100) NOT NULL,
    trainer_code VARCHAR(10)  NOT NULL,
    day_of_week  ENUM('Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday') NOT NULL,
    start_time   TIME         NOT NULL,
    duration_min INT          NOT NULL CHECK (duration_min > 0),
    room         VARCHAR(50)  NOT NULL,
    capacity     INT          NOT NULL CHECK (capacity > 0),
    CONSTRAINT fk_classes_trainer FOREIGN KEY (trainer_code) REFERENCES trainers(trainer_code)
) ENGINE=InnoDB;

CREATE TABLE memberships (
    membership_id INT         PRIMARY KEY AUTO_INCREMENT,
    member_code   VARCHAR(10) NOT NULL,
    plan_code     VARCHAR(10) NOT NULL,
    start_date    DATE        NOT NULL,
    end_date      DATE        NOT NULL,
    status        ENUM('Active','Expired') NOT NULL,
    CONSTRAINT chk_membership_dates CHECK (end_date >= start_date),
    CONSTRAINT fk_memberships_member FOREIGN KEY (member_code) REFERENCES members(member_code),
    CONSTRAINT fk_memberships_plan   FOREIGN KEY (plan_code)   REFERENCES plans(plan_code)
) ENGINE=InnoDB;

CREATE TABLE payments (
    payment_id   INT           PRIMARY KEY AUTO_INCREMENT,
    member_code  VARCHAR(10)   NOT NULL,
    payment_date DATE          NOT NULL,
    amount       DECIMAL(10,2) NOT NULL CHECK (amount > 0),
    method       ENUM('Cash','Card','E-Wallet') NOT NULL,
    CONSTRAINT fk_payments_member FOREIGN KEY (member_code) REFERENCES members(member_code)
) ENGINE=InnoDB;

CREATE TABLE bookings (
    booking_id  INT         PRIMARY KEY AUTO_INCREMENT,
    class_id    INT         NOT NULL,
    member_code VARCHAR(10) NOT NULL,
    class_date  DATE        NOT NULL,
    status      ENUM('Booked','Attended','No-show','Cancelled') NOT NULL,
    CONSTRAINT uq_member_class_session UNIQUE (class_id, member_code, class_date),
    CONSTRAINT fk_bookings_class  FOREIGN KEY (class_id)    REFERENCES classes(class_id),
    CONSTRAINT fk_bookings_member FOREIGN KEY (member_code) REFERENCES members(member_code)
) ENGINE=InnoDB;

CREATE TABLE payment_audit (
    audit_id   INT           PRIMARY KEY AUTO_INCREMENT,
    payment_id INT           NOT NULL,
    old_amount DECIMAL(10,2) NOT NULL,
    new_amount DECIMAL(10,2) NOT NULL,
    changed_by VARCHAR(100)  NOT NULL,
    changed_at DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE import_rejects (
    reject_id     INT          PRIMARY KEY AUTO_INCREMENT,
    source_file   VARCHAR(50)  NOT NULL,
    raw_record    TEXT         NOT NULL,
    reject_reason VARCHAR(255) NOT NULL,
    logged_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE cleaning_log (
    log_id        INT          PRIMARY KEY AUTO_INCREMENT,
    source_file   VARCHAR(50)  NOT NULL,
    issue_found   VARCHAR(255) NOT NULL,
    rows_affected INT          NOT NULL,
    fix_applied   TEXT         NOT NULL
) ENGINE=InnoDB;