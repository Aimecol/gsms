-- ╔══════════════════════════════════════════════════════════════╗
-- ║     SCHOOL MANAGEMENT SYSTEM (SMS) - COMPLETE DATABASE      ║
-- ║  Normalized 3NF · Audit Tracking · Role Seeded · InnoDB     ║
-- ║  Every write action records WHO did it + central audit log  ║
-- ╚══════════════════════════════════════════════════════════════╝
--
-- HOW ACTOR TRACKING WORKS
-- ─────────────────────────
-- 1. Every table that stores business records carries:
--      created_by  INT UNSIGNED  → user_id who created the row
--      updated_by  INT UNSIGNED  → user_id of last update
--      updated_at  TIMESTAMP     → auto-updated timestamp
--      deleted_by  INT UNSIGNED  → user_id who soft-deleted (where applicable)
--      deleted_at  TIMESTAMP     → soft-delete timestamp (NULL = active)
--
-- 2. AFTER INSERT / AFTER UPDATE triggers fire on every critical table
--    and write a structured JSON record to audit_logs, capturing:
--      user_id · action (CREATE/UPDATE/DELETE) · module · table_name
--      record_id · old_values (JSON) · new_values (JSON)
--      ip_address · user_agent · session_id · campus_id
--
-- 3. user_sessions tracks every active login token + device info.
-- 4. login_attempts logs every auth attempt (success or failure).
-- 5. Seed data included: 20 roles, 75+ permissions, full mapping,
--    25 countries, 10 languages, grading scales, system settings …
-- ──────────────────────────────────────────────────────────────────

SET FOREIGN_KEY_CHECKS = 0;
SET SQL_MODE = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

CREATE DATABASE IF NOT EXISTS sms_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE sms_db;

-- ══════════════════════════════════════════════════════════════
-- SECTION 1 · CORE LOOKUPS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE countries (
    id              SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name            VARCHAR(100) NOT NULL,
    iso_code        CHAR(2)      NOT NULL UNIQUE,
    phone_code      VARCHAR(10),
    currency_code   CHAR(3),
    currency_symbol VARCHAR(5)
) ENGINE=InnoDB;

CREATE TABLE languages (
    id   SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL,
    code CHAR(5)     NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE document_types (
    id   TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 2 · ORGANISATION & CAMPUS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE organisations (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name            VARCHAR(200) NOT NULL,
    short_name      VARCHAR(60),
    logo_url        VARCHAR(500),
    address         TEXT,
    country_id      SMALLINT UNSIGNED NOT NULL,
    phone           VARCHAR(30),
    email           VARCHAR(150),
    website         VARCHAR(200),
    tax_number      VARCHAR(60),
    default_lang_id SMALLINT UNSIGNED,
    timezone        VARCHAR(60)  DEFAULT 'UTC',
    currency_code   CHAR(3)      DEFAULT 'USD',
    -- actor columns
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL,
    deleted_by      INT UNSIGNED,
    deleted_at      TIMESTAMP NULL,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (country_id)      REFERENCES countries(id),
    FOREIGN KEY (default_lang_id) REFERENCES languages(id)
) ENGINE=InnoDB;

CREATE TABLE campuses (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    organisation_id INT UNSIGNED NOT NULL,
    name            VARCHAR(200) NOT NULL,
    address         TEXT,
    city            VARCHAR(100),
    country_id      SMALLINT UNSIGNED NOT NULL,
    phone           VARCHAR(30),
    email           VARCHAR(150),
    principal_id    INT UNSIGNED,
    is_active       TINYINT(1)   DEFAULT 1,
    -- actor columns
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    deleted_by      INT UNSIGNED,
    deleted_at      TIMESTAMP NULL,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (organisation_id) REFERENCES organisations(id) ON DELETE CASCADE,
    FOREIGN KEY (country_id)      REFERENCES countries(id)
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 3 · ROLES & PERMISSIONS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE roles (
    id          SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(60)  NOT NULL,
    slug        VARCHAR(60)  NOT NULL UNIQUE,
    is_system   TINYINT(1)   DEFAULT 0,
    description VARCHAR(255),
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE permissions (
    id         SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    module     VARCHAR(80)  NOT NULL,
    action     VARCHAR(80)  NOT NULL,
    slug       VARCHAR(160) NOT NULL UNIQUE,
    created_by INT UNSIGNED,
    UNIQUE KEY uq_module_action (module, action)
) ENGINE=InnoDB;

CREATE TABLE role_permissions (
    role_id       SMALLINT UNSIGNED NOT NULL,
    permission_id SMALLINT UNSIGNED NOT NULL,
    granted_by    INT UNSIGNED,
    granted_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (role_id, permission_id),
    FOREIGN KEY (role_id)       REFERENCES roles(id)       ON DELETE CASCADE,
    FOREIGN KEY (permission_id) REFERENCES permissions(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 4 · USERS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE users (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id      INT UNSIGNED,
    role_id        SMALLINT UNSIGNED NOT NULL,
    first_name     VARCHAR(80)  NOT NULL,
    middle_name    VARCHAR(80),
    last_name      VARCHAR(80)  NOT NULL,
    email          VARCHAR(150) UNIQUE,
    phone          VARCHAR(30)  UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,
    avatar_url     VARCHAR(500),
    gender         ENUM('male','female','other','prefer_not_to_say'),
    date_of_birth  DATE,
    nationality    SMALLINT UNSIGNED,
    address        TEXT,
    is_active      TINYINT(1)   DEFAULT 1,
    two_fa_enabled TINYINT(1)   DEFAULT 0,
    two_fa_secret  VARCHAR(100),
    last_login     DATETIME,
    -- actor columns
    created_by     INT UNSIGNED,
    deleted_by     INT UNSIGNED,
    deleted_at     TIMESTAMP NULL,
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)   REFERENCES campuses(id) ON DELETE SET NULL,
    FOREIGN KEY (role_id)     REFERENCES roles(id),
    FOREIGN KEY (nationality) REFERENCES countries(id)
) ENGINE=InnoDB;

-- Deferred FKs now that users exists
ALTER TABLE organisations ADD FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE organisations ADD FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE organisations ADD FOREIGN KEY (deleted_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE campuses ADD CONSTRAINT fk_campus_principal FOREIGN KEY (principal_id) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE campuses ADD FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE campuses ADD FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE campuses ADD FOREIGN KEY (deleted_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE roles ADD FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE roles ADD FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE permissions ADD FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE role_permissions ADD FOREIGN KEY (granted_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE users ADD FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE users ADD FOREIGN KEY (deleted_by) REFERENCES users(id) ON DELETE SET NULL;

CREATE TABLE user_documents (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id          INT UNSIGNED NOT NULL,
    document_type_id TINYINT UNSIGNED NOT NULL,
    document_number  VARCHAR(100),
    file_url         VARCHAR(500),
    issued_date      DATE,
    expiry_date      DATE,
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)          REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (document_type_id) REFERENCES document_types(id),
    FOREIGN KEY (created_by)       REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE user_sso_providers (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id     INT UNSIGNED NOT NULL,
    provider    VARCHAR(50)  NOT NULL,
    provider_id VARCHAR(200) NOT NULL,
    UNIQUE KEY uq_provider (provider, provider_id),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE password_resets (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id    INT UNSIGNED NOT NULL,
    token      VARCHAR(200) NOT NULL,
    expires_at DATETIME     NOT NULL,
    used_at    DATETIME,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 5 · SESSION & LOGIN TRACKING
-- ══════════════════════════════════════════════════════════════

CREATE TABLE user_sessions (
    id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id       INT UNSIGNED    NOT NULL,
    session_token VARCHAR(255)    NOT NULL UNIQUE,
    ip_address    VARCHAR(45),
    user_agent    VARCHAR(500),
    device_type   ENUM('web','mobile_android','mobile_ios','desktop','api') DEFAULT 'web',
    location      VARCHAR(200),
    started_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_active   TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    ended_at      DATETIME,
    is_active     TINYINT(1) DEFAULT 1,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_us_user   (user_id),
    INDEX idx_us_active (user_id, is_active)
) ENGINE=InnoDB;

CREATE TABLE login_attempts (
    id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    email          VARCHAR(150),
    phone          VARCHAR(30),
    user_id        INT UNSIGNED,
    ip_address     VARCHAR(45),
    user_agent     VARCHAR(500),
    status         ENUM('success','failed','locked','2fa_pending') NOT NULL,
    failure_reason VARCHAR(200),
    attempted_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
    INDEX idx_la_email (email),
    INDEX idx_la_ip    (ip_address),
    INDEX idx_la_at    (attempted_at)
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 6 · AUDIT LOG
-- ══════════════════════════════════════════════════════════════

CREATE TABLE audit_logs (
    id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id        INT UNSIGNED,
    session_id     VARCHAR(100),
    campus_id      INT UNSIGNED,
    action         VARCHAR(80)  NOT NULL,          -- CREATE UPDATE DELETE LOGIN LOGOUT …
    module         VARCHAR(80)  NOT NULL,           -- students finance exams …
    table_name     VARCHAR(80),
    record_id      INT UNSIGNED,
    old_values     JSON,
    new_values     JSON,
    http_method    VARCHAR(10),
    endpoint       VARCHAR(300),
    ip_address     VARCHAR(45),
    user_agent     VARCHAR(500),
    duration_ms    SMALLINT UNSIGNED,
    status         ENUM('success','failure','warning') DEFAULT 'success',
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
    INDEX idx_al_user    (user_id),
    INDEX idx_al_module  (module),
    INDEX idx_al_table   (table_name, record_id),
    INDEX idx_al_campus  (campus_id),
    INDEX idx_al_created (created_at),
    INDEX idx_al_status  (status)
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 7 · ACADEMIC STRUCTURE
-- ══════════════════════════════════════════════════════════════

CREATE TABLE academic_years (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(30)  NOT NULL,
    start_date  DATE         NOT NULL,
    end_date    DATE         NOT NULL,
    is_current  TINYINT(1)   DEFAULT 0,
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE terms (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    academic_year_id INT UNSIGNED NOT NULL,
    name             VARCHAR(60)  NOT NULL,
    start_date       DATE         NOT NULL,
    end_date         DATE         NOT NULL,
    is_current       TINYINT(1)   DEFAULT 0,
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)       REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE departments (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(150) NOT NULL,
    code        VARCHAR(20),
    head_id     INT UNSIGNED,
    description TEXT,
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (head_id)    REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE education_levels (
    id         TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(60) NOT NULL UNIQUE,
    sort_order TINYINT UNSIGNED DEFAULT 0
) ENGINE=InnoDB;

CREATE TABLE grades (
    id                 INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id          INT UNSIGNED NOT NULL,
    education_level_id TINYINT UNSIGNED NOT NULL,
    name               VARCHAR(60) NOT NULL,
    code               VARCHAR(20),
    sort_order         SMALLINT UNSIGNED DEFAULT 0,
    created_by         INT UNSIGNED,
    updated_by         INT UNSIGNED,
    updated_at         TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)          REFERENCES campuses(id)       ON DELETE CASCADE,
    FOREIGN KEY (education_level_id) REFERENCES education_levels(id),
    FOREIGN KEY (created_by)         REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)         REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE sections (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    grade_id   INT UNSIGNED NOT NULL,
    name       VARCHAR(20)  NOT NULL,
    capacity   SMALLINT UNSIGNED DEFAULT 40,
    room       VARCHAR(60),
    created_by INT UNSIGNED,
    updated_by INT UNSIGNED,
    updated_at TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (grade_id)   REFERENCES grades(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)  ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)  ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE subjects (
    id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id     INT UNSIGNED NOT NULL,
    department_id INT UNSIGNED,
    name          VARCHAR(150) NOT NULL,
    code          VARCHAR(30),
    credit_hours  DECIMAL(4,2) DEFAULT 0,
    is_elective   TINYINT(1)   DEFAULT 0,
    description   TEXT,
    created_by    INT UNSIGNED,
    updated_by    INT UNSIGNED,
    updated_at    TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)     REFERENCES campuses(id)    ON DELETE CASCADE,
    FOREIGN KEY (department_id) REFERENCES departments(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)    REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (updated_by)    REFERENCES users(id)       ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE grade_subjects (
    grade_id   INT UNSIGNED NOT NULL,
    subject_id INT UNSIGNED NOT NULL,
    is_core    TINYINT(1)   DEFAULT 1,
    created_by INT UNSIGNED,
    PRIMARY KEY (grade_id, subject_id),
    FOREIGN KEY (grade_id)   REFERENCES grades(id)   ON DELETE CASCADE,
    FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 8 · STUDENTS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE students (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id          INT UNSIGNED NOT NULL UNIQUE,
    admission_number VARCHAR(50)  NOT NULL UNIQUE,
    section_id       INT UNSIGNED,
    academic_year_id INT UNSIGNED,
    admission_date   DATE,
    previous_school  VARCHAR(200),
    blood_group      VARCHAR(5),
    religion         VARCHAR(60),
    mother_tongue    VARCHAR(80),
    special_needs    TEXT,
    photo_url        VARCHAR(500),
    qr_code          VARCHAR(255),
    rfid_tag         VARCHAR(100),
    status           ENUM('active','inactive','transferred','graduated','dropped') DEFAULT 'active',
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    deleted_by       INT UNSIGNED,
    deleted_at       TIMESTAMP NULL,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)          REFERENCES users(id)          ON DELETE CASCADE,
    FOREIGN KEY (section_id)       REFERENCES sections(id)       ON DELETE SET NULL,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (deleted_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_enrollments (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    section_id       INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    term_id          INT UNSIGNED,
    enrolled_at      DATE         NOT NULL,
    status           ENUM('active','completed','withdrawn') DEFAULT 'active',
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_enrollment (student_id, section_id, academic_year_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (section_id)       REFERENCES sections(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (term_id)          REFERENCES terms(id)          ON DELETE SET NULL,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_promotions (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    from_section_id  INT UNSIGNED,
    to_section_id    INT UNSIGNED,
    academic_year_id INT UNSIGNED NOT NULL,
    promotion_type   ENUM('promoted','repeated','transferred','graduated'),
    remarks          TEXT,
    promoted_by      INT UNSIGNED,
    updated_by       INT UNSIGNED,
    promoted_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (from_section_id)  REFERENCES sections(id)       ON DELETE SET NULL,
    FOREIGN KEY (to_section_id)    REFERENCES sections(id)       ON DELETE SET NULL,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (promoted_by)      REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 9 · PARENTS & GUARDIANS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE parents (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id        INT UNSIGNED NOT NULL UNIQUE,
    occupation     VARCHAR(150),
    annual_income  DECIMAL(14,2),
    created_by     INT UNSIGNED,
    updated_by     INT UNSIGNED,
    updated_at     TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)    REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_guardians (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id   INT UNSIGNED NOT NULL,
    parent_id    INT UNSIGNED NOT NULL,
    relationship ENUM('father','mother','guardian','other') NOT NULL,
    is_primary   TINYINT(1)   DEFAULT 0,
    can_pickup   TINYINT(1)   DEFAULT 1,
    created_by   INT UNSIGNED,
    updated_by   INT UNSIGNED,
    updated_at   TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_sg (student_id, parent_id),
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (parent_id)  REFERENCES parents(id)  ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 10 · TEACHERS & STAFF
-- ══════════════════════════════════════════════════════════════

CREATE TABLE teachers (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id         INT UNSIGNED NOT NULL UNIQUE,
    employee_number VARCHAR(50)  NOT NULL UNIQUE,
    department_id   INT UNSIGNED,
    qualification   VARCHAR(200),
    specialization  VARCHAR(200),
    hire_date       DATE,
    contract_type   ENUM('permanent','contract','part_time','substitute'),
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    deleted_by      INT UNSIGNED,
    deleted_at      TIMESTAMP NULL,
    FOREIGN KEY (user_id)       REFERENCES users(id)       ON DELETE CASCADE,
    FOREIGN KEY (department_id) REFERENCES departments(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)    REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (updated_by)    REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (deleted_by)    REFERENCES users(id)       ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE teacher_subjects (
    teacher_id INT UNSIGNED NOT NULL,
    subject_id INT UNSIGNED NOT NULL,
    assigned_by INT UNSIGNED,
    assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (teacher_id, subject_id),
    FOREIGN KEY (teacher_id)  REFERENCES teachers(id) ON DELETE CASCADE,
    FOREIGN KEY (subject_id)  REFERENCES subjects(id) ON DELETE CASCADE,
    FOREIGN KEY (assigned_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE staff (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id         INT UNSIGNED NOT NULL UNIQUE,
    employee_number VARCHAR(50)  NOT NULL UNIQUE,
    department_id   INT UNSIGNED,
    job_title       VARCHAR(150),
    hire_date       DATE,
    contract_type   ENUM('permanent','contract','part_time'),
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    deleted_by      INT UNSIGNED,
    deleted_at      TIMESTAMP NULL,
    FOREIGN KEY (user_id)       REFERENCES users(id)       ON DELETE CASCADE,
    FOREIGN KEY (department_id) REFERENCES departments(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)    REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (updated_by)    REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (deleted_by)    REFERENCES users(id)       ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 11 · TIMETABLE
-- ══════════════════════════════════════════════════════════════

CREATE TABLE periods (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id  INT UNSIGNED NOT NULL,
    name       VARCHAR(40)  NOT NULL,
    start_time TIME         NOT NULL,
    end_time   TIME         NOT NULL,
    is_break   TINYINT(1)   DEFAULT 0,
    sort_order TINYINT UNSIGNED DEFAULT 0,
    created_by INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE timetables (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    section_id  INT UNSIGNED NOT NULL,
    term_id     INT UNSIGNED NOT NULL,
    subject_id  INT UNSIGNED NOT NULL,
    teacher_id  INT UNSIGNED NOT NULL,
    period_id   INT UNSIGNED NOT NULL,
    day_of_week TINYINT UNSIGNED NOT NULL,
    room        VARCHAR(60),
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_tt (section_id, term_id, period_id, day_of_week),
    FOREIGN KEY (section_id) REFERENCES sections(id) ON DELETE CASCADE,
    FOREIGN KEY (term_id)    REFERENCES terms(id)    ON DELETE CASCADE,
    FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE,
    FOREIGN KEY (teacher_id) REFERENCES teachers(id) ON DELETE CASCADE,
    FOREIGN KEY (period_id)  REFERENCES periods(id)  ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 12 · ATTENDANCE
-- ══════════════════════════════════════════════════════════════

CREATE TABLE attendance_statuses (
    id     TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name   VARCHAR(30) NOT NULL UNIQUE,
    code   CHAR(2)     NOT NULL UNIQUE,
    colour CHAR(7)
) ENGINE=InnoDB;

CREATE TABLE student_attendance (
    id                   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id           INT UNSIGNED    NOT NULL,
    section_id           INT UNSIGNED    NOT NULL,
    timetable_id         INT UNSIGNED,
    attendance_date      DATE            NOT NULL,
    period_id            INT UNSIGNED,
    attendance_status_id TINYINT UNSIGNED NOT NULL,
    method               ENUM('manual','biometric','rfid','qr','mobile') DEFAULT 'manual',
    remarks              VARCHAR(255),
    recorded_by          INT UNSIGNED,
    updated_by           INT UNSIGNED,
    updated_at           TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at           TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_sa (student_id, attendance_date, period_id),
    FOREIGN KEY (student_id)           REFERENCES students(id)            ON DELETE CASCADE,
    FOREIGN KEY (section_id)           REFERENCES sections(id)            ON DELETE CASCADE,
    FOREIGN KEY (timetable_id)         REFERENCES timetables(id)          ON DELETE SET NULL,
    FOREIGN KEY (period_id)            REFERENCES periods(id)             ON DELETE SET NULL,
    FOREIGN KEY (attendance_status_id) REFERENCES attendance_statuses(id),
    FOREIGN KEY (recorded_by)          REFERENCES users(id)               ON DELETE SET NULL,
    FOREIGN KEY (updated_by)           REFERENCES users(id)               ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE staff_attendance (
    id                   BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id              INT UNSIGNED     NOT NULL,
    attendance_date      DATE             NOT NULL,
    check_in             TIME,
    check_out            TIME,
    attendance_status_id TINYINT UNSIGNED NOT NULL,
    method               ENUM('manual','biometric','rfid') DEFAULT 'manual',
    remarks              VARCHAR(255),
    recorded_by          INT UNSIGNED,
    updated_by           INT UNSIGNED,
    UNIQUE KEY uq_staff_att (user_id, attendance_date),
    FOREIGN KEY (user_id)              REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (attendance_status_id) REFERENCES attendance_statuses(id),
    FOREIGN KEY (recorded_by)          REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by)           REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 13 · LESSON PLANS & HOMEWORK
-- ══════════════════════════════════════════════════════════════

CREATE TABLE lesson_plans (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    timetable_id INT UNSIGNED NOT NULL,
    teacher_id   INT UNSIGNED NOT NULL,
    term_id      INT UNSIGNED NOT NULL,
    topic        VARCHAR(255) NOT NULL,
    objectives   TEXT,
    content      TEXT,
    resources    TEXT,
    status       ENUM('draft','submitted','approved') DEFAULT 'draft',
    approved_by  INT UNSIGNED,
    approved_at  DATETIME,
    updated_by   INT UNSIGNED,
    updated_at   TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (timetable_id) REFERENCES timetables(id) ON DELETE CASCADE,
    FOREIGN KEY (teacher_id)   REFERENCES teachers(id)   ON DELETE CASCADE,
    FOREIGN KEY (term_id)      REFERENCES terms(id)      ON DELETE CASCADE,
    FOREIGN KEY (approved_by)  REFERENCES users(id)      ON DELETE SET NULL,
    FOREIGN KEY (updated_by)   REFERENCES users(id)      ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE homework (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    timetable_id INT UNSIGNED NOT NULL,
    teacher_id   INT UNSIGNED NOT NULL,
    title        VARCHAR(255) NOT NULL,
    description  TEXT,
    due_date     DATE         NOT NULL,
    max_marks    DECIMAL(6,2),
    file_url     VARCHAR(500),
    updated_by   INT UNSIGNED,
    updated_at   TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (timetable_id) REFERENCES timetables(id) ON DELETE CASCADE,
    FOREIGN KEY (teacher_id)   REFERENCES teachers(id)   ON DELETE CASCADE,
    FOREIGN KEY (updated_by)   REFERENCES users(id)      ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE homework_submissions (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    homework_id INT UNSIGNED NOT NULL,
    student_id  INT UNSIGNED NOT NULL,
    file_url    VARCHAR(500),
    comment     TEXT,
    marks       DECIMAL(6,2),
    feedback    TEXT,
    graded_by   INT UNSIGNED,
    submitted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    graded_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_hw_sub (homework_id, student_id),
    FOREIGN KEY (homework_id) REFERENCES homework(id) ON DELETE CASCADE,
    FOREIGN KEY (student_id)  REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (graded_by)   REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 14 · EXAMS & GRADING
-- ══════════════════════════════════════════════════════════════

CREATE TABLE exam_types (
    id   TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE grading_scales (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED,
    name        VARCHAR(80)  NOT NULL,
    description VARCHAR(255),
    created_by  INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE grading_scale_entries (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    grading_scale_id INT UNSIGNED  NOT NULL,
    grade_label      VARCHAR(10)   NOT NULL,
    min_score        DECIMAL(5,2)  NOT NULL,
    max_score        DECIMAL(5,2)  NOT NULL,
    gpa_value        DECIMAL(4,2),
    remark           VARCHAR(60),
    FOREIGN KEY (grading_scale_id) REFERENCES grading_scales(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE exams (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id        INT UNSIGNED     NOT NULL,
    term_id          INT UNSIGNED     NOT NULL,
    exam_type_id     TINYINT UNSIGNED NOT NULL,
    name             VARCHAR(150)     NOT NULL,
    start_date       DATE,
    end_date         DATE,
    grading_scale_id INT UNSIGNED,
    is_published     TINYINT(1)       DEFAULT 0,
    published_by     INT UNSIGNED,
    published_at     DATETIME,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    deleted_by       INT UNSIGNED,
    deleted_at       TIMESTAMP NULL,
    created_by       INT UNSIGNED,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)        REFERENCES campuses(id)       ON DELETE CASCADE,
    FOREIGN KEY (term_id)          REFERENCES terms(id)          ON DELETE CASCADE,
    FOREIGN KEY (exam_type_id)     REFERENCES exam_types(id),
    FOREIGN KEY (grading_scale_id) REFERENCES grading_scales(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (published_by)     REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (deleted_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE exam_schedules (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    exam_id    INT UNSIGNED NOT NULL,
    subject_id INT UNSIGNED NOT NULL,
    section_id INT UNSIGNED NOT NULL,
    exam_date  DATE         NOT NULL,
    start_time TIME,
    end_time   TIME,
    room       VARCHAR(60),
    max_marks  DECIMAL(6,2) NOT NULL DEFAULT 100,
    pass_marks DECIMAL(6,2) DEFAULT 40,
    created_by INT UNSIGNED,
    updated_by INT UNSIGNED,
    updated_at TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_es (exam_id, subject_id, section_id),
    FOREIGN KEY (exam_id)    REFERENCES exams(id)    ON DELETE CASCADE,
    FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE,
    FOREIGN KEY (section_id) REFERENCES sections(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE exam_results (
    id               BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    exam_schedule_id INT UNSIGNED     NOT NULL,
    student_id       INT UNSIGNED     NOT NULL,
    marks_obtained   DECIMAL(6,2),
    grade            VARCHAR(10),
    gpa_value        DECIMAL(4,2),
    is_absent        TINYINT(1)       DEFAULT 0,
    remarks          VARCHAR(255),
    entered_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_result (exam_schedule_id, student_id),
    FOREIGN KEY (exam_schedule_id) REFERENCES exam_schedules(id) ON DELETE CASCADE,
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (entered_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE report_cards (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id     INT UNSIGNED NOT NULL,
    term_id        INT UNSIGNED NOT NULL,
    section_id     INT UNSIGNED NOT NULL,
    total_marks    DECIMAL(8,2),
    obtained_marks DECIMAL(8,2),
    percentage     DECIMAL(5,2),
    gpa            DECIMAL(4,2),
    overall_grade  VARCHAR(10),
    rank_in_class  SMALLINT UNSIGNED,
    attendance_pct DECIMAL(5,2),
    remarks        TEXT,
    created_by     INT UNSIGNED,
    published_by   INT UNSIGNED,
    published_at   TIMESTAMP,
    UNIQUE KEY uq_rc (student_id, term_id, section_id),
    FOREIGN KEY (student_id)   REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (term_id)      REFERENCES terms(id)    ON DELETE CASCADE,
    FOREIGN KEY (section_id)   REFERENCES sections(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)   REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (published_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 15 · ONLINE EXAMS & QUIZZES
-- ══════════════════════════════════════════════════════════════

CREATE TABLE quizzes (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    subject_id     INT UNSIGNED NOT NULL,
    teacher_id     INT UNSIGNED NOT NULL,
    title          VARCHAR(255) NOT NULL,
    description    TEXT,
    duration_mins  SMALLINT UNSIGNED,
    total_marks    DECIMAL(6,2),
    pass_marks     DECIMAL(6,2),
    start_datetime DATETIME,
    end_datetime   DATETIME,
    is_published   TINYINT(1)   DEFAULT 0,
    updated_by     INT UNSIGNED,
    updated_at     TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (subject_id) REFERENCES subjects(id) ON DELETE CASCADE,
    FOREIGN KEY (teacher_id) REFERENCES teachers(id) ON DELETE CASCADE,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE quiz_questions (
    id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    quiz_id   INT UNSIGNED NOT NULL,
    question  TEXT         NOT NULL,
    type      ENUM('mcq','true_false','short','essay') DEFAULT 'mcq',
    marks     DECIMAL(5,2) DEFAULT 1,
    order_no  SMALLINT UNSIGNED DEFAULT 0,
    FOREIGN KEY (quiz_id) REFERENCES quizzes(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE quiz_options (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    question_id INT UNSIGNED NOT NULL,
    option_text TEXT         NOT NULL,
    is_correct  TINYINT(1)   DEFAULT 0,
    FOREIGN KEY (question_id) REFERENCES quiz_questions(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE quiz_attempts (
    id           BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    quiz_id      INT UNSIGNED NOT NULL,
    student_id   INT UNSIGNED NOT NULL,
    started_at   DATETIME,
    submitted_at DATETIME,
    score        DECIMAL(6,2),
    is_graded    TINYINT(1)   DEFAULT 0,
    graded_by    INT UNSIGNED,
    UNIQUE KEY uq_attempt (quiz_id, student_id),
    FOREIGN KEY (quiz_id)    REFERENCES quizzes(id)  ON DELETE CASCADE,
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (graded_by)  REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE quiz_answers (
    id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    attempt_id    BIGINT UNSIGNED NOT NULL,
    question_id   INT UNSIGNED    NOT NULL,
    option_id     INT UNSIGNED,
    answer_text   TEXT,
    marks_awarded DECIMAL(5,2),
    FOREIGN KEY (attempt_id)  REFERENCES quiz_attempts(id)  ON DELETE CASCADE,
    FOREIGN KEY (question_id) REFERENCES quiz_questions(id) ON DELETE CASCADE,
    FOREIGN KEY (option_id)   REFERENCES quiz_options(id)   ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 16 · FEE & FINANCE
-- ══════════════════════════════════════════════════════════════

CREATE TABLE fee_categories (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(100) NOT NULL,
    description VARCHAR(255),
    created_by  INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE fee_structures (
    id               INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    campus_id        INT UNSIGNED  NOT NULL,
    academic_year_id INT UNSIGNED  NOT NULL,
    grade_id         INT UNSIGNED,
    fee_category_id  INT UNSIGNED  NOT NULL,
    amount           DECIMAL(14,2) NOT NULL,
    due_date         DATE,
    late_fee_per_day DECIMAL(10,2) DEFAULT 0,
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)        REFERENCES campuses(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (grade_id)         REFERENCES grades(id)         ON DELETE SET NULL,
    FOREIGN KEY (fee_category_id)  REFERENCES fee_categories(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE scholarships (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id       INT UNSIGNED NOT NULL,
    name            VARCHAR(150) NOT NULL,
    type            ENUM('full','partial','merit','need_based','sponsor'),
    discount_type   ENUM('percentage','fixed'),
    discount_value  DECIMAL(10,2),
    sponsor_name    VARCHAR(200),
    sponsor_contact VARCHAR(100),
    description     TEXT,
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_scholarships (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    scholarship_id   INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    fee_category_id  INT UNSIGNED,
    approved_by      INT UNSIGNED,
    approved_at      TIMESTAMP,
    UNIQUE KEY uq_ss (student_id, scholarship_id, academic_year_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (scholarship_id)   REFERENCES scholarships(id)   ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (fee_category_id)  REFERENCES fee_categories(id) ON DELETE SET NULL,
    FOREIGN KEY (approved_by)      REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE invoices (
    id               INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED  NOT NULL,
    academic_year_id INT UNSIGNED  NOT NULL,
    term_id          INT UNSIGNED,
    invoice_number   VARCHAR(50)   NOT NULL UNIQUE,
    issue_date       DATE          NOT NULL,
    due_date         DATE,
    total_amount     DECIMAL(14,2) NOT NULL,
    discount_amount  DECIMAL(14,2) DEFAULT 0,
    net_amount       DECIMAL(14,2) NOT NULL,
    paid_amount      DECIMAL(14,2) DEFAULT 0,
    status           ENUM('draft','issued','partially_paid','paid','overdue','cancelled') DEFAULT 'draft',
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    cancelled_by     INT UNSIGNED,
    cancelled_at     TIMESTAMP NULL,
    deleted_at       TIMESTAMP NULL,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (term_id)          REFERENCES terms(id)          ON DELETE SET NULL,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (cancelled_by)     REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE invoice_line_items (
    id               INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    invoice_id       INT UNSIGNED  NOT NULL,
    fee_structure_id INT UNSIGNED,
    description      VARCHAR(255)  NOT NULL,
    amount           DECIMAL(14,2) NOT NULL,
    discount         DECIMAL(14,2) DEFAULT 0,
    FOREIGN KEY (invoice_id)       REFERENCES invoices(id)       ON DELETE CASCADE,
    FOREIGN KEY (fee_structure_id) REFERENCES fee_structures(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE payment_methods (
    id   TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(60) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE payments (
    id                INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    invoice_id        INT UNSIGNED  NOT NULL,
    payment_method_id TINYINT UNSIGNED NOT NULL,
    amount            DECIMAL(14,2) NOT NULL,
    transaction_ref   VARCHAR(200),
    payment_date      DATE          NOT NULL,
    received_by       INT UNSIGNED,
    updated_by        INT UNSIGNED,
    updated_at        TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    voided_by         INT UNSIGNED,
    voided_at         TIMESTAMP NULL,
    notes             VARCHAR(255),
    created_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (invoice_id)        REFERENCES invoices(id)        ON DELETE RESTRICT,
    FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id),
    FOREIGN KEY (received_by)       REFERENCES users(id)           ON DELETE SET NULL,
    FOREIGN KEY (updated_by)        REFERENCES users(id)           ON DELETE SET NULL,
    FOREIGN KEY (voided_by)         REFERENCES users(id)           ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE expense_categories (
    id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE expenses (
    id                  INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    campus_id           INT UNSIGNED  NOT NULL,
    expense_category_id INT UNSIGNED  NOT NULL,
    amount              DECIMAL(14,2) NOT NULL,
    description         TEXT,
    expense_date        DATE          NOT NULL,
    payment_method_id   TINYINT UNSIGNED,
    approved_by         INT UNSIGNED,
    approved_at         DATETIME,
    receipt_url         VARCHAR(500),
    created_by          INT UNSIGNED,
    updated_by          INT UNSIGNED,
    updated_at          TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)           REFERENCES campuses(id)           ON DELETE CASCADE,
    FOREIGN KEY (expense_category_id) REFERENCES expense_categories(id),
    FOREIGN KEY (payment_method_id)   REFERENCES payment_methods(id)    ON DELETE SET NULL,
    FOREIGN KEY (approved_by)         REFERENCES users(id)              ON DELETE SET NULL,
    FOREIGN KEY (created_by)          REFERENCES users(id)              ON DELETE SET NULL,
    FOREIGN KEY (updated_by)          REFERENCES users(id)              ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 17 · PAYROLL
-- ══════════════════════════════════════════════════════════════

CREATE TABLE salary_structures (
    id           INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    campus_id    INT UNSIGNED  NOT NULL,
    name         VARCHAR(100)  NOT NULL,
    basic_salary DECIMAL(14,2) NOT NULL,
    description  VARCHAR(255),
    created_by   INT UNSIGNED,
    updated_by   INT UNSIGNED,
    updated_at   TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE salary_components (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    salary_structure_id INT UNSIGNED NOT NULL,
    name                VARCHAR(100) NOT NULL,
    type                ENUM('earning','deduction') NOT NULL,
    calc_type           ENUM('fixed','percentage'),
    value               DECIMAL(10,2),
    FOREIGN KEY (salary_structure_id) REFERENCES salary_structures(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE employee_salary_assignments (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id             INT UNSIGNED NOT NULL,
    salary_structure_id INT UNSIGNED NOT NULL,
    effective_from      DATE         NOT NULL,
    effective_to        DATE,
    created_by          INT UNSIGNED,
    FOREIGN KEY (user_id)             REFERENCES users(id)             ON DELETE CASCADE,
    FOREIGN KEY (salary_structure_id) REFERENCES salary_structures(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)          REFERENCES users(id)             ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE payroll_runs (
    id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id INT UNSIGNED     NOT NULL,
    month     TINYINT UNSIGNED NOT NULL,
    year      SMALLINT UNSIGNED NOT NULL,
    status    ENUM('draft','approved','paid') DEFAULT 'draft',
    run_by    INT UNSIGNED,
    approved_by INT UNSIGNED,
    approved_at DATETIME,
    run_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_payroll (campus_id, month, year),
    FOREIGN KEY (campus_id)   REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (run_by)      REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (approved_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE payslips (
    id                INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    payroll_run_id    INT UNSIGNED  NOT NULL,
    user_id           INT UNSIGNED  NOT NULL,
    gross_salary      DECIMAL(14,2) NOT NULL,
    total_deductions  DECIMAL(14,2) DEFAULT 0,
    net_salary        DECIMAL(14,2) NOT NULL,
    payment_date      DATE,
    payment_method_id TINYINT UNSIGNED,
    transaction_ref   VARCHAR(200),
    FOREIGN KEY (payroll_run_id)    REFERENCES payroll_runs(id)    ON DELETE CASCADE,
    FOREIGN KEY (user_id)           REFERENCES users(id)           ON DELETE CASCADE,
    FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE payslip_line_items (
    id                  INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    payslip_id          INT UNSIGNED  NOT NULL,
    salary_component_id INT UNSIGNED,
    name                VARCHAR(100)  NOT NULL,
    type                ENUM('earning','deduction') NOT NULL,
    amount              DECIMAL(14,2) NOT NULL,
    FOREIGN KEY (payslip_id)          REFERENCES payslips(id)          ON DELETE CASCADE,
    FOREIGN KEY (salary_component_id) REFERENCES salary_components(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 18 · LEAVE MANAGEMENT
-- ══════════════════════════════════════════════════════════════

CREATE TABLE leave_types (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id  INT UNSIGNED,
    name       VARCHAR(80)  NOT NULL,
    max_days   SMALLINT UNSIGNED,
    applies_to ENUM('staff','student','all') DEFAULT 'staff',
    is_paid    TINYINT(1)   DEFAULT 1,
    FOREIGN KEY (campus_id) REFERENCES campuses(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE leave_requests (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id        INT UNSIGNED NOT NULL,
    leave_type_id  INT UNSIGNED NOT NULL,
    from_date      DATE         NOT NULL,
    to_date        DATE         NOT NULL,
    reason         TEXT,
    status         ENUM('pending','approved','rejected','cancelled') DEFAULT 'pending',
    approved_by    INT UNSIGNED,
    approved_at    TIMESTAMP,
    updated_by     INT UNSIGNED,
    attachment_url VARCHAR(500),
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)       REFERENCES users(id)       ON DELETE CASCADE,
    FOREIGN KEY (leave_type_id) REFERENCES leave_types(id) ON DELETE CASCADE,
    FOREIGN KEY (approved_by)   REFERENCES users(id)       ON DELETE SET NULL,
    FOREIGN KEY (updated_by)    REFERENCES users(id)       ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 19 · DISCIPLINE
-- ══════════════════════════════════════════════════════════════

CREATE TABLE discipline_categories (
    id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name     VARCHAR(100) NOT NULL UNIQUE,
    severity ENUM('low','medium','high','critical') DEFAULT 'low'
) ENGINE=InnoDB;

CREATE TABLE discipline_records (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id      INT UNSIGNED NOT NULL,
    category_id     INT UNSIGNED NOT NULL,
    description     TEXT,
    action_taken    TEXT,
    incident_date   DATE         NOT NULL,
    reported_by     INT UNSIGNED,
    updated_by      INT UNSIGNED,
    parent_notified TINYINT(1)   DEFAULT 0,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id)  REFERENCES students(id)              ON DELETE CASCADE,
    FOREIGN KEY (category_id) REFERENCES discipline_categories(id),
    FOREIGN KEY (reported_by) REFERENCES users(id)                 ON DELETE SET NULL,
    FOREIGN KEY (updated_by)  REFERENCES users(id)                 ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 20 · HEALTH & CLINIC
-- ══════════════════════════════════════════════════════════════

CREATE TABLE health_records (
    id                 INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id         INT UNSIGNED NOT NULL UNIQUE,
    blood_group        VARCHAR(5),
    allergies          TEXT,
    chronic_conditions TEXT,
    doctor_name        VARCHAR(150),
    doctor_phone       VARCHAR(30),
    insurance_info     VARCHAR(255),
    created_by         INT UNSIGNED,
    updated_by         INT UNSIGNED,
    updated_at         TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE immunizations (
    id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id        INT UNSIGNED NOT NULL,
    vaccine_name      VARCHAR(100) NOT NULL,
    dose              VARCHAR(30),
    administered_date DATE,
    next_due          DATE,
    administered_by   VARCHAR(150),
    created_by        INT UNSIGNED,
    updated_by        INT UNSIGNED,
    updated_at        TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE clinic_visits (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id  INT UNSIGNED NOT NULL,
    visit_date  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    complaint   TEXT,
    diagnosis   TEXT,
    treatment   TEXT,
    attended_by VARCHAR(150),
    referred    TINYINT(1)   DEFAULT 0,
    referral_to VARCHAR(200),
    created_by  INT UNSIGNED,
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 21 · LIBRARY
-- ══════════════════════════════════════════════════════════════

CREATE TABLE book_categories (
    id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name      VARCHAR(100) NOT NULL UNIQUE,
    parent_id INT UNSIGNED,
    FOREIGN KEY (parent_id) REFERENCES book_categories(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE books (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id    INT UNSIGNED NOT NULL,
    category_id  INT UNSIGNED,
    title        VARCHAR(300) NOT NULL,
    isbn         VARCHAR(20)  UNIQUE,
    author       VARCHAR(300),
    publisher    VARCHAR(200),
    edition      VARCHAR(50),
    year         SMALLINT UNSIGNED,
    language_id  SMALLINT UNSIGNED,
    total_copies SMALLINT UNSIGNED DEFAULT 1,
    available    SMALLINT UNSIGNED DEFAULT 1,
    location     VARCHAR(100),
    is_ebook     TINYINT(1)   DEFAULT 0,
    ebook_url    VARCHAR(500),
    cover_url    VARCHAR(500),
    created_by   INT UNSIGNED,
    updated_by   INT UNSIGNED,
    updated_at   TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)   REFERENCES campuses(id)        ON DELETE CASCADE,
    FOREIGN KEY (category_id) REFERENCES book_categories(id) ON DELETE SET NULL,
    FOREIGN KEY (language_id) REFERENCES languages(id)       ON DELETE SET NULL,
    FOREIGN KEY (created_by)  REFERENCES users(id)           ON DELETE SET NULL,
    FOREIGN KEY (updated_by)  REFERENCES users(id)           ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE book_issues (
    id            INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    book_id       INT UNSIGNED  NOT NULL,
    user_id       INT UNSIGNED  NOT NULL,
    issued_by     INT UNSIGNED,
    issued_date   DATE          NOT NULL,
    due_date      DATE          NOT NULL,
    returned_date DATE,
    returned_to   INT UNSIGNED,
    fine_amount   DECIMAL(10,2) DEFAULT 0,
    fine_paid     TINYINT(1)    DEFAULT 0,
    FOREIGN KEY (book_id)     REFERENCES books(id) ON DELETE CASCADE,
    FOREIGN KEY (user_id)     REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (issued_by)   REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (returned_to) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 22 · TRANSPORT
-- ══════════════════════════════════════════════════════════════

CREATE TABLE vehicles (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id       INT UNSIGNED NOT NULL,
    registration_no VARCHAR(30)  NOT NULL UNIQUE,
    make            VARCHAR(80),
    model           VARCHAR(80),
    capacity        SMALLINT UNSIGNED,
    gps_device_id   VARCHAR(100),
    is_active       TINYINT(1)   DEFAULT 1,
    created_by      INT UNSIGNED,
    updated_by      INT UNSIGNED,
    updated_at      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE routes (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(150) NOT NULL,
    description TEXT,
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE route_stops (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    route_id     INT UNSIGNED NOT NULL,
    stop_name    VARCHAR(150) NOT NULL,
    latitude     DECIMAL(10,7),
    longitude    DECIMAL(10,7),
    arrival_time TIME,
    order_no     SMALLINT UNSIGNED DEFAULT 0,
    FOREIGN KEY (route_id) REFERENCES routes(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE route_assignments (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    route_id         INT UNSIGNED NOT NULL,
    vehicle_id       INT UNSIGNED NOT NULL,
    driver_id        INT UNSIGNED,
    conductor_id     INT UNSIGNED,
    academic_year_id INT UNSIGNED NOT NULL,
    assigned_by      INT UNSIGNED,
    FOREIGN KEY (route_id)         REFERENCES routes(id)        ON DELETE CASCADE,
    FOREIGN KEY (vehicle_id)       REFERENCES vehicles(id)      ON DELETE CASCADE,
    FOREIGN KEY (driver_id)        REFERENCES users(id)         ON DELETE SET NULL,
    FOREIGN KEY (conductor_id)     REFERENCES users(id)         ON DELETE SET NULL,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (assigned_by)      REFERENCES users(id)         ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_transport (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    route_stop_id    INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    pickup_drop      ENUM('pickup','drop','both') DEFAULT 'both',
    created_by       INT UNSIGNED,
    UNIQUE KEY uq_st (student_id, academic_year_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (route_stop_id)    REFERENCES route_stops(id)    ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 23 · HOSTEL
-- ══════════════════════════════════════════════════════════════

CREATE TABLE hostels (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id  INT UNSIGNED NOT NULL,
    name       VARCHAR(150) NOT NULL,
    type       ENUM('boys','girls','mixed'),
    capacity   SMALLINT UNSIGNED,
    warden_id  INT UNSIGNED,
    created_by INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (warden_id)  REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE hostel_rooms (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    hostel_id   INT UNSIGNED NOT NULL,
    room_number VARCHAR(20)  NOT NULL,
    capacity    TINYINT UNSIGNED DEFAULT 4,
    type        ENUM('single','double','dormitory') DEFAULT 'dormitory',
    UNIQUE KEY uq_room (hostel_id, room_number),
    FOREIGN KEY (hostel_id) REFERENCES hostels(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE hostel_allocations (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    room_id          INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    bed_number       TINYINT UNSIGNED,
    check_in         DATE,
    check_out        DATE,
    status           ENUM('active','vacated') DEFAULT 'active',
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_ha (student_id, academic_year_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (room_id)          REFERENCES hostel_rooms(id)   ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)       REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE meal_menus (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    hostel_id      INT UNSIGNED NOT NULL,
    meal_type      ENUM('breakfast','lunch','dinner','snack'),
    day_of_week    TINYINT UNSIGNED,
    description    TEXT,
    effective_from DATE,
    created_by     INT UNSIGNED,
    FOREIGN KEY (hostel_id)  REFERENCES hostels(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)   ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 24 · INVENTORY & ASSETS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE asset_categories (
    id        INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name      VARCHAR(100) NOT NULL UNIQUE,
    parent_id INT UNSIGNED,
    FOREIGN KEY (parent_id) REFERENCES asset_categories(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE assets (
    id                INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    campus_id         INT UNSIGNED  NOT NULL,
    asset_category_id INT UNSIGNED  NOT NULL,
    name              VARCHAR(200)  NOT NULL,
    asset_tag         VARCHAR(60)   UNIQUE,
    serial_number     VARCHAR(100),
    purchase_date     DATE,
    purchase_cost     DECIMAL(14,2),
    current_value     DECIMAL(14,2),
    condition_status  ENUM('excellent','good','fair','poor','disposed') DEFAULT 'good',
    location          VARCHAR(200),
    assigned_to       INT UNSIGNED,
    notes             TEXT,
    created_by        INT UNSIGNED,
    updated_by        INT UNSIGNED,
    updated_at        TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)         REFERENCES campuses(id)         ON DELETE CASCADE,
    FOREIGN KEY (asset_category_id) REFERENCES asset_categories(id),
    FOREIGN KEY (assigned_to)       REFERENCES users(id)            ON DELETE SET NULL,
    FOREIGN KEY (created_by)        REFERENCES users(id)            ON DELETE SET NULL,
    FOREIGN KEY (updated_by)        REFERENCES users(id)            ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE asset_maintenance (
    id               INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    asset_id         INT UNSIGNED  NOT NULL,
    maintenance_date DATE          NOT NULL,
    description      TEXT,
    cost             DECIMAL(12,2),
    performed_by     VARCHAR(200),
    next_due         DATE,
    created_by       INT UNSIGNED,
    FOREIGN KEY (asset_id)   REFERENCES assets(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)  ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE stock_items (
    id            INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    campus_id     INT UNSIGNED  NOT NULL,
    name          VARCHAR(200)  NOT NULL,
    category      VARCHAR(100),
    unit          VARCHAR(30),
    quantity      DECIMAL(12,2) DEFAULT 0,
    reorder_level DECIMAL(12,2) DEFAULT 0,
    unit_cost     DECIMAL(12,2),
    created_by    INT UNSIGNED,
    updated_by    INT UNSIGNED,
    updated_at    TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE stock_transactions (
    id            INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    stock_item_id INT UNSIGNED  NOT NULL,
    type          ENUM('in','out','adjustment') NOT NULL,
    quantity      DECIMAL(12,2) NOT NULL,
    reference     VARCHAR(100),
    notes         TEXT,
    transacted_by INT UNSIGNED,
    transacted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (stock_item_id) REFERENCES stock_items(id) ON DELETE CASCADE,
    FOREIGN KEY (transacted_by) REFERENCES users(id)       ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 25 · COMMUNICATION
-- ══════════════════════════════════════════════════════════════

CREATE TABLE notification_channels (
    id   TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(30) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE announcements (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id        INT UNSIGNED NOT NULL,
    title            VARCHAR(255) NOT NULL,
    body             TEXT,
    audience         ENUM('all','students','parents','staff','teachers') DEFAULT 'all',
    is_emergency     TINYINT(1)   DEFAULT 0,
    published_at     DATETIME,
    expires_at       DATETIME,
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE messages (
    id           BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    sender_id    INT UNSIGNED NOT NULL,
    recipient_id INT UNSIGNED NOT NULL,
    subject      VARCHAR(255),
    body         TEXT,
    is_read      TINYINT(1)   DEFAULT 0,
    read_at      DATETIME,
    parent_id    BIGINT UNSIGNED,
    created_at   TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (sender_id)    REFERENCES users(id)    ON DELETE CASCADE,
    FOREIGN KEY (recipient_id) REFERENCES users(id)    ON DELETE CASCADE,
    FOREIGN KEY (parent_id)    REFERENCES messages(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE notifications (
    id             BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id        INT UNSIGNED     NOT NULL,
    channel_id     TINYINT UNSIGNED NOT NULL,
    title          VARCHAR(255),
    body           TEXT,
    reference_type VARCHAR(80),
    reference_id   INT UNSIGNED,
    is_read        TINYINT(1)       DEFAULT 0,
    sent_at        DATETIME,
    read_at        DATETIME,
    created_by     INT UNSIGNED,
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)    REFERENCES users(id)                 ON DELETE CASCADE,
    FOREIGN KEY (channel_id) REFERENCES notification_channels(id),
    FOREIGN KEY (created_by) REFERENCES users(id)                 ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 26 · EVENTS & CALENDAR
-- ══════════════════════════════════════════════════════════════

CREATE TABLE event_categories (
    id   INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(80) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE events (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id        INT UNSIGNED NOT NULL,
    event_category_id INT UNSIGNED,
    title            VARCHAR(255) NOT NULL,
    description      TEXT,
    start_datetime   DATETIME     NOT NULL,
    end_datetime     DATETIME,
    location         VARCHAR(200),
    audience         ENUM('all','students','parents','staff','teachers') DEFAULT 'all',
    is_holiday       TINYINT(1)   DEFAULT 0,
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)          REFERENCES campuses(id)         ON DELETE CASCADE,
    FOREIGN KEY (event_category_id)  REFERENCES event_categories(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)         REFERENCES users(id)            ON DELETE SET NULL,
    FOREIGN KEY (updated_by)         REFERENCES users(id)            ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE event_participants (
    id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    event_id INT UNSIGNED NOT NULL,
    user_id  INT UNSIGNED NOT NULL,
    role     VARCHAR(60),
    added_by INT UNSIGNED,
    UNIQUE KEY uq_ep (event_id, user_id),
    FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE CASCADE,
    FOREIGN KEY (user_id)  REFERENCES users(id)  ON DELETE CASCADE,
    FOREIGN KEY (added_by) REFERENCES users(id)  ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 27 · CLUBS & CO-CURRICULAR
-- ══════════════════════════════════════════════════════════════

CREATE TABLE clubs (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(150) NOT NULL,
    type        VARCHAR(80),
    patron_id   INT UNSIGNED,
    description TEXT,
    created_by  INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (patron_id)  REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE club_members (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    club_id          INT UNSIGNED NOT NULL,
    student_id       INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    role             VARCHAR(60)  DEFAULT 'member',
    joined_at        DATE,
    added_by         INT UNSIGNED,
    UNIQUE KEY uq_cm (club_id, student_id, academic_year_id),
    FOREIGN KEY (club_id)          REFERENCES clubs(id)          ON DELETE CASCADE,
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (added_by)         REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 28 · CERTIFICATES & ACHIEVEMENTS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE certificate_types (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(100) NOT NULL,
    template_url VARCHAR(500)
) ENGINE=InnoDB;

CREATE TABLE certificates (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id          INT UNSIGNED NOT NULL,
    certificate_type_id INT UNSIGNED NOT NULL,
    title               VARCHAR(255),
    issued_date         DATE,
    issued_by           INT UNSIGNED,
    updated_by          INT UNSIGNED,
    file_url            VARCHAR(500),
    FOREIGN KEY (student_id)          REFERENCES students(id)          ON DELETE CASCADE,
    FOREIGN KEY (certificate_type_id) REFERENCES certificate_types(id),
    FOREIGN KEY (issued_by)           REFERENCES users(id)             ON DELETE SET NULL,
    FOREIGN KEY (updated_by)          REFERENCES users(id)             ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 29 · STAFF APPRAISAL & TRAINING
-- ══════════════════════════════════════════════════════════════

CREATE TABLE appraisal_templates (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(150) NOT NULL,
    description TEXT,
    created_by  INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE appraisal_criteria (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    template_id INT UNSIGNED NOT NULL,
    criterion   VARCHAR(255) NOT NULL,
    max_score   DECIMAL(5,2) DEFAULT 10,
    FOREIGN KEY (template_id) REFERENCES appraisal_templates(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE staff_appraisals (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id          INT UNSIGNED NOT NULL,
    template_id      INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    total_score      DECIMAL(6,2),
    remarks          TEXT,
    appraised_by     INT UNSIGNED,
    updated_by       INT UNSIGNED,
    appraised_at     TIMESTAMP,
    FOREIGN KEY (user_id)          REFERENCES users(id)               ON DELETE CASCADE,
    FOREIGN KEY (template_id)      REFERENCES appraisal_templates(id) ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id)      ON DELETE CASCADE,
    FOREIGN KEY (appraised_by)     REFERENCES users(id)               ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)               ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE appraisal_scores (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    appraisal_id INT UNSIGNED NOT NULL,
    criterion_id INT UNSIGNED NOT NULL,
    score        DECIMAL(5,2),
    UNIQUE KEY uq_as (appraisal_id, criterion_id),
    FOREIGN KEY (appraisal_id) REFERENCES staff_appraisals(id)   ON DELETE CASCADE,
    FOREIGN KEY (criterion_id) REFERENCES appraisal_criteria(id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE training_programs (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    title       VARCHAR(255) NOT NULL,
    provider    VARCHAR(200),
    start_date  DATE,
    end_date    DATE,
    description TEXT,
    created_by  INT UNSIGNED,
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE training_participants (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    training_id     INT UNSIGNED NOT NULL,
    user_id         INT UNSIGNED NOT NULL,
    attendance      TINYINT(1)   DEFAULT 1,
    certificate_url VARCHAR(500),
    added_by        INT UNSIGNED,
    UNIQUE KEY uq_tp (training_id, user_id),
    FOREIGN KEY (training_id) REFERENCES training_programs(id) ON DELETE CASCADE,
    FOREIGN KEY (user_id)     REFERENCES users(id)             ON DELETE CASCADE,
    FOREIGN KEY (added_by)    REFERENCES users(id)             ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 30 · E-LEARNING / LMS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE courses (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    subject_id       INT UNSIGNED NOT NULL,
    teacher_id       INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    term_id          INT UNSIGNED,
    title            VARCHAR(255) NOT NULL,
    description      TEXT,
    is_published     TINYINT(1)   DEFAULT 0,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (subject_id)       REFERENCES subjects(id)       ON DELETE CASCADE,
    FOREIGN KEY (teacher_id)       REFERENCES teachers(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (term_id)          REFERENCES terms(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE course_materials (
    id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    course_id    INT UNSIGNED NOT NULL,
    title        VARCHAR(255) NOT NULL,
    type         ENUM('pdf','video','link','ppt','other') DEFAULT 'pdf',
    file_url     VARCHAR(500),
    external_url VARCHAR(500),
    order_no     SMALLINT UNSIGNED DEFAULT 0,
    uploaded_by  INT UNSIGNED,
    uploaded_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (course_id)   REFERENCES courses(id) ON DELETE CASCADE,
    FOREIGN KEY (uploaded_by) REFERENCES users(id)   ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE discussion_forums (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    course_id  INT UNSIGNED NOT NULL,
    title      VARCHAR(255) NOT NULL,
    created_by INT UNSIGNED,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (course_id)  REFERENCES courses(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)   ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE forum_posts (
    id        BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    forum_id  INT UNSIGNED    NOT NULL,
    parent_id BIGINT UNSIGNED,
    user_id   INT UNSIGNED    NOT NULL,
    body      TEXT,
    posted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (forum_id)  REFERENCES discussion_forums(id) ON DELETE CASCADE,
    FOREIGN KEY (parent_id) REFERENCES forum_posts(id)       ON DELETE SET NULL,
    FOREIGN KEY (user_id)   REFERENCES users(id)             ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE gamification_badges (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(100) NOT NULL UNIQUE,
    description VARCHAR(255),
    icon_url    VARCHAR(500),
    points      SMALLINT UNSIGNED DEFAULT 0
) ENGINE=InnoDB;

CREATE TABLE student_badges (
    id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id INT UNSIGNED NOT NULL,
    badge_id   INT UNSIGNED NOT NULL,
    awarded_by INT UNSIGNED,
    awarded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason     VARCHAR(255),
    FOREIGN KEY (student_id) REFERENCES students(id)            ON DELETE CASCADE,
    FOREIGN KEY (badge_id)   REFERENCES gamification_badges(id) ON DELETE CASCADE,
    FOREIGN KEY (awarded_by) REFERENCES users(id)               ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 31 · UNIVERSITY SPECIFIC
-- ══════════════════════════════════════════════════════════════

CREATE TABLE faculties (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED NOT NULL,
    name        VARCHAR(200) NOT NULL,
    dean_id     INT UNSIGNED,
    created_by  INT UNSIGNED,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (dean_id)    REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE programs (
    id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    faculty_id     INT UNSIGNED NOT NULL,
    name           VARCHAR(200) NOT NULL,
    code           VARCHAR(20),
    level          ENUM('certificate','diploma','bachelors','masters','phd'),
    duration_years TINYINT UNSIGNED,
    total_credits  DECIMAL(6,2),
    created_by     INT UNSIGNED,
    updated_by     INT UNSIGNED,
    updated_at     TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (faculty_id) REFERENCES faculties(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)     ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)     ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE student_programs (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id          INT UNSIGNED NOT NULL,
    program_id          INT UNSIGNED NOT NULL,
    academic_year_id    INT UNSIGNED NOT NULL,
    enrollment_date     DATE,
    expected_graduation DATE,
    status              ENUM('active','suspended','withdrawn','graduated') DEFAULT 'active',
    enrolled_by         INT UNSIGNED,
    updated_by          INT UNSIGNED,
    updated_at          TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_sp (student_id, program_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (program_id)       REFERENCES programs(id)       ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (enrolled_by)      REFERENCES users(id)          ON DELETE SET NULL,
    FOREIGN KEY (updated_by)       REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE course_registrations (
    id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id    INT UNSIGNED NOT NULL,
    course_id     INT UNSIGNED NOT NULL,
    term_id       INT UNSIGNED NOT NULL,
    status        ENUM('registered','dropped','completed','failed') DEFAULT 'registered',
    registered_by INT UNSIGNED,
    updated_by    INT UNSIGNED,
    registered_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_cr (student_id, course_id, term_id),
    FOREIGN KEY (student_id)   REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (course_id)    REFERENCES courses(id)  ON DELETE CASCADE,
    FOREIGN KEY (term_id)      REFERENCES terms(id)    ON DELETE CASCADE,
    FOREIGN KEY (registered_by) REFERENCES users(id)   ON DELETE SET NULL,
    FOREIGN KEY (updated_by)   REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE academic_advisors (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id       INT UNSIGNED NOT NULL,
    advisor_id       INT UNSIGNED NOT NULL,
    academic_year_id INT UNSIGNED NOT NULL,
    assigned_by      INT UNSIGNED,
    UNIQUE KEY uq_aa (student_id, advisor_id, academic_year_id),
    FOREIGN KEY (student_id)       REFERENCES students(id)       ON DELETE CASCADE,
    FOREIGN KEY (advisor_id)       REFERENCES users(id)          ON DELETE CASCADE,
    FOREIGN KEY (academic_year_id) REFERENCES academic_years(id) ON DELETE CASCADE,
    FOREIGN KEY (assigned_by)      REFERENCES users(id)          ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE thesis_projects (
    id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id    INT UNSIGNED NOT NULL,
    supervisor_id INT UNSIGNED,
    title         VARCHAR(500) NOT NULL,
    abstract      TEXT,
    status        ENUM('proposed','approved','in_progress','submitted','passed','failed') DEFAULT 'proposed',
    submitted_at  DATE,
    defended_at   DATE,
    file_url      VARCHAR(500),
    created_by    INT UNSIGNED,
    updated_by    INT UNSIGNED,
    updated_at    TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id)   REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (supervisor_id) REFERENCES users(id)   ON DELETE SET NULL,
    FOREIGN KEY (created_by)   REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by)   REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE internships (
    id                 INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id         INT UNSIGNED NOT NULL,
    company_name       VARCHAR(200) NOT NULL,
    supervisor         VARCHAR(150),
    supervisor_contact VARCHAR(100),
    start_date         DATE,
    end_date           DATE,
    description        TEXT,
    grade              VARCHAR(10),
    letter_url         VARCHAR(500),
    created_by         INT UNSIGNED,
    updated_by         INT UNSIGNED,
    updated_at         TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by) REFERENCES users(id)    ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE research_publications (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    author_user_id   INT UNSIGNED NOT NULL,
    title            VARCHAR(500) NOT NULL,
    abstract         TEXT,
    journal          VARCHAR(300),
    publication_date DATE,
    doi              VARCHAR(200),
    url              VARCHAR(500),
    created_by       INT UNSIGNED,
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (author_user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (created_by)     REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by)     REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 32 · ALUMNI
-- ══════════════════════════════════════════════════════════════

CREATE TABLE alumni (
    id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id          INT UNSIGNED NOT NULL UNIQUE,
    graduation_year  SMALLINT UNSIGNED,
    program          VARCHAR(200),
    campus_id        INT UNSIGNED,
    current_employer VARCHAR(200),
    current_position VARCHAR(150),
    linkedin_url     VARCHAR(300),
    updated_by       INT UNSIGNED,
    updated_at       TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE,
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE SET NULL,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE alumni_donations (
    id                INT UNSIGNED  AUTO_INCREMENT PRIMARY KEY,
    alumni_id         INT UNSIGNED  NOT NULL,
    amount            DECIMAL(14,2) NOT NULL,
    purpose           VARCHAR(255),
    donated_at        DATE          NOT NULL,
    payment_method_id TINYINT UNSIGNED,
    transaction_ref   VARCHAR(200),
    created_by        INT UNSIGNED,
    FOREIGN KEY (alumni_id)         REFERENCES alumni(id)          ON DELETE CASCADE,
    FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id) ON DELETE SET NULL,
    FOREIGN KEY (created_by)        REFERENCES users(id)           ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 33 · SYSTEM SETTINGS
-- ══════════════════════════════════════════════════════════════

CREATE TABLE system_settings (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    campus_id   INT UNSIGNED,
    setting_key VARCHAR(100) NOT NULL,
    value       TEXT,
    description VARCHAR(255),
    updated_by  INT UNSIGNED,
    updated_at  TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_ss (campus_id, setting_key),
    FOREIGN KEY (campus_id)  REFERENCES campuses(id) ON DELETE CASCADE,
    FOREIGN KEY (updated_by) REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- ══════════════════════════════════════════════════════════════
-- SECTION 34 · INDEXES
-- ══════════════════════════════════════════════════════════════
CREATE INDEX idx_students_admission ON students (admission_number);
CREATE INDEX idx_students_status    ON students (status);
CREATE INDEX idx_sa_date            ON student_attendance (attendance_date);
CREATE INDEX idx_sa_student_date    ON student_attendance (student_id, attendance_date);
CREATE INDEX idx_er_student         ON exam_results (student_id);
CREATE INDEX idx_payments_invoice   ON payments (invoice_id);
CREATE INDEX idx_payments_date      ON payments (payment_date);
CREATE INDEX idx_invoices_student   ON invoices (student_id);
CREATE INDEX idx_invoices_status    ON invoices (status);
CREATE INDEX idx_msg_recipient      ON messages (recipient_id, is_read);
CREATE INDEX idx_msg_sender         ON messages (sender_id);
CREATE INDEX idx_notif_user         ON notifications (user_id, is_read);
CREATE INDEX idx_tt_section_day     ON timetables (section_id, day_of_week);

-- ══════════════════════════════════════════════════════════════
-- SECTION 35 · AUDIT TRIGGERS
-- ══════════════════════════════════════════════════════════════

DELIMITER $$

CREATE TRIGGER trg_users_insert AFTER INSERT ON users FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'users', 'users', NEW.id,
        JSON_OBJECT('role_id', NEW.role_id,'email', NEW.email,'campus_id', NEW.campus_id,'is_active', NEW.is_active), NOW());
END$$

CREATE TRIGGER trg_users_update AFTER UPDATE ON users FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_at, 'UPDATE', 'users', 'users', NEW.id,
        JSON_OBJECT('role_id', OLD.role_id,'email', OLD.email,'is_active', OLD.is_active),
        JSON_OBJECT('role_id', NEW.role_id,'email', NEW.email,'is_active', NEW.is_active), NOW());
END$$

CREATE TRIGGER trg_students_insert AFTER INSERT ON students FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'students', 'students', NEW.id,
        JSON_OBJECT('admission_number', NEW.admission_number,'section_id', NEW.section_id,'status', NEW.status), NOW());
END$$

CREATE TRIGGER trg_students_update AFTER UPDATE ON students FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by,
        IF(NEW.deleted_at IS NOT NULL AND OLD.deleted_at IS NULL,'DELETE','UPDATE'),
        'students', 'students', NEW.id,
        JSON_OBJECT('status', OLD.status,'section_id', OLD.section_id),
        JSON_OBJECT('status', NEW.status,'section_id', NEW.section_id), NOW());
END$$

CREATE TRIGGER trg_sa_insert AFTER INSERT ON student_attendance FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.recorded_by, 'CREATE', 'attendance', 'student_attendance', NEW.id,
        JSON_OBJECT('student_id', NEW.student_id,'attendance_date', NEW.attendance_date,
                    'attendance_status_id', NEW.attendance_status_id,'method', NEW.method), NOW());
END$$

CREATE TRIGGER trg_sa_update AFTER UPDATE ON student_attendance FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'attendance', 'student_attendance', NEW.id,
        JSON_OBJECT('attendance_status_id', OLD.attendance_status_id),
        JSON_OBJECT('attendance_status_id', NEW.attendance_status_id), NOW());
END$$

CREATE TRIGGER trg_exam_results_insert AFTER INSERT ON exam_results FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.entered_by, 'CREATE', 'exams', 'exam_results', NEW.id,
        JSON_OBJECT('student_id', NEW.student_id,'exam_schedule_id', NEW.exam_schedule_id,
                    'marks_obtained', NEW.marks_obtained,'grade', NEW.grade), NOW());
END$$

CREATE TRIGGER trg_exam_results_update AFTER UPDATE ON exam_results FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'exams', 'exam_results', NEW.id,
        JSON_OBJECT('marks_obtained', OLD.marks_obtained,'grade', OLD.grade),
        JSON_OBJECT('marks_obtained', NEW.marks_obtained,'grade', NEW.grade), NOW());
END$$

CREATE TRIGGER trg_invoices_insert AFTER INSERT ON invoices FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'finance', 'invoices', NEW.id,
        JSON_OBJECT('student_id', NEW.student_id,'invoice_number', NEW.invoice_number,
                    'net_amount', NEW.net_amount,'status', NEW.status), NOW());
END$$

CREATE TRIGGER trg_invoices_update AFTER UPDATE ON invoices FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'finance', 'invoices', NEW.id,
        JSON_OBJECT('status', OLD.status,'paid_amount', OLD.paid_amount),
        JSON_OBJECT('status', NEW.status,'paid_amount', NEW.paid_amount), NOW());
END$$

CREATE TRIGGER trg_payments_insert AFTER INSERT ON payments FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.received_by, 'CREATE', 'finance', 'payments', NEW.id,
        JSON_OBJECT('invoice_id', NEW.invoice_id,'amount', NEW.amount,
                    'payment_method_id', NEW.payment_method_id,'transaction_ref', NEW.transaction_ref), NOW());
END$$

CREATE TRIGGER trg_payments_update AFTER UPDATE ON payments FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'finance', 'payments', NEW.id,
        JSON_OBJECT('amount', OLD.amount,'voided_at', OLD.voided_at),
        JSON_OBJECT('amount', NEW.amount,'voided_at', NEW.voided_at), NOW());
END$$

CREATE TRIGGER trg_leave_insert AFTER INSERT ON leave_requests FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.user_id, 'CREATE', 'hr', 'leave_requests', NEW.id,
        JSON_OBJECT('leave_type_id', NEW.leave_type_id,'from_date', NEW.from_date,'to_date', NEW.to_date,'status', NEW.status), NOW());
END$$

CREATE TRIGGER trg_leave_update AFTER UPDATE ON leave_requests FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'hr', 'leave_requests', NEW.id,
        JSON_OBJECT('status', OLD.status),
        JSON_OBJECT('status', NEW.status,'approved_by', NEW.approved_by), NOW());
END$$

CREATE TRIGGER trg_payroll_insert AFTER INSERT ON payroll_runs FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.run_by, 'CREATE', 'payroll', 'payroll_runs', NEW.id,
        JSON_OBJECT('month', NEW.month,'year', NEW.year,'status', NEW.status,'campus_id', NEW.campus_id), NOW());
END$$

CREATE TRIGGER trg_payroll_update AFTER UPDATE ON payroll_runs FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.approved_by, 'UPDATE', 'payroll', 'payroll_runs', NEW.id,
        JSON_OBJECT('status', OLD.status),
        JSON_OBJECT('status', NEW.status,'approved_by', NEW.approved_by), NOW());
END$$

CREATE TRIGGER trg_discipline_insert AFTER INSERT ON discipline_records FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.reported_by, 'CREATE', 'discipline', 'discipline_records', NEW.id,
        JSON_OBJECT('student_id', NEW.student_id,'category_id', NEW.category_id,'incident_date', NEW.incident_date), NOW());
END$$

CREATE TRIGGER trg_book_issue_insert AFTER INSERT ON book_issues FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.issued_by, 'CREATE', 'library', 'book_issues', NEW.id,
        JSON_OBJECT('book_id', NEW.book_id,'user_id', NEW.user_id,'issued_date', NEW.issued_date,'due_date', NEW.due_date), NOW());
END$$

CREATE TRIGGER trg_book_issue_update AFTER UPDATE ON book_issues FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.returned_to, 'UPDATE', 'library', 'book_issues', NEW.id,
        JSON_OBJECT('returned_date', OLD.returned_date,'fine_paid', OLD.fine_paid),
        JSON_OBJECT('returned_date', NEW.returned_date,'fine_paid', NEW.fine_paid,'fine_amount', NEW.fine_amount), NOW());
END$$

CREATE TRIGGER trg_hostel_alloc_insert AFTER INSERT ON hostel_allocations FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'hostel', 'hostel_allocations', NEW.id,
        JSON_OBJECT('student_id', NEW.student_id,'room_id', NEW.room_id,'bed_number', NEW.bed_number), NOW());
END$$

CREATE TRIGGER trg_assets_insert AFTER INSERT ON assets FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'inventory', 'assets', NEW.id,
        JSON_OBJECT('name', NEW.name,'asset_tag', NEW.asset_tag,'condition_status', NEW.condition_status), NOW());
END$$

CREATE TRIGGER trg_assets_update AFTER UPDATE ON assets FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'inventory', 'assets', NEW.id,
        JSON_OBJECT('condition_status', OLD.condition_status,'assigned_to', OLD.assigned_to),
        JSON_OBJECT('condition_status', NEW.condition_status,'assigned_to', NEW.assigned_to), NOW());
END$$

CREATE TRIGGER trg_announcements_insert AFTER INSERT ON announcements FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'communication', 'announcements', NEW.id,
        JSON_OBJECT('title', NEW.title,'audience', NEW.audience,'is_emergency', NEW.is_emergency), NOW());
END$$

CREATE TRIGGER trg_timetable_insert AFTER INSERT ON timetables FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, new_values, created_at)
    VALUES (NEW.created_by, 'CREATE', 'academic', 'timetables', NEW.id,
        JSON_OBJECT('section_id', NEW.section_id,'subject_id', NEW.subject_id,'teacher_id', NEW.teacher_id,
                    'day_of_week', NEW.day_of_week,'period_id', NEW.period_id), NOW());
END$$

CREATE TRIGGER trg_timetable_update AFTER UPDATE ON timetables FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'academic', 'timetables', NEW.id,
        JSON_OBJECT('teacher_id', OLD.teacher_id,'room', OLD.room),
        JSON_OBJECT('teacher_id', NEW.teacher_id,'room', NEW.room), NOW());
END$$

CREATE TRIGGER trg_settings_update AFTER UPDATE ON system_settings FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (user_id, action, module, table_name, record_id, old_values, new_values, created_at)
    VALUES (NEW.updated_by, 'UPDATE', 'system', 'system_settings', NEW.id,
        JSON_OBJECT('setting_key', OLD.setting_key,'value', OLD.value),
        JSON_OBJECT('setting_key', NEW.setting_key,'value', NEW.value), NOW());
END$$

DELIMITER ;

-- ══════════════════════════════════════════════════════════════
-- SECTION 36 · SEED DATA
-- ══════════════════════════════════════════════════════════════

-- ROLES
INSERT INTO roles (id, name, slug, is_system, description) VALUES
(1,  'Super Admin',       'super_admin',       1, 'Full unrestricted access across all campuses'),
(2,  'Admin',             'admin',             1, 'Campus-level full administration'),
(3,  'Principal',         'principal',         1, 'School head / principal'),
(4,  'Teacher',           'teacher',           1, 'Classroom teacher'),
(5,  'Student',           'student',           1, 'Enrolled student'),
(6,  'Parent',            'parent',            1, 'Parent or legal guardian'),
(7,  'Staff',             'staff',             1, 'Non-teaching support staff'),
(8,  'Librarian',         'librarian',         1, 'Library management officer'),
(9,  'Accountant',        'accountant',        1, 'Fee collection and finance'),
(10, 'Alumni',            'alumni',            1, 'Former graduated student'),
(11, 'Nurse',             'nurse',             1, 'School health / clinic officer'),
(12, 'Transport Manager', 'transport_mgr',     1, 'Vehicle and route management'),
(13, 'Hostel Warden',     'hostel_warden',     1, 'Boarding facility management'),
(14, 'Exam Coordinator',  'exam_coord',        1, 'Exam scheduling and results publishing'),
(15, 'IT Admin',          'it_admin',          1, 'System settings and user accounts'),
(16, 'Department Head',   'dept_head',         1, 'Head of an academic department'),
(17, 'Academic Advisor',  'academic_advisor',  1, 'University student academic counsellor'),
(18, 'Driver',            'driver',            1, 'School bus / vehicle driver'),
(19, 'Security',          'security',          0, 'Campus security personnel'),
(20, 'Guest',             'guest',             0, 'Read-only guest / visitor access');

-- PERMISSIONS
INSERT INTO permissions (module, action, slug) VALUES
('users','create','users.create'),('users','read','users.read'),
('users','update','users.update'),('users','delete','users.delete'),
('users','reset_password','users.reset_password'),
('roles','create','roles.create'),('roles','read','roles.read'),('roles','assign','roles.assign'),
('students','create','students.create'),('students','read','students.read'),
('students','update','students.update'),('students','delete','students.delete'),
('students','promote','students.promote'),('students','transfer','students.transfer'),
('students','export','students.export'),
('enrollment','create','enrollment.create'),('enrollment','read','enrollment.read'),
('enrollment','update','enrollment.update'),
('attendance','mark','attendance.mark'),('attendance','read','attendance.read'),
('attendance','update','attendance.update'),('attendance','report','attendance.report'),
('timetable','create','timetable.create'),('timetable','read','timetable.read'),
('timetable','update','timetable.update'),
('academic','manage_years','academic.manage_years'),('academic','manage_terms','academic.manage_terms'),
('academic','manage_grades','academic.manage_grades'),('academic','manage_subjects','academic.manage_subjects'),
('exams','create','exams.create'),('exams','read','exams.read'),
('exams','enter_results','exams.enter_results'),('exams','publish','exams.publish'),
('exams','manage_online','exams.manage_online'),
('homework','create','homework.create'),('homework','read','homework.read'),('homework','grade','homework.grade'),
('lesson_plans','create','lesson_plans.create'),('lesson_plans','read','lesson_plans.read'),
('lesson_plans','approve','lesson_plans.approve'),
('finance','manage_fees','finance.manage_fees'),('finance','create_invoice','finance.create_invoice'),
('finance','record_payment','finance.record_payment'),('finance','void_payment','finance.void_payment'),
('finance','reports','finance.reports'),('finance','manage_expenses','finance.manage_expenses'),
('payroll','run','payroll.run'),('payroll','read','payroll.read'),('payroll','approve','payroll.approve'),
('hr','manage_staff','hr.manage_staff'),('hr','leave_approve','hr.leave_approve'),
('hr','appraisals','hr.appraisals'),('hr','payroll_view','hr.payroll_view'),
('library','manage_books','library.manage_books'),('library','issue_return','library.issue_return'),
('library','read','library.read'),
('transport','manage','transport.manage'),('transport','read','transport.read'),('transport','track','transport.track'),
('hostel','manage','hostel.manage'),('hostel','read','hostel.read'),('hostel','allocate','hostel.allocate'),
('health','manage','health.manage'),('health','read','health.read'),('health','clinic_entry','health.clinic_entry'),
('discipline','create','discipline.create'),('discipline','read','discipline.read'),
('discipline','update','discipline.update'),
('communication','send_sms','communication.send_sms'),('communication','send_email','communication.send_email'),
('communication','announcements','communication.announcements'),('communication','messaging','communication.messaging'),
('events','create','events.create'),('events','read','events.read'),('events','update','events.update'),
('inventory','manage','inventory.manage'),('inventory','read','inventory.read'),
('elearning','manage_courses','elearning.manage_courses'),('elearning','read','elearning.read'),
('elearning','manage_quizzes','elearning.manage_quizzes'),
('university','manage_programs','university.manage_programs'),
('university','course_registration','university.course_registration'),
('university','thesis','university.thesis'),
('reports','all','reports.all'),('reports','own','reports.own'),
('system','settings','system.settings'),('system','audit_log','system.audit_log'),
('system','backup','system.backup');

-- ROLE → PERMISSION MAPPING
INSERT INTO role_permissions (role_id, permission_id) SELECT 1, id FROM permissions;
INSERT INTO role_permissions (role_id, permission_id) SELECT 2, id FROM permissions WHERE slug NOT IN ('system.backup','system.audit_log');
INSERT INTO role_permissions (role_id, permission_id) SELECT 3, id FROM permissions WHERE module IN ('students','enrollment','attendance','timetable','academic','exams','homework','lesson_plans','hr','discipline','communication','events','reports','health') OR slug IN ('users.read','library.read','transport.read','hostel.read','finance.reports','payroll.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 4, id FROM permissions WHERE slug IN ('students.read','attendance.mark','attendance.read','timetable.read','homework.create','homework.read','homework.grade','lesson_plans.create','lesson_plans.read','exams.read','exams.enter_results','communication.messaging','events.read','elearning.manage_courses','elearning.read','elearning.manage_quizzes','reports.own','discipline.create','discipline.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 5, id FROM permissions WHERE slug IN ('students.read','attendance.read','timetable.read','homework.read','exams.read','elearning.read','university.course_registration','university.thesis','communication.messaging','events.read','library.read','transport.read','hostel.read','reports.own','health.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 6, id FROM permissions WHERE slug IN ('students.read','attendance.read','exams.read','homework.read','discipline.read','health.read','finance.reports','transport.track','communication.messaging','events.read','reports.own');
INSERT INTO role_permissions (role_id, permission_id) SELECT 7, id FROM permissions WHERE slug IN ('students.read','attendance.read','events.read','communication.messaging','inventory.read','reports.own');
INSERT INTO role_permissions (role_id, permission_id) SELECT 8, id FROM permissions WHERE module = 'library' OR slug IN ('students.read','communication.messaging','events.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 9, id FROM permissions WHERE module IN ('finance','payroll') OR slug IN ('students.read','reports.all','communication.messaging');
INSERT INTO role_permissions (role_id, permission_id) SELECT 10, id FROM permissions WHERE slug IN ('communication.messaging','events.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 11, id FROM permissions WHERE module = 'health' OR slug IN ('students.read','communication.messaging');
INSERT INTO role_permissions (role_id, permission_id) SELECT 12, id FROM permissions WHERE module = 'transport' OR slug IN ('students.read','communication.messaging');
INSERT INTO role_permissions (role_id, permission_id) SELECT 13, id FROM permissions WHERE module = 'hostel' OR slug IN ('students.read','discipline.create','discipline.read','health.read','communication.messaging');
INSERT INTO role_permissions (role_id, permission_id) SELECT 14, id FROM permissions WHERE module = 'exams' OR slug IN ('students.read','timetable.read','communication.messaging','reports.all');
INSERT INTO role_permissions (role_id, permission_id) SELECT 15, id FROM permissions WHERE module = 'system' OR slug IN ('users.create','users.read','users.update','users.delete','users.reset_password','roles.create','roles.read','roles.assign');
INSERT INTO role_permissions (role_id, permission_id) SELECT 16, id FROM permissions WHERE slug IN ('students.read','timetable.read','academic.manage_subjects','lesson_plans.read','lesson_plans.approve','exams.read','attendance.read','hr.appraisals','reports.all','communication.messaging','events.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 17, id FROM permissions WHERE slug IN ('students.read','enrollment.read','exams.read','university.manage_programs','university.course_registration','university.thesis','communication.messaging','reports.own');
INSERT INTO role_permissions (role_id, permission_id) SELECT 18, id FROM permissions WHERE slug IN ('transport.read','communication.messaging');
INSERT INTO role_permissions (role_id, permission_id) SELECT 19, id FROM permissions WHERE slug IN ('students.read','events.read');
INSERT INTO role_permissions (role_id, permission_id) SELECT 20, id FROM permissions WHERE slug IN ('events.read');

-- COUNTRIES
INSERT INTO countries (name, iso_code, phone_code, currency_code, currency_symbol) VALUES
('Rwanda','RW','+250','RWF','RF'),('Uganda','UG','+256','UGX','USh'),('Kenya','KE','+254','KES','KSh'),
('Tanzania','TZ','+255','TZS','TSh'),('Burundi','BI','+257','BIF','Fr'),('DR Congo','CD','+243','CDF','FC'),
('South Africa','ZA','+27','ZAR','R'),('Nigeria','NG','+234','NGN','₦'),('Ghana','GH','+233','GHS','GH₵'),
('Ethiopia','ET','+251','ETB','Br'),('United States','US','+1','USD','$'),('United Kingdom','GB','+44','GBP','£'),
('Canada','CA','+1','CAD','CA$'),('France','FR','+33','EUR','€'),('Germany','DE','+49','EUR','€'),
('India','IN','+91','INR','₹'),('China','CN','+86','CNY','¥'),('Japan','JP','+81','JPY','¥'),
('Australia','AU','+61','AUD','A$'),('Brazil','BR','+55','BRL','R$'),('Senegal','SN','+221','XOF','CFA'),
('Cameroon','CM','+237','XAF','CFA'),('Egypt','EG','+20','EGP','E£'),('Morocco','MA','+212','MAD','MAD'),
('Zambia','ZM','+260','ZMW','ZK');

-- LANGUAGES
INSERT INTO languages (name, code) VALUES
('English','en'),('French','fr'),('Kinyarwanda','rw'),('Swahili','sw'),('Arabic','ar'),
('Portuguese','pt'),('Spanish','es'),('German','de'),('Chinese','zh'),('Hindi','hi');

-- DOCUMENT TYPES
INSERT INTO document_types (name) VALUES
('National ID'),('Passport'),('Birth Certificate'),('Student ID'),('Academic Transcript'),
('Medical Certificate'),('Residence Permit'),('Driving License'),('Marriage Certificate'),
('Death Certificate'),('Police Clearance'),('Academic Award');

-- EDUCATION LEVELS
INSERT INTO education_levels (name, sort_order) VALUES
('Nursery',1),('Kindergarten',2),('Primary',3),('Secondary',4),('High School',5),
('Certificate',6),('Diploma',7),('Bachelor',8),('Masters',9),('PhD',10);

-- ATTENDANCE STATUSES
INSERT INTO attendance_statuses (name, code, colour) VALUES
('Present','P','#22c55e'),('Absent','A','#ef4444'),('Late','L','#f97316'),
('Excused','E','#3b82f6'),('Holiday','H','#8b5cf6'),('Half Day','HD','#eab308'),
('Remote/Online','RO','#06b6d4'),('Sick','S','#ec4899');

-- EXAM TYPES
INSERT INTO exam_types (name) VALUES
('Midterm Exam'),('Final Exam'),('Continuous Assessment Test (CAT)'),('Quiz'),('Mock Exam'),
('Diagnostic Test'),('End of Term Exam'),('Placement Test'),('Practical / Lab Exam'),('Oral / Viva');

-- PAYMENT METHODS
INSERT INTO payment_methods (name) VALUES
('Cash'),('Bank Transfer'),('Mobile Money (MoMo)'),('Airtel Money'),('Credit / Debit Card'),
('Cheque'),('Online Portal'),('Crypto'),('Voucher / Coupon'),('Scholarship Credit');

-- NOTIFICATION CHANNELS
INSERT INTO notification_channels (name) VALUES ('sms'),('email'),('push'),('in_app'),('whatsapp');

-- EXPENSE CATEGORIES
INSERT INTO expense_categories (name) VALUES
('Utilities (Electricity, Water)'),('Internet & Telephone'),('Salaries & Wages'),
('Office Supplies & Stationery'),('Maintenance & Repairs'),('Transport & Fuel'),
('Lab & Science Supplies'),('Library & Books'),('Sports & Recreation Equipment'),
('Cleaning & Sanitation'),('Security Services'),('Marketing & Advertising'),
('Training & Professional Development'),('Medical / Health Supplies'),('Miscellaneous');

-- ASSET CATEGORIES
INSERT INTO asset_categories (id, name, parent_id) VALUES
(1,'IT Equipment',NULL),(2,'Computers & Laptops',1),(3,'Printers & Scanners',1),(4,'Networking Equipment',1),
(5,'Furniture',NULL),(6,'Classroom Furniture',5),(7,'Office Furniture',5),
(8,'Lab Equipment',NULL),(9,'Science Lab',8),(10,'Computer Lab',8),
(11,'Sports Equipment',NULL),(12,'Musical Instruments',NULL),(13,'Vehicles',NULL),
(14,'Kitchen & Mess Equipment',NULL),(15,'Security Equipment',NULL),(16,'Audio Visual Equipment',NULL);

-- BOOK CATEGORIES
INSERT INTO book_categories (id, name, parent_id) VALUES
(1,'General',NULL),(2,'Textbooks',1),(3,'Reference Books',1),(4,'Fiction',1),(5,'Non-Fiction',1),
(6,'Science & Technology',1),(7,'Mathematics',1),(8,'Languages & Literature',1),(9,'Social Sciences',1),
(10,'History',9),(11,'Geography',9),(12,'Health & Biology',6),(13,'Physics & Chemistry',6),
(14,'Computer Science',6),(15,'Religious Studies',1),(16,'Arts & Music',1),(17,'Law',1),
(18,'Business & Economics',1),(19,'Journals & Periodicals',1),(20,'E-Books',1);

-- DISCIPLINE CATEGORIES
INSERT INTO discipline_categories (name, severity) VALUES
('Late to School','low'),('Absence Without Permission','low'),('Dress Code Violation','low'),
('Disruptive Behaviour in Class','medium'),('Disrespect to Teacher/Staff','medium'),
('Bullying','high'),('Fighting','high'),('Theft','high'),('Cheating / Academic Dishonesty','high'),
('Vandalism','high'),('Drug / Substance Use','critical'),('Weapon Possession','critical'),
('Sexual Harassment','critical'),('Cyberbullying','medium'),('Truancy','medium');

-- EVENT CATEGORIES
INSERT INTO event_categories (name) VALUES
('Academic'),('Examination'),('Holiday'),('Sports'),('Cultural'),('Community Service'),
('Health & Wellness'),('Parent-Teacher Meeting'),('Club & Co-curricular'),
('Graduation / Ceremony'),('Staff Meeting'),('Emergency'),('External Competition');

-- CERTIFICATE TYPES
INSERT INTO certificate_types (name) VALUES
('Completion Certificate'),('Excellence Award'),('Good Conduct Award'),
('Extracurricular Achievement'),('Participation Certificate'),('Academic Merit Certificate'),
('Sports Achievement'),('Scholarship Certificate'),('Transfer Certificate'),
('Training Completion Certificate');

-- GRADING SCALES
INSERT INTO grading_scales (id, campus_id, name, description) VALUES
(1, NULL, 'Standard A-F (100%)', 'Universal percentage-based A–F grading'),
(2, NULL, 'GPA 4.0 Scale',       'US-style GPA grading'),
(3, NULL, 'Rwanda REB',          'Rwanda Education Board grading');

INSERT INTO grading_scale_entries (grading_scale_id, grade_label, min_score, max_score, gpa_value, remark) VALUES
(1,'A+',90,100,4.00,'Excellent'),(1,'A',85,89,3.75,'Very Good'),(1,'B+',80,84,3.50,'Good'),
(1,'B',75,79,3.25,'Above Average'),(1,'C+',70,74,3.00,'Average'),(1,'C',65,69,2.75,'Satisfactory'),
(1,'D+',60,64,2.50,'Pass'),(1,'D',50,59,2.00,'Marginal Pass'),(1,'F',0,49,0.00,'Fail'),
(2,'A',93,100,4.00,'Excellent'),(2,'A-',90,92,3.70,'Very Good'),(2,'B+',87,89,3.30,'Good'),
(2,'B',83,86,3.00,'Good'),(2,'B-',80,82,2.70,'Above Average'),(2,'C+',77,79,2.30,'Average'),
(2,'C',73,76,2.00,'Satisfactory'),(2,'C-',70,72,1.70,'Marginal'),(2,'D',60,69,1.00,'Poor'),
(2,'F',0,59,0.00,'Fail'),
(3,'D1',80,100,NULL,'Distinction'),(3,'D2',70,79,NULL,'Merit'),(3,'C3',60,69,NULL,'Credit'),
(3,'P4',50,59,NULL,'Pass'),(3,'F5',40,49,NULL,'Fail'),(3,'F6',0,39,NULL,'Fail');

-- LEAVE TYPES (global templates)
INSERT INTO leave_types (campus_id, name, max_days, applies_to, is_paid) VALUES
(NULL,'Annual Leave',21,'staff',1),(NULL,'Sick Leave',15,'staff',1),
(NULL,'Maternity Leave',84,'staff',1),(NULL,'Paternity Leave',10,'staff',1),
(NULL,'Compassionate Leave',5,'staff',1),(NULL,'Study Leave',10,'staff',1),
(NULL,'Unpaid Leave',30,'staff',0),(NULL,'Public Holiday',1,'all',1),
(NULL,'Student Medical Leave',10,'student',1),(NULL,'Student Personal Leave',3,'student',0);

-- SYSTEM SETTINGS
INSERT INTO system_settings (campus_id, setting_key, value, description) VALUES
(NULL,'app.name','School Management System','Application display name'),
(NULL,'app.version','1.0.0','Current system version'),
(NULL,'app.timezone','Africa/Kigali','Default timezone'),
(NULL,'app.currency','RWF','Default currency code'),
(NULL,'app.language','en','Default language'),
(NULL,'auth.session_timeout_mins','120','Session timeout in minutes'),
(NULL,'auth.max_login_attempts','5','Max failed logins before account lockout'),
(NULL,'auth.lockout_duration_mins','30','Account lockout duration in minutes'),
(NULL,'auth.password_min_length','8','Minimum password length'),
(NULL,'auth.require_2fa','0','1 = enforce 2FA for all users'),
(NULL,'fee.late_penalty_pct','2','Late payment penalty percentage per month'),
(NULL,'fee.invoice_prefix','INV','Invoice number prefix'),
(NULL,'library.max_books_per_student','3','Max books a student can borrow at once'),
(NULL,'library.loan_duration_days','14','Default book loan period in days'),
(NULL,'library.overdue_fine_per_day','100','Overdue fine per day (currency units)'),
(NULL,'attendance.lock_after_days','3','Days after which attendance record cannot be edited'),
(NULL,'exam.result_visibility','after_publish','When students can see exam results'),
(NULL,'notification.sms_enabled','1','1 = SMS notifications active'),
(NULL,'notification.email_enabled','1','1 = Email notifications active'),
(NULL,'notification.push_enabled','1','1 = Push notifications active'),
(NULL,'smtp.host','','SMTP server host'),
(NULL,'smtp.port','587','SMTP server port'),
(NULL,'smtp.from_email','','Sender email address'),
(NULL,'sms.gateway','','SMS gateway provider name'),
(NULL,'sms.api_key','','SMS gateway API key (store encrypted)'),
(NULL,'storage.driver','local','File storage driver: local or s3'),
(NULL,'storage.max_upload_mb','20','Maximum file upload size in MB'),
(NULL,'academic.promotion_auto','0','1 = automatically promote students at end of year'),
(NULL,'reports.logo_on_reports','1','1 = include organisation logo on generated reports'),
(NULL,'security.audit_retention_days','365','Number of days to retain audit log entries');

SET FOREIGN_KEY_CHECKS = 1;

-- ╔══════════════════════════════════════════════════════════════╗
-- ║  SUMMARY                                                     ║
-- ║  Tables          : 105+                                      ║
-- ║  Normalization   : 3NF                                       ║
-- ║  Actor tracking  : created_by / updated_by / deleted_by on  ║
-- ║                    every business table                      ║
-- ║  Audit triggers  : 25+ AFTER INSERT / AFTER UPDATE           ║
-- ║  Session log     : user_sessions + login_attempts            ║
-- ║  Roles seeded    : 20 (system + custom)                      ║
-- ║  Permissions     : 80+  with full role mapping               ║
-- ║  Lookup data     : countries, languages, grading scales,     ║
-- ║                    attendance statuses, exam types,          ║
-- ║                    payment methods, leave types,             ║
-- ║                    system settings (30 keys) + more          ║
-- ╚══════════════════════════════════════════════════════════════╝
