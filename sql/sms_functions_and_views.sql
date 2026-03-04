-- ╔══════════════════════════════════════════════════════════════════════╗
-- ║   SCHOOL MANAGEMENT SYSTEM (SMS)                                     ║
-- ║   STORED FUNCTIONS & VIEWS — Complete Reference                      ║
-- ║                                                                      ║
-- ║   FUNCTIONS  (45)                                                    ║
-- ║     § A  · User & Auth          (6 functions)                        ║
-- ║     § B  · Students             (7 functions)                        ║
-- ║     § C  · Attendance           (5 functions)                        ║
-- ║     § D  · Academic             (5 functions)                        ║
-- ║     § E  · Exams & Results      (6 functions)                        ║
-- ║     § F  · Finance & Fees       (8 functions)                        ║
-- ║     § G  · Payroll              (4 functions)                        ║
-- ║     § H  · Library              (4 functions)                        ║
-- ║                                                                      ║
-- ║   VIEWS  (50)                                                        ║
-- ║     § 1  · Users & Roles        (4 views)                           ║
-- ║     § 2  · Students             (5 views)                           ║
-- ║     § 3  · Attendance           (5 views)                           ║
-- ║     § 4  · Academic             (4 views)                           ║
-- ║     § 5  · Exams & Results      (6 views)                           ║
-- ║     § 6  · Finance              (6 views)                           ║
-- ║     § 7  · Payroll & HR         (4 views)                           ║
-- ║     § 8  · Library              (3 views)                           ║
-- ║     § 9  · Transport & Hostel   (3 views)                           ║
-- ║     § 10 · Health & Discipline  (3 views)                           ║
-- ║     § 11 · Communication        (3 views)                           ║
-- ║     § 12 · Dashboard / KPI      (4 views)                           ║
-- ╚══════════════════════════════════════════════════════════════════════╝

USE sms_db;
SET FOREIGN_KEY_CHECKS = 0;

DELIMITER $$

-- ══════════════════════════════════════════════════════════════════════
-- § A · USER & AUTH FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── A1. fn_user_full_name ────────────────────────────────────────────
-- Returns CONCAT of first + middle (if present) + last name
CREATE FUNCTION fn_user_full_name(p_user_id INT UNSIGNED)
RETURNS VARCHAR(250)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_name VARCHAR(250);
    SELECT CONCAT_WS(' ',
               first_name,
               NULLIF(TRIM(middle_name), ''),
               last_name)
    INTO v_name
    FROM users
    WHERE id = p_user_id;
    RETURN IFNULL(v_name, 'Unknown');
END$$

-- ─── A2. fn_user_role_slug ────────────────────────────────────────────
-- Returns the role slug for a given user
CREATE FUNCTION fn_user_role_slug(p_user_id INT UNSIGNED)
RETURNS VARCHAR(60)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_slug VARCHAR(60);
    SELECT r.slug INTO v_slug
    FROM users u
    JOIN roles r ON r.id = u.role_id
    WHERE u.id = p_user_id;
    RETURN IFNULL(v_slug, 'unknown');
END$$

-- ─── A3. fn_user_has_permission ──────────────────────────────────────
-- Returns 1 if user's role has the given permission slug, else 0
CREATE FUNCTION fn_user_has_permission(p_user_id INT UNSIGNED, p_perm_slug VARCHAR(160))
RETURNS TINYINT(1)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count TINYINT DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM users u
    JOIN role_permissions rp ON rp.role_id = u.role_id
    JOIN permissions p       ON p.id = rp.permission_id
    WHERE u.id = p_user_id AND p.slug = p_perm_slug AND u.is_active = 1;
    RETURN IF(v_count > 0, 1, 0);
END$$

-- ─── A4. fn_is_session_valid ─────────────────────────────────────────
-- Returns 1 if the session token is active and not expired
CREATE FUNCTION fn_is_session_valid(p_token VARCHAR(255))
RETURNS TINYINT(1)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_active TINYINT DEFAULT 0;
    DECLARE v_timeout INT DEFAULT 120;
    -- Read session timeout from system_settings (minutes)
    SELECT IFNULL(CAST(value AS UNSIGNED), 120) INTO v_timeout
    FROM system_settings
    WHERE setting_key = 'auth.session_timeout_mins' AND campus_id IS NULL
    LIMIT 1;

    SELECT COUNT(*) INTO v_active
    FROM user_sessions
    WHERE session_token = p_token
      AND is_active = 1
      AND last_active >= DATE_SUB(NOW(), INTERVAL v_timeout MINUTE);
    RETURN IF(v_active > 0, 1, 0);
END$$

-- ─── A5. fn_count_failed_logins ──────────────────────────────────────
-- Returns number of failed login attempts for an email in the last N minutes
CREATE FUNCTION fn_count_failed_logins(p_email VARCHAR(150), p_minutes INT)
RETURNS INT
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count INT DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM login_attempts
    WHERE email = p_email
      AND status = 'failed'
      AND attempted_at >= DATE_SUB(NOW(), INTERVAL p_minutes MINUTE);
    RETURN v_count;
END$$

-- ─── A6. fn_is_account_locked ────────────────────────────────────────
-- Returns 1 if the account is currently locked due to too many failed logins
CREATE FUNCTION fn_is_account_locked(p_email VARCHAR(150))
RETURNS TINYINT(1)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_max_attempts INT DEFAULT 5;
    DECLARE v_lockout_mins INT DEFAULT 30;
    DECLARE v_recent_fails INT DEFAULT 0;

    SELECT IFNULL(CAST(value AS UNSIGNED), 5) INTO v_max_attempts
    FROM system_settings WHERE setting_key = 'auth.max_login_attempts' AND campus_id IS NULL LIMIT 1;

    SELECT IFNULL(CAST(value AS UNSIGNED), 30) INTO v_lockout_mins
    FROM system_settings WHERE setting_key = 'auth.lockout_duration_mins' AND campus_id IS NULL LIMIT 1;

    SET v_recent_fails = fn_count_failed_logins(p_email, v_lockout_mins);
    RETURN IF(v_recent_fails >= v_max_attempts, 1, 0);
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § B · STUDENT FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── B1. fn_student_full_name ─────────────────────────────────────────
CREATE FUNCTION fn_student_full_name(p_student_id INT UNSIGNED)
RETURNS VARCHAR(250)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_name VARCHAR(250);
    SELECT fn_user_full_name(s.user_id)
    INTO v_name
    FROM students s WHERE s.id = p_student_id;
    RETURN IFNULL(v_name, 'Unknown');
END$$

-- ─── B2. fn_student_admission_number ─────────────────────────────────
CREATE FUNCTION fn_student_admission_number(p_student_id INT UNSIGNED)
RETURNS VARCHAR(50)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_no VARCHAR(50);
    SELECT admission_number INTO v_no FROM students WHERE id = p_student_id;
    RETURN IFNULL(v_no, '');
END$$

-- ─── B3. fn_student_current_section ──────────────────────────────────
-- Returns the section name for a student in the current academic year
CREATE FUNCTION fn_student_current_section(p_student_id INT UNSIGNED)
RETURNS VARCHAR(100)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_section VARCHAR(100);
    SELECT CONCAT(g.name, ' - ', sec.name)
    INTO v_section
    FROM students s
    JOIN sections sec    ON sec.id = s.section_id
    JOIN grades g        ON g.id   = sec.grade_id
    WHERE s.id = p_student_id;
    RETURN IFNULL(v_section, 'Not Assigned');
END$$

-- ─── B4. fn_student_age ───────────────────────────────────────────────
-- Returns student age in years calculated from user date_of_birth
CREATE FUNCTION fn_student_age(p_student_id INT UNSIGNED)
RETURNS TINYINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_dob DATE;
    SELECT u.date_of_birth INTO v_dob
    FROM students s JOIN users u ON u.id = s.user_id
    WHERE s.id = p_student_id;
    RETURN IF(v_dob IS NULL, NULL, TIMESTAMPDIFF(YEAR, v_dob, CURDATE()));
END$$

-- ─── B5. fn_count_students_in_section ────────────────────────────────
-- Returns number of ACTIVE students in a section
CREATE FUNCTION fn_count_students_in_section(p_section_id INT UNSIGNED)
RETURNS SMALLINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count SMALLINT UNSIGNED DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM students
    WHERE section_id = p_section_id AND status = 'active' AND deleted_at IS NULL;
    RETURN v_count;
END$$

-- ─── B6. fn_student_guardian_name ────────────────────────────────────
-- Returns the primary guardian's full name for a student
CREATE FUNCTION fn_student_guardian_name(p_student_id INT UNSIGNED)
RETURNS VARCHAR(250)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_name VARCHAR(250);
    SELECT fn_user_full_name(p.user_id)
    INTO v_name
    FROM student_guardians sg
    JOIN parents p ON p.id = sg.parent_id
    WHERE sg.student_id = p_student_id AND sg.is_primary = 1
    LIMIT 1;
    RETURN IFNULL(v_name, 'Not Assigned');
END$$

-- ─── B7. fn_student_guardian_phone ───────────────────────────────────
-- Returns the primary guardian's phone number
CREATE FUNCTION fn_student_guardian_phone(p_student_id INT UNSIGNED)
RETURNS VARCHAR(30)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_phone VARCHAR(30);
    SELECT u.phone
    INTO v_phone
    FROM student_guardians sg
    JOIN parents p ON p.id = sg.parent_id
    JOIN users u   ON u.id = p.user_id
    WHERE sg.student_id = p_student_id AND sg.is_primary = 1
    LIMIT 1;
    RETURN IFNULL(v_phone, '');
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § C · ATTENDANCE FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── C1. fn_student_attendance_count ─────────────────────────────────
-- Returns count of records matching a specific status code for a student in a term
CREATE FUNCTION fn_student_attendance_count(
    p_student_id INT UNSIGNED,
    p_term_id    INT UNSIGNED,
    p_status_code CHAR(2)
)
RETURNS SMALLINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count SMALLINT UNSIGNED DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM student_attendance sa
    JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
    JOIN terms t ON (sa.attendance_date BETWEEN t.start_date AND t.end_date)
    WHERE sa.student_id  = p_student_id
      AND t.id           = p_term_id
      AND ast.code       = p_status_code;
    RETURN v_count;
END$$

-- ─── C2. fn_student_attendance_percentage ────────────────────────────
-- Returns attendance percentage for a student in a term (Present + Late / Total school days)
CREATE FUNCTION fn_student_attendance_percentage(
    p_student_id INT UNSIGNED,
    p_term_id    INT UNSIGNED
)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total    INT DEFAULT 0;
    DECLARE v_attended INT DEFAULT 0;

    SELECT COUNT(*) INTO v_total
    FROM student_attendance sa
    JOIN terms t ON (sa.attendance_date BETWEEN t.start_date AND t.end_date)
    WHERE sa.student_id = p_student_id AND t.id = p_term_id;

    IF v_total = 0 THEN RETURN 0.00; END IF;

    SELECT COUNT(*) INTO v_attended
    FROM student_attendance sa
    JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
    JOIN terms t ON (sa.attendance_date BETWEEN t.start_date AND t.end_date)
    WHERE sa.student_id = p_student_id
      AND t.id = p_term_id
      AND ast.code IN ('P', 'L', 'RO');  -- Present, Late, Remote = attended

    RETURN ROUND((v_attended / v_total) * 100, 2);
END$$

-- ─── C3. fn_section_attendance_rate ──────────────────────────────────
-- Returns the overall attendance rate % for an entire section on a given date
CREATE FUNCTION fn_section_attendance_rate(
    p_section_id INT UNSIGNED,
    p_date       DATE
)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total    INT DEFAULT 0;
    DECLARE v_present  INT DEFAULT 0;

    SELECT COUNT(DISTINCT sa.student_id) INTO v_total
    FROM student_attendance sa
    WHERE sa.section_id = p_section_id AND sa.attendance_date = p_date;

    IF v_total = 0 THEN RETURN 0.00; END IF;

    SELECT COUNT(*) INTO v_present
    FROM student_attendance sa
    JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
    WHERE sa.section_id = p_section_id
      AND sa.attendance_date = p_date
      AND ast.code IN ('P', 'L', 'RO');

    RETURN ROUND((v_present / v_total) * 100, 2);
END$$

-- ─── C4. fn_staff_attendance_hours ───────────────────────────────────
-- Returns total working hours logged for a staff member in a month
CREATE FUNCTION fn_staff_attendance_hours(
    p_user_id INT UNSIGNED,
    p_year    SMALLINT,
    p_month   TINYINT
)
RETURNS DECIMAL(7,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_hours DECIMAL(7,2) DEFAULT 0;
    SELECT IFNULL(SUM(
               TIMESTAMPDIFF(MINUTE,
                   CONCAT(attendance_date, ' ', check_in),
                   CONCAT(attendance_date, ' ', check_out)) / 60
           ), 0)
    INTO v_hours
    FROM staff_attendance
    WHERE user_id = p_user_id
      AND YEAR(attendance_date)  = p_year
      AND MONTH(attendance_date) = p_month
      AND check_in IS NOT NULL
      AND check_out IS NOT NULL;
    RETURN v_hours;
END$$

-- ─── C5. fn_consecutive_absences ─────────────────────────────────────
-- Returns number of consecutive absent days up to today for a student
CREATE FUNCTION fn_consecutive_absences(p_student_id INT UNSIGNED)
RETURNS SMALLINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count  SMALLINT UNSIGNED DEFAULT 0;
    DECLARE v_date   DATE;
    DECLARE v_status CHAR(2);
    DECLARE done     INT DEFAULT 0;

    DECLARE cur CURSOR FOR
        SELECT sa.attendance_date, ast.code
        FROM student_attendance sa
        JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
        WHERE sa.student_id = p_student_id
        ORDER BY sa.attendance_date DESC;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

    OPEN cur;
    read_loop: LOOP
        FETCH cur INTO v_date, v_status;
        IF done = 1 THEN LEAVE read_loop; END IF;
        IF v_status = 'A' THEN
            SET v_count = v_count + 1;
        ELSE
            LEAVE read_loop;
        END IF;
    END LOOP;
    CLOSE cur;
    RETURN v_count;
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § D · ACADEMIC FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── D1. fn_current_academic_year ────────────────────────────────────
-- Returns the ID of the currently active academic year for a campus
CREATE FUNCTION fn_current_academic_year(p_campus_id INT UNSIGNED)
RETURNS INT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_id INT UNSIGNED;
    SELECT id INTO v_id FROM academic_years
    WHERE campus_id = p_campus_id AND is_current = 1
    LIMIT 1;
    RETURN v_id;
END$$

-- ─── D2. fn_current_term ─────────────────────────────────────────────
-- Returns the ID of the currently active term for a campus
CREATE FUNCTION fn_current_term(p_campus_id INT UNSIGNED)
RETURNS INT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_id INT UNSIGNED;
    SELECT t.id INTO v_id
    FROM terms t
    JOIN academic_years ay ON ay.id = t.academic_year_id
    WHERE ay.campus_id = p_campus_id AND t.is_current = 1
    LIMIT 1;
    RETURN v_id;
END$$

-- ─── D3. fn_section_capacity_available ───────────────────────────────
-- Returns number of remaining seats in a section (capacity minus enrolled)
CREATE FUNCTION fn_section_capacity_available(p_section_id INT UNSIGNED)
RETURNS SMALLINT
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_capacity SMALLINT DEFAULT 40;
    DECLARE v_enrolled SMALLINT DEFAULT 0;
    SELECT capacity INTO v_capacity FROM sections WHERE id = p_section_id;
    SET v_enrolled = fn_count_students_in_section(p_section_id);
    RETURN v_capacity - v_enrolled;
END$$

-- ─── D4. fn_subject_teacher_name ──────────────────────────────────────
-- Returns the teacher's full name for a subject in a given section/term
CREATE FUNCTION fn_subject_teacher_name(
    p_subject_id INT UNSIGNED,
    p_section_id INT UNSIGNED,
    p_term_id    INT UNSIGNED
)
RETURNS VARCHAR(250)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_name VARCHAR(250);
    SELECT fn_user_full_name(t.user_id)
    INTO v_name
    FROM timetables tt
    JOIN teachers t ON t.id = tt.teacher_id
    WHERE tt.subject_id = p_subject_id
      AND tt.section_id = p_section_id
      AND tt.term_id    = p_term_id
    LIMIT 1;
    RETURN IFNULL(v_name, 'Not Assigned');
END$$

-- ─── D5. fn_teacher_weekly_periods ────────────────────────────────────
-- Returns the number of teaching periods per week for a teacher in a term
CREATE FUNCTION fn_teacher_weekly_periods(
    p_teacher_id INT UNSIGNED,
    p_term_id    INT UNSIGNED
)
RETURNS TINYINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count TINYINT UNSIGNED DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM timetables
    WHERE teacher_id = p_teacher_id AND term_id = p_term_id;
    RETURN v_count;
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § E · EXAMS & RESULTS FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── E1. fn_student_subject_score ────────────────────────────────────
-- Returns marks obtained by a student for a subject in an exam
CREATE FUNCTION fn_student_subject_score(
    p_student_id  INT UNSIGNED,
    p_exam_id     INT UNSIGNED,
    p_subject_id  INT UNSIGNED
)
RETURNS DECIMAL(6,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_marks DECIMAL(6,2);
    SELECT er.marks_obtained INTO v_marks
    FROM exam_results er
    JOIN exam_schedules es ON es.id = er.exam_schedule_id
    WHERE er.student_id  = p_student_id
      AND es.exam_id     = p_exam_id
      AND es.subject_id  = p_subject_id
    LIMIT 1;
    RETURN v_marks;
END$$

-- ─── E2. fn_student_total_marks ──────────────────────────────────────
-- Returns the sum of all marks for a student across all subjects in an exam
CREATE FUNCTION fn_student_total_marks(
    p_student_id INT UNSIGNED,
    p_exam_id    INT UNSIGNED
)
RETURNS DECIMAL(8,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(8,2) DEFAULT 0;
    SELECT IFNULL(SUM(er.marks_obtained), 0) INTO v_total
    FROM exam_results er
    JOIN exam_schedules es ON es.id = er.exam_schedule_id
    WHERE er.student_id = p_student_id
      AND es.exam_id    = p_exam_id
      AND er.is_absent  = 0;
    RETURN v_total;
END$$

-- ─── E3. fn_student_exam_percentage ──────────────────────────────────
-- Returns the percentage score for a student in an exam
CREATE FUNCTION fn_student_exam_percentage(
    p_student_id INT UNSIGNED,
    p_exam_id    INT UNSIGNED
)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_obtained DECIMAL(8,2) DEFAULT 0;
    DECLARE v_maximum  DECIMAL(8,2) DEFAULT 0;
    SELECT IFNULL(SUM(er.marks_obtained), 0) INTO v_obtained
    FROM exam_results er
    JOIN exam_schedules es ON es.id = er.exam_schedule_id
    WHERE er.student_id = p_student_id AND es.exam_id = p_exam_id AND er.is_absent = 0;

    SELECT IFNULL(SUM(es.max_marks), 0) INTO v_maximum
    FROM exam_schedules es
    WHERE es.exam_id = p_exam_id;

    IF v_maximum = 0 THEN RETURN 0.00; END IF;
    RETURN ROUND((v_obtained / v_maximum) * 100, 2);
END$$

-- ─── E4. fn_get_grade_label ───────────────────────────────────────────
-- Returns the grade label (A, B+, etc.) for a given score from a grading scale
CREATE FUNCTION fn_get_grade_label(
    p_grading_scale_id INT UNSIGNED,
    p_score            DECIMAL(6,2)
)
RETURNS VARCHAR(10)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_label VARCHAR(10);
    SELECT grade_label INTO v_label
    FROM grading_scale_entries
    WHERE grading_scale_id = p_grading_scale_id
      AND p_score >= min_score
      AND p_score <= max_score
    ORDER BY min_score DESC
    LIMIT 1;
    RETURN IFNULL(v_label, 'N/A');
END$$

-- ─── E5. fn_student_rank_in_section ──────────────────────────────────
-- Returns the rank (position) of a student among their section peers in an exam
CREATE FUNCTION fn_student_rank_in_section(
    p_student_id INT UNSIGNED,
    p_exam_id    INT UNSIGNED,
    p_section_id INT UNSIGNED
)
RETURNS SMALLINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_student_score DECIMAL(8,2);
    DECLARE v_rank          SMALLINT UNSIGNED DEFAULT 1;

    SELECT fn_student_total_marks(p_student_id, p_exam_id) INTO v_student_score;

    SELECT COUNT(*) + 1 INTO v_rank
    FROM students s
    WHERE s.section_id = p_section_id
      AND s.status = 'active'
      AND fn_student_total_marks(s.id, p_exam_id) > v_student_score;

    RETURN v_rank;
END$$

-- ─── E6. fn_section_pass_rate ────────────────────────────────────────
-- Returns the percentage of students who passed (above pass_marks) in an exam schedule
CREATE FUNCTION fn_section_pass_rate(p_exam_schedule_id INT UNSIGNED)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total  INT DEFAULT 0;
    DECLARE v_passed INT DEFAULT 0;
    DECLARE v_pass_marks DECIMAL(6,2) DEFAULT 40;

    SELECT pass_marks INTO v_pass_marks
    FROM exam_schedules WHERE id = p_exam_schedule_id;

    SELECT COUNT(*) INTO v_total
    FROM exam_results
    WHERE exam_schedule_id = p_exam_schedule_id AND is_absent = 0;

    IF v_total = 0 THEN RETURN 0.00; END IF;

    SELECT COUNT(*) INTO v_passed
    FROM exam_results
    WHERE exam_schedule_id = p_exam_schedule_id
      AND is_absent = 0
      AND marks_obtained >= v_pass_marks;

    RETURN ROUND((v_passed / v_total) * 100, 2);
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § F · FINANCE FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── F1. fn_invoice_balance ───────────────────────────────────────────
-- Returns the outstanding balance on an invoice
CREATE FUNCTION fn_invoice_balance(p_invoice_id INT UNSIGNED)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_net_amount  DECIMAL(14,2) DEFAULT 0;
    DECLARE v_paid_amount DECIMAL(14,2) DEFAULT 0;
    SELECT net_amount, paid_amount INTO v_net_amount, v_paid_amount
    FROM invoices WHERE id = p_invoice_id;
    RETURN GREATEST(v_net_amount - v_paid_amount, 0);
END$$

-- ─── F2. fn_student_total_outstanding ────────────────────────────────
-- Returns total outstanding (unpaid) fee balance for a student
CREATE FUNCTION fn_student_total_outstanding(p_student_id INT UNSIGNED)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0;
    SELECT IFNULL(SUM(net_amount - paid_amount), 0) INTO v_total
    FROM invoices
    WHERE student_id = p_student_id
      AND status NOT IN ('cancelled', 'paid')
      AND deleted_at IS NULL;
    RETURN GREATEST(v_total, 0);
END$$

-- ─── F3. fn_student_total_paid ────────────────────────────────────────
-- Returns total amount paid by a student in a given academic year
CREATE FUNCTION fn_student_total_paid(
    p_student_id     INT UNSIGNED,
    p_academic_year_id INT UNSIGNED
)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0;
    SELECT IFNULL(SUM(p.amount), 0) INTO v_total
    FROM payments p
    JOIN invoices i ON i.id = p.invoice_id
    WHERE i.student_id       = p_student_id
      AND i.academic_year_id = p_academic_year_id
      AND p.voided_at IS NULL;
    RETURN v_total;
END$$

-- ─── F4. fn_calculate_late_fee ────────────────────────────────────────
-- Returns calculated late fee for an invoice based on days overdue
CREATE FUNCTION fn_calculate_late_fee(p_invoice_id INT UNSIGNED)
RETURNS DECIMAL(12,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    -- All DECLAREs must come first
    DECLARE v_due_date       DATE;
    DECLARE v_days_overdue   INT DEFAULT 0;
    DECLARE v_late_fee_rate  DECIMAL(10,2) DEFAULT 0;
    DECLARE v_net_amount     DECIMAL(14,2) DEFAULT 0;
    DECLARE v_pct            DECIMAL(5,2) DEFAULT 2;   -- ← moved up here

    SELECT due_date, net_amount INTO v_due_date, v_net_amount
    FROM invoices WHERE id = p_invoice_id;

    IF v_due_date IS NULL OR CURDATE() <= v_due_date THEN
        RETURN 0.00;
    END IF;

    SET v_days_overdue = DATEDIFF(CURDATE(), v_due_date);

    SELECT IFNULL(MAX(fs.late_fee_per_day), 0) INTO v_late_fee_rate
    FROM invoice_line_items ili
    JOIN fee_structures fs ON fs.id = ili.fee_structure_id
    WHERE ili.invoice_id = p_invoice_id;

    IF v_late_fee_rate > 0 THEN
        RETURN ROUND(v_days_overdue * v_late_fee_rate, 2);
    END IF;

    -- Fallback: use global late penalty percentage
    SELECT IFNULL(CAST(value AS DECIMAL(5,2)), 2) INTO v_pct
    FROM system_settings
    WHERE setting_key = 'fee.late_penalty_pct'
      AND campus_id IS NULL
    LIMIT 1;

    RETURN ROUND((v_net_amount * v_pct / 100), 2);
END$$

-- ─── F5. fn_campus_fee_collected ──────────────────────────────────────
-- Returns total fees collected for a campus in a given academic year
CREATE FUNCTION fn_campus_fee_collected(
    p_campus_id      INT UNSIGNED,
    p_academic_year_id INT UNSIGNED
)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0;
    SELECT IFNULL(SUM(p.amount), 0) INTO v_total
    FROM payments p
    JOIN invoices i ON i.id = p.invoice_id
    JOIN students s ON s.id = i.student_id
    JOIN users u    ON u.id = s.user_id
    WHERE u.campus_id          = p_campus_id
      AND i.academic_year_id   = p_academic_year_id
      AND p.voided_at IS NULL;
    RETURN v_total;
END$$

-- ─── F6. fn_campus_total_expected ─────────────────────────────────────
-- Returns total expected (invoiced) amount for a campus in a year
CREATE FUNCTION fn_campus_total_expected(
    p_campus_id      INT UNSIGNED,
    p_academic_year_id INT UNSIGNED
)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0;
    SELECT IFNULL(SUM(i.net_amount), 0) INTO v_total
    FROM invoices i
    JOIN students s ON s.id = i.student_id
    JOIN users u    ON u.id = s.user_id
    WHERE u.campus_id = p_campus_id
      AND i.academic_year_id = p_academic_year_id
      AND i.status != 'cancelled';
    RETURN v_total;
END$$

-- ─── F7. fn_generate_invoice_number ──────────────────────────────────
-- Generates the next sequential invoice number with prefix from settings
CREATE FUNCTION fn_generate_invoice_number(p_campus_id INT UNSIGNED)
RETURNS VARCHAR(50)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_prefix   VARCHAR(10) DEFAULT 'INV';
    DECLARE v_last_no  INT DEFAULT 0;
    DECLARE v_year     VARCHAR(4);

    SELECT IFNULL(value, 'INV') INTO v_prefix
    FROM system_settings WHERE setting_key = 'fee.invoice_prefix' AND campus_id IS NULL LIMIT 1;

    SET v_year = YEAR(CURDATE());

    SELECT IFNULL(MAX(
        CAST(SUBSTRING_INDEX(invoice_number, '-', -1) AS UNSIGNED)
    ), 0) INTO v_last_no
    FROM invoices i
    JOIN students s ON s.id = i.student_id
    JOIN users u    ON u.id = s.user_id
    WHERE u.campus_id = p_campus_id
      AND invoice_number LIKE CONCAT(v_prefix, '-', v_year, '-%');

    RETURN CONCAT(v_prefix, '-', v_year, '-', LPAD(v_last_no + 1, 5, '0'));
END$$

-- ─── F8. fn_student_scholarship_discount ─────────────────────────────
-- Returns total scholarship discount amount for a student in a year
CREATE FUNCTION fn_student_scholarship_discount(
    p_student_id     INT UNSIGNED,
    p_academic_year_id INT UNSIGNED
)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0;
    SELECT IFNULL(SUM(
        CASE sc.discount_type
            WHEN 'fixed'      THEN sc.discount_value
            WHEN 'percentage' THEN (
                SELECT IFNULL(SUM(fs.amount), 0) * sc.discount_value / 100
                FROM fee_structures fs
                WHERE fs.academic_year_id = p_academic_year_id
            )
            ELSE 0
        END
    ), 0) INTO v_total
    FROM student_scholarships ss
    JOIN scholarships sc ON sc.id = ss.scholarship_id
    WHERE ss.student_id       = p_student_id
      AND ss.academic_year_id = p_academic_year_id;
    RETURN v_total;
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § G · PAYROLL FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── G1. fn_employee_gross_salary ────────────────────────────────────
-- Returns total gross salary (basic + all earnings) for a user
CREATE FUNCTION fn_employee_gross_salary(p_user_id INT UNSIGNED)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_basic DECIMAL(14,2) DEFAULT 0;
    DECLARE v_allowances DECIMAL(14,2) DEFAULT 0;

    SELECT IFNULL(ss.basic_salary, 0) INTO v_basic
    FROM employee_salary_assignments esa
    JOIN salary_structures ss ON ss.id = esa.salary_structure_id
    WHERE esa.user_id = p_user_id
      AND esa.effective_from <= CURDATE()
      AND (esa.effective_to IS NULL OR esa.effective_to >= CURDATE())
    ORDER BY esa.effective_from DESC LIMIT 1;

    SELECT IFNULL(SUM(
        CASE sc.calc_type
            WHEN 'fixed'      THEN sc.value
            WHEN 'percentage' THEN (v_basic * sc.value / 100)
            ELSE 0
        END
    ), 0) INTO v_allowances
    FROM employee_salary_assignments esa
    JOIN salary_structures ss  ON ss.id = esa.salary_structure_id
    JOIN salary_components sc  ON sc.salary_structure_id = ss.id
    WHERE esa.user_id = p_user_id
      AND sc.type = 'earning'
      AND esa.effective_from <= CURDATE()
      AND (esa.effective_to IS NULL OR esa.effective_to >= CURDATE());

    RETURN v_basic + v_allowances;
END$$

-- ─── G2. fn_employee_total_deductions ────────────────────────────────
-- Returns total deductions for a user based on current salary structure
CREATE FUNCTION fn_employee_total_deductions(p_user_id INT UNSIGNED)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_basic      DECIMAL(14,2) DEFAULT 0;
    DECLARE v_deductions DECIMAL(14,2) DEFAULT 0;

    SELECT IFNULL(ss.basic_salary, 0) INTO v_basic
    FROM employee_salary_assignments esa
    JOIN salary_structures ss ON ss.id = esa.salary_structure_id
    WHERE esa.user_id = p_user_id
      AND esa.effective_from <= CURDATE()
      AND (esa.effective_to IS NULL OR esa.effective_to >= CURDATE())
    ORDER BY esa.effective_from DESC LIMIT 1;

    SELECT IFNULL(SUM(
        CASE sc.calc_type
            WHEN 'fixed'      THEN sc.value
            WHEN 'percentage' THEN (v_basic * sc.value / 100)
            ELSE 0
        END
    ), 0) INTO v_deductions
    FROM employee_salary_assignments esa
    JOIN salary_structures ss ON ss.id = esa.salary_structure_id
    JOIN salary_components sc ON sc.salary_structure_id = ss.id
    WHERE esa.user_id = p_user_id
      AND sc.type = 'deduction'
      AND esa.effective_from <= CURDATE()
      AND (esa.effective_to IS NULL OR esa.effective_to >= CURDATE());

    RETURN v_deductions;
END$$

-- ─── G3. fn_employee_net_salary ──────────────────────────────────────
-- Returns net salary (gross minus deductions)
CREATE FUNCTION fn_employee_net_salary(p_user_id INT UNSIGNED)
RETURNS DECIMAL(14,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    RETURN fn_employee_gross_salary(p_user_id) - fn_employee_total_deductions(p_user_id);
END$$

-- ─── G4. fn_leave_days_remaining ─────────────────────────────────────
-- Returns remaining leave days of a given type for a user in the current year
CREATE FUNCTION fn_leave_days_remaining(
    p_user_id      INT UNSIGNED,
    p_leave_type_id INT UNSIGNED
)
RETURNS SMALLINT
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_max_days SMALLINT DEFAULT 0;
    DECLARE v_used     SMALLINT DEFAULT 0;

    SELECT max_days INTO v_max_days FROM leave_types WHERE id = p_leave_type_id;

    SELECT IFNULL(SUM(DATEDIFF(to_date, from_date) + 1), 0) INTO v_used
    FROM leave_requests
    WHERE user_id       = p_user_id
      AND leave_type_id = p_leave_type_id
      AND status        = 'approved'
      AND YEAR(from_date) = YEAR(CURDATE());

    RETURN GREATEST(v_max_days - v_used, 0);
END$$

-- ══════════════════════════════════════════════════════════════════════
-- § H · LIBRARY FUNCTIONS
-- ══════════════════════════════════════════════════════════════════════

-- ─── H1. fn_book_available_copies ─────────────────────────────────────
-- Returns current available copies of a book
CREATE FUNCTION fn_book_available_copies(p_book_id INT UNSIGNED)
RETURNS SMALLINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_total SMALLINT DEFAULT 0;
    DECLARE v_issued SMALLINT DEFAULT 0;
    SELECT total_copies INTO v_total FROM books WHERE id = p_book_id;
    SELECT COUNT(*) INTO v_issued FROM book_issues
    WHERE book_id = p_book_id AND returned_date IS NULL;
    RETURN GREATEST(v_total - v_issued, 0);
END$$

-- ─── H2. fn_book_overdue_fine ─────────────────────────────────────────
-- Calculates overdue fine for a given book issue record
CREATE FUNCTION fn_book_overdue_fine(p_issue_id INT UNSIGNED)
RETURNS DECIMAL(10,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_due_date     DATE;
    DECLARE v_return_date  DATE;
    DECLARE v_fine_per_day DECIMAL(8,2) DEFAULT 100;
    DECLARE v_days_late    INT DEFAULT 0;

    SELECT due_date, returned_date INTO v_due_date, v_return_date
    FROM book_issues WHERE id = p_issue_id;

    SELECT IFNULL(CAST(value AS DECIMAL(8,2)), 100) INTO v_fine_per_day
    FROM system_settings WHERE setting_key = 'library.overdue_fine_per_day' AND campus_id IS NULL LIMIT 1;

    SET v_days_late = DATEDIFF(
        IF(v_return_date IS NULL, CURDATE(), v_return_date),
        v_due_date
    );

    IF v_days_late <= 0 THEN RETURN 0.00; END IF;
    RETURN ROUND(v_days_late * v_fine_per_day, 2);
END$$

-- ─── H3. fn_user_books_currently_borrowed ─────────────────────────────
-- Returns count of books currently borrowed by a user
CREATE FUNCTION fn_user_books_currently_borrowed(p_user_id INT UNSIGNED)
RETURNS TINYINT UNSIGNED
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_count TINYINT UNSIGNED DEFAULT 0;
    SELECT COUNT(*) INTO v_count
    FROM book_issues
    WHERE user_id = p_user_id AND returned_date IS NULL;
    RETURN v_count;
END$$

-- ─── H4. fn_can_borrow_book ───────────────────────────────────────────
-- Returns 1 if user is eligible to borrow (under limit and no overdue)
CREATE FUNCTION fn_can_borrow_book(p_user_id INT UNSIGNED)
RETURNS TINYINT(1)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_max_books TINYINT DEFAULT 3;
    DECLARE v_current   TINYINT DEFAULT 0;
    DECLARE v_overdue   INT DEFAULT 0;

    SELECT IFNULL(CAST(value AS UNSIGNED), 3) INTO v_max_books
    FROM system_settings WHERE setting_key = 'library.max_books_per_student' AND campus_id IS NULL LIMIT 1;

    SET v_current = fn_user_books_currently_borrowed(p_user_id);

    SELECT COUNT(*) INTO v_overdue
    FROM book_issues
    WHERE user_id = p_user_id
      AND returned_date IS NULL
      AND due_date < CURDATE();

    IF v_current >= v_max_books OR v_overdue > 0 THEN RETURN 0; END IF;
    RETURN 1;
END$$

DELIMITER ;

-- ══════════════════════════════════════════════════════════════════════
-- ══════════════════════════════════════════════════════════════════════
-- VIEWS
-- ══════════════════════════════════════════════════════════════════════
-- ══════════════════════════════════════════════════════════════════════

-- ══════════════════════════════════════════════════════════════════════
-- § 1 · USERS & ROLES VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V1.1 vw_users_full ───────────────────────────────────────────────
-- Complete user profile including role, campus, country
CREATE OR REPLACE VIEW vw_users_full AS
SELECT
    u.id                                                  AS user_id,
    CONCAT_WS(' ',
        u.first_name,
        NULLIF(TRIM(u.middle_name),''),
        u.last_name)                                      AS full_name,
    u.first_name,
    u.middle_name,
    u.last_name,
    u.email,
    u.phone,
    u.gender,
    u.date_of_birth,
    TIMESTAMPDIFF(YEAR, u.date_of_birth, CURDATE())       AS age,
    r.name                                                AS role_name,
    r.slug                                                AS role_slug,
    c.name                                                AS campus_name,
    co.name                                               AS nationality_name,
    u.is_active,
    u.two_fa_enabled,
    u.last_login,
    u.created_at,
    fn_user_full_name(u.created_by)                       AS created_by_name
FROM users u
LEFT JOIN roles    r  ON r.id  = u.role_id
LEFT JOIN campuses c  ON c.id  = u.campus_id
LEFT JOIN countries co ON co.id = u.nationality
WHERE u.deleted_at IS NULL;

-- ─── V1.2 vw_role_permission_matrix ──────────────────────────────────
-- Shows which permissions each role has
CREATE OR REPLACE VIEW vw_role_permission_matrix AS
SELECT
    r.id                                    AS role_id,
    r.name                                  AS role_name,
    r.slug                                  AS role_slug,
    p.module,
    p.action,
    p.slug                                  AS permission_slug,
    rp.granted_at,
    fn_user_full_name(rp.granted_by)        AS granted_by_name
FROM role_permissions rp
JOIN roles r      ON r.id = rp.role_id
JOIN permissions p ON p.id = rp.permission_id
ORDER BY r.name, p.module, p.action;

-- ─── V1.3 vw_active_sessions ──────────────────────────────────────────
-- All currently active user sessions with user details
CREATE OR REPLACE VIEW vw_active_sessions AS
SELECT
    us.id                                       AS session_id,
    us.user_id,
    fn_user_full_name(us.user_id)               AS full_name,
    fn_user_role_slug(us.user_id)               AS role,
    u.campus_id,
    c.name                                      AS campus_name,
    us.ip_address,
    us.device_type,
    us.location,
    us.started_at,
    us.last_active,
    TIMESTAMPDIFF(MINUTE, us.last_active, NOW()) AS idle_minutes
FROM user_sessions us
JOIN users   u ON u.id = us.user_id
LEFT JOIN campuses c ON c.id = u.campus_id
WHERE us.is_active = 1
ORDER BY us.last_active DESC;

-- ─── V1.4 vw_login_audit ──────────────────────────────────────────────
-- Recent login attempts with user context
CREATE OR REPLACE VIEW vw_login_audit AS
SELECT
    la.id,
    la.email,
    la.phone,
    fn_user_full_name(la.user_id)               AS user_name,
    fn_user_role_slug(la.user_id)               AS role,
    la.ip_address,
    la.status,
    la.failure_reason,
    la.user_agent,
    la.attempted_at
FROM login_attempts la
ORDER BY la.attempted_at DESC;

-- ══════════════════════════════════════════════════════════════════════
-- § 2 · STUDENT VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V2.1 vw_students_full ────────────────────────────────────────────
-- Complete student roster with section, grade, guardian info
CREATE OR REPLACE VIEW vw_students_full AS
SELECT
    s.id                                                  AS student_id,
    s.admission_number,
    fn_user_full_name(s.user_id)                          AS full_name,
    u.email,
    u.phone,
    u.gender,
    u.date_of_birth,
    fn_student_age(s.id)                                  AS age,
    sec.name                                              AS section_name,
    g.name                                                AS grade_name,
    el.name                                               AS education_level,
    ay.name                                               AS academic_year,
    c.name                                                AS campus_name,
    s.blood_group,
    s.religion,
    s.status,
    s.admission_date,
    s.rfid_tag,
    s.qr_code,
    fn_student_guardian_name(s.id)                        AS primary_guardian,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    fn_student_total_outstanding(s.id)                    AS outstanding_balance,
    fn_user_full_name(s.created_by)                       AS enrolled_by,
    s.created_at                                          AS enrolled_at
FROM students s
JOIN users u             ON u.id  = s.user_id
LEFT JOIN sections sec   ON sec.id = s.section_id
LEFT JOIN grades g       ON g.id   = sec.grade_id
LEFT JOIN education_levels el ON el.id = g.education_level_id
LEFT JOIN campuses c     ON c.id   = u.campus_id
LEFT JOIN academic_years ay ON ay.id = s.academic_year_id
WHERE s.deleted_at IS NULL;

-- ─── V2.2 vw_student_enrollments_current ──────────────────────────────
-- Current-term enrollment snapshot
CREATE OR REPLACE VIEW vw_student_enrollments_current AS
SELECT
    se.id                                                 AS enrollment_id,
    se.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    t.name                                                AS term,
    ay.name                                               AS academic_year,
    se.enrolled_at,
    se.status                                             AS enrollment_status,
    fn_user_full_name(se.created_by)                      AS enrolled_by
FROM student_enrollments se
JOIN students s      ON s.id   = se.student_id
JOIN sections sec    ON sec.id = se.section_id
JOIN academic_years ay ON ay.id = se.academic_year_id
LEFT JOIN terms t    ON t.id   = se.term_id
LEFT JOIN grades g   ON g.id   = sec.grade_id
WHERE ay.is_current = 1
  AND se.status = 'active';

-- ─── V2.3 vw_student_guardians_full ──────────────────────────────────
-- Student → guardian mapping with contact details
CREATE OR REPLACE VIEW vw_student_guardians_full AS
SELECT
    sg.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    fn_user_full_name(p.user_id)                          AS guardian_name,
    pu.email                                              AS guardian_email,
    pu.phone                                              AS guardian_phone,
    sg.relationship,
    sg.is_primary,
    sg.can_pickup,
    p.occupation
FROM student_guardians sg
JOIN students s ON s.id  = sg.student_id
JOIN parents p  ON p.id  = sg.parent_id
JOIN users pu   ON pu.id = p.user_id
WHERE s.deleted_at IS NULL;

-- ─── V2.4 vw_student_promotions_history ──────────────────────────────
-- All student promotions / transfers with actors
CREATE OR REPLACE VIEW vw_student_promotions_history AS
SELECT
    sp.id,
    sp.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sf.name                                               AS from_section,
    st.name                                               AS to_section,
    ay.name                                               AS academic_year,
    sp.promotion_type,
    sp.remarks,
    fn_user_full_name(sp.promoted_by)                     AS promoted_by_name,
    sp.promoted_at
FROM student_promotions sp
JOIN students s         ON s.id   = sp.student_id
LEFT JOIN sections sf   ON sf.id  = sp.from_section_id
LEFT JOIN sections st   ON st.id  = sp.to_section_id
JOIN academic_years ay  ON ay.id  = sp.academic_year_id;

-- ─── V2.5 vw_alumni_directory ────────────────────────────────────────
-- Alumni listing with campus and contact
CREATE OR REPLACE VIEW vw_alumni_directory AS
SELECT
    al.id                                                 AS alumni_id,
    fn_user_full_name(al.user_id)                         AS full_name,
    u.email,
    u.phone,
    al.graduation_year,
    al.program,
    c.name                                                AS campus_name,
    al.current_employer,
    al.current_position,
    al.linkedin_url
FROM alumni al
JOIN users u         ON u.id  = al.user_id
LEFT JOIN campuses c ON c.id  = al.campus_id;

-- ══════════════════════════════════════════════════════════════════════
-- § 3 · ATTENDANCE VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V3.1 vw_attendance_daily ─────────────────────────────────────────
-- Daily attendance roll showing all records with status colour
CREATE OR REPLACE VIEW vw_attendance_daily AS
SELECT
    sa.id,
    sa.attendance_date,
    sa.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    ast.name                                              AS status,
    ast.code                                              AS status_code,
    ast.colour                                            AS status_colour,
    sa.method,
    sa.remarks,
    p.name                                                AS period,
    fn_user_full_name(sa.recorded_by)                     AS recorded_by_name,
    sa.created_at,
    fn_user_full_name(sa.updated_by)                      AS last_updated_by,
    sa.updated_at
FROM student_attendance sa
JOIN students s           ON s.id   = sa.student_id
JOIN sections sec         ON sec.id = sa.section_id
JOIN grades g             ON g.id   = sec.grade_id
JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
LEFT JOIN periods p       ON p.id   = sa.period_id;

-- ─── V3.2 vw_attendance_monthly_summary ──────────────────────────────
-- Monthly summary per student: days present, absent, late, percentage
CREATE OR REPLACE VIEW vw_attendance_monthly_summary AS
SELECT
    s.id                                                  AS student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    YEAR(sa.attendance_date)                              AS year,
    MONTH(sa.attendance_date)                             AS month,
    MONTHNAME(sa.attendance_date)                         AS month_name,
    COUNT(*)                                              AS total_days,
    SUM(CASE WHEN ast.code = 'P'  THEN 1 ELSE 0 END)     AS days_present,
    SUM(CASE WHEN ast.code = 'A'  THEN 1 ELSE 0 END)     AS days_absent,
    SUM(CASE WHEN ast.code = 'L'  THEN 1 ELSE 0 END)     AS days_late,
    SUM(CASE WHEN ast.code = 'E'  THEN 1 ELSE 0 END)     AS days_excused,
    SUM(CASE WHEN ast.code = 'S'  THEN 1 ELSE 0 END)     AS days_sick,
    SUM(CASE WHEN ast.code IN ('P','L','RO') THEN 1 ELSE 0 END) AS days_attended,
    ROUND(
        SUM(CASE WHEN ast.code IN ('P','L','RO') THEN 1 ELSE 0 END)
        / COUNT(*) * 100, 2)                              AS attendance_pct
FROM student_attendance sa
JOIN students s              ON s.id   = sa.student_id
JOIN sections sec            ON sec.id = sa.section_id
JOIN grades g                ON g.id   = sec.grade_id
JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
GROUP BY s.id, YEAR(sa.attendance_date), MONTH(sa.attendance_date);

-- ─── V3.3 vw_absent_today ─────────────────────────────────────────────
-- All students marked absent today with guardian contact
CREATE OR REPLACE VIEW vw_absent_today AS
SELECT
    sa.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    fn_student_guardian_name(s.id)                        AS guardian_name,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    sa.remarks,
    fn_user_full_name(sa.recorded_by)                     AS recorded_by_name
FROM student_attendance sa
JOIN students s           ON s.id   = sa.student_id
JOIN sections sec         ON sec.id = sa.section_id
JOIN grades g             ON g.id   = sec.grade_id
JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
JOIN users u              ON u.id   = s.user_id
JOIN campuses c           ON c.id   = u.campus_id
WHERE sa.attendance_date = CURDATE()
  AND ast.code = 'A';

-- ─── V3.4 vw_staff_attendance_summary ────────────────────────────────
-- Monthly staff attendance summary with hours
CREATE OR REPLACE VIEW vw_staff_attendance_summary AS
SELECT
    sa.user_id,
    fn_user_full_name(sa.user_id)                         AS staff_name,
    fn_user_role_slug(sa.user_id)                         AS role,
    YEAR(sa.attendance_date)                              AS year,
    MONTH(sa.attendance_date)                             AS month,
    COUNT(*)                                              AS working_days,
    SUM(CASE WHEN ast.code = 'P'  THEN 1 ELSE 0 END)     AS days_present,
    SUM(CASE WHEN ast.code = 'A'  THEN 1 ELSE 0 END)     AS days_absent,
    SUM(CASE WHEN ast.code = 'L'  THEN 1 ELSE 0 END)     AS days_late,
    ROUND(
        SUM(TIMESTAMPDIFF(MINUTE,
            CONCAT(sa.attendance_date,' ',sa.check_in),
            CONCAT(sa.attendance_date,' ',sa.check_out))) / 60, 2) AS total_hours
FROM staff_attendance sa
JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
GROUP BY sa.user_id, YEAR(sa.attendance_date), MONTH(sa.attendance_date);

-- ─── V3.5 vw_chronic_absentees ────────────────────────────────────────
-- Students with attendance below 75% in the current term
CREATE OR REPLACE VIEW vw_chronic_absentees AS
SELECT
    s.id                                                  AS student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    t.name                                                AS term,
    COUNT(*)                                              AS total_days_recorded,
    SUM(CASE WHEN ast.code IN ('P','L','RO') THEN 1 ELSE 0 END) AS days_attended,
    ROUND(SUM(CASE WHEN ast.code IN ('P','L','RO') THEN 1 ELSE 0 END)
          / COUNT(*) * 100, 2)                            AS attendance_pct,
    fn_student_guardian_phone(s.id)                       AS guardian_phone
FROM student_attendance sa
JOIN students s              ON s.id   = sa.student_id
JOIN sections sec            ON sec.id = sa.section_id
JOIN grades g                ON g.id   = sec.grade_id
JOIN attendance_statuses ast ON ast.id = sa.attendance_status_id
JOIN users u                 ON u.id   = s.user_id
JOIN campuses c              ON c.id   = u.campus_id
JOIN terms t                 ON (sa.attendance_date BETWEEN t.start_date AND t.end_date)
WHERE t.is_current = 1
GROUP BY s.id, t.id
HAVING attendance_pct < 75
ORDER BY attendance_pct ASC;

-- ══════════════════════════════════════════════════════════════════════
-- § 4 · ACADEMIC VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V4.1 vw_timetable_full ───────────────────────────────────────────
-- Full timetable with teacher, subject, section, period detail
CREATE OR REPLACE VIEW vw_timetable_full AS
SELECT
    tt.id,
    c.name                                                AS campus,
    ay.name                                               AS academic_year,
    t.name                                                AS term,
    g.name                                                AS grade,
    sec.name                                              AS section,
    sub.name                                              AS subject,
    sub.code                                              AS subject_code,
    fn_user_full_name(te.user_id)                         AS teacher_name,
    p.name                                                AS period,
    p.start_time,
    p.end_time,
    CASE tt.day_of_week
        WHEN 1 THEN 'Monday'   WHEN 2 THEN 'Tuesday'
        WHEN 3 THEN 'Wednesday' WHEN 4 THEN 'Thursday'
        WHEN 5 THEN 'Friday'   WHEN 6 THEN 'Saturday'
        WHEN 7 THEN 'Sunday'
    END                                                   AS day_name,
    tt.day_of_week,
    tt.room,
    fn_user_full_name(tt.created_by)                      AS created_by_name,
    fn_user_full_name(tt.updated_by)                      AS last_updated_by
FROM timetables tt
JOIN sections sec         ON sec.id = tt.section_id
JOIN grades g             ON g.id   = sec.grade_id
JOIN campuses c           ON c.id   = g.campus_id
JOIN academic_years ay    ON ay.id  = (SELECT academic_year_id FROM terms WHERE id = tt.term_id)
JOIN terms t              ON t.id   = tt.term_id
JOIN subjects sub         ON sub.id = tt.subject_id
JOIN teachers te          ON te.id  = tt.teacher_id
JOIN periods p            ON p.id   = tt.period_id
ORDER BY tt.day_of_week, p.start_time;

-- ─── V4.2 vw_teacher_workload ─────────────────────────────────────────
-- Per-teacher period count and subjects per term
CREATE OR REPLACE VIEW vw_teacher_workload AS
SELECT
    te.id                                                 AS teacher_id,
    fn_user_full_name(te.user_id)                         AS teacher_name,
    u.email,
    u.phone,
    d.name                                                AS department,
    t.name                                                AS term,
    ay.name                                               AS academic_year,
    COUNT(DISTINCT tt.id)                                 AS total_periods_per_week,
    COUNT(DISTINCT tt.subject_id)                         AS subjects_count,
    COUNT(DISTINCT tt.section_id)                         AS sections_count,
    GROUP_CONCAT(DISTINCT sub.name ORDER BY sub.name SEPARATOR ', ') AS subjects
FROM teachers te
JOIN users u              ON u.id   = te.user_id
LEFT JOIN departments d   ON d.id   = te.department_id
JOIN timetables tt        ON tt.teacher_id = te.id
JOIN terms t              ON t.id   = tt.term_id
JOIN academic_years ay    ON ay.id  = (SELECT academic_year_id FROM terms WHERE id = tt.term_id)
JOIN subjects sub         ON sub.id = tt.subject_id
GROUP BY te.id, t.id;

-- ─── V4.3 vw_section_overview ─────────────────────────────────────────
-- Section summary with student count, capacity, and class teacher
CREATE OR REPLACE VIEW vw_section_overview AS
SELECT
    sec.id                                                AS section_id,
    g.name                                                AS grade,
    el.name                                               AS education_level,
    sec.name                                              AS section,
    sec.room,
    sec.capacity,
    fn_count_students_in_section(sec.id)                  AS enrolled_students,
    fn_section_capacity_available(sec.id)                 AS seats_available,
    c.name                                                AS campus
FROM sections sec
JOIN grades g              ON g.id  = sec.grade_id
JOIN education_levels el   ON el.id = g.education_level_id
JOIN campuses c            ON c.id  = g.campus_id
ORDER BY el.sort_order, g.sort_order, sec.name;

-- ─── V4.4 vw_homework_pending ─────────────────────────────────────────
-- Homework assignments past due date with submission count
CREATE OR REPLACE VIEW vw_homework_pending AS
SELECT
    hw.id                                                 AS homework_id,
    hw.title,
    sub.name                                              AS subject,
    sec.name                                              AS section,
    g.name                                                AS grade,
    fn_user_full_name(te.user_id)                         AS teacher_name,
    hw.due_date,
    hw.max_marks,
    DATEDIFF(CURDATE(), hw.due_date)                      AS days_overdue,
    COUNT(hws.id)                                         AS submissions_received,
    fn_count_students_in_section(sec.id)                  AS total_students,
    fn_count_students_in_section(sec.id) - COUNT(hws.id) AS pending_submissions
FROM homework hw
JOIN timetables tt        ON tt.id  = hw.timetable_id
JOIN subjects sub         ON sub.id = tt.subject_id
JOIN sections sec         ON sec.id = tt.section_id
JOIN grades g             ON g.id   = sec.grade_id
JOIN teachers te          ON te.id  = hw.teacher_id
LEFT JOIN homework_submissions hws ON hws.homework_id = hw.id
WHERE hw.due_date < CURDATE()
GROUP BY hw.id
HAVING pending_submissions > 0
ORDER BY hw.due_date;

-- ══════════════════════════════════════════════════════════════════════
-- § 5 · EXAMS & RESULTS VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V5.1 vw_exam_schedule_full ───────────────────────────────────────
-- Full exam schedule with section, subject, invigilator, room
CREATE OR REPLACE VIEW vw_exam_schedule_full AS
SELECT
    es.id                                                 AS schedule_id,
    e.name                                                AS exam_name,
    et.name                                               AS exam_type,
    t.name                                                AS term,
    sub.name                                              AS subject,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    es.exam_date,
    es.start_time,
    es.end_time,
    es.room,
    es.max_marks,
    es.pass_marks,
    e.is_published,
    fn_user_full_name(e.published_by)                     AS published_by,
    e.published_at,
    fn_user_full_name(es.created_by)                      AS created_by_name
FROM exam_schedules es
JOIN exams e       ON e.id   = es.exam_id
JOIN exam_types et ON et.id  = e.exam_type_id
JOIN terms t       ON t.id   = e.term_id
JOIN subjects sub  ON sub.id = es.subject_id
JOIN sections sec  ON sec.id = es.section_id
JOIN grades g      ON g.id   = sec.grade_id
JOIN campuses c    ON c.id   = g.campus_id
ORDER BY es.exam_date, es.start_time;

-- ─── V5.2 vw_exam_results_full ────────────────────────────────────────
-- Full exam results with grade label and rank
CREATE OR REPLACE VIEW vw_exam_results_full AS
SELECT
    er.id                                                 AS result_id,
    e.name                                                AS exam_name,
    et.name                                               AS exam_type,
    sec.name                                              AS section,
    g.name                                                AS grade,
    sub.name                                              AS subject,
    er.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    er.marks_obtained,
    es.max_marks,
    ROUND((er.marks_obtained / es.max_marks) * 100, 2)   AS percentage,
    er.grade                                              AS grade_label,
    er.gpa_value,
    er.is_absent,
    es.pass_marks,
    CASE WHEN er.marks_obtained >= es.pass_marks THEN 'PASS' ELSE 'FAIL' END AS result_status,
    fn_student_rank_in_section(er.student_id, e.id, sec.id) AS rank_in_section,
    fn_user_full_name(er.entered_by)                      AS entered_by_name,
    er.created_at                                         AS entered_at,
    fn_user_full_name(er.updated_by)                      AS last_updated_by,
    er.updated_at
FROM exam_results er
JOIN exam_schedules es ON es.id = er.exam_schedule_id
JOIN exams e           ON e.id  = es.exam_id
JOIN exam_types et     ON et.id = e.exam_type_id
JOIN subjects sub      ON sub.id = es.subject_id
JOIN sections sec      ON sec.id = es.section_id
JOIN grades g          ON g.id   = sec.grade_id
JOIN students s        ON s.id   = er.student_id
WHERE er.is_absent = 0;

-- ─── V5.3 vw_student_report_card ─────────────────────────────────────
-- Student report card summary per term
CREATE OR REPLACE VIEW vw_student_report_card AS
SELECT
    rc.id                                                 AS report_card_id,
    rc.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    t.name                                                AS term,
    ay.name                                               AS academic_year,
    c.name                                                AS campus,
    rc.total_marks,
    rc.obtained_marks,
    rc.percentage,
    rc.gpa,
    rc.overall_grade,
    rc.rank_in_class,
    rc.attendance_pct,
    rc.remarks,
    fn_user_full_name(rc.created_by)                      AS prepared_by,
    fn_user_full_name(rc.published_by)                    AS published_by_name,
    rc.published_at
FROM report_cards rc
JOIN students s        ON s.id   = rc.student_id
JOIN sections sec      ON sec.id = rc.section_id
JOIN grades g          ON g.id   = sec.grade_id
JOIN terms t           ON t.id   = rc.term_id
JOIN academic_years ay ON ay.id  = t.academic_year_id
JOIN campuses c        ON c.id   = g.campus_id
ORDER BY rc.rank_in_class;

-- ─── V5.4 vw_exam_subject_analysis ───────────────────────────────────
-- Per-subject analysis: average, highest, lowest, pass rate
CREATE OR REPLACE VIEW vw_exam_subject_analysis AS
SELECT
    es.id                                                 AS schedule_id,
    e.name                                                AS exam_name,
    sub.name                                              AS subject,
    sec.name                                              AS section,
    g.name                                                AS grade,
    t.name                                                AS term,
    COUNT(er.id)                                          AS students_appeared,
    ROUND(AVG(er.marks_obtained), 2)                      AS average_marks,
    MAX(er.marks_obtained)                                AS highest_marks,
    MIN(er.marks_obtained)                                AS lowest_marks,
    es.max_marks,
    es.pass_marks,
    fn_section_pass_rate(es.id)                           AS pass_rate_pct,
    ROUND(AVG(er.marks_obtained) / es.max_marks * 100, 2) AS class_average_pct
FROM exam_schedules es
JOIN exams e       ON e.id   = es.exam_id
JOIN terms t       ON t.id   = e.term_id
JOIN subjects sub  ON sub.id = es.subject_id
JOIN sections sec  ON sec.id = es.section_id
JOIN grades g      ON g.id   = sec.grade_id
LEFT JOIN exam_results er ON er.exam_schedule_id = es.id AND er.is_absent = 0
GROUP BY es.id;

-- ─── V5.5 vw_quiz_results ─────────────────────────────────────────────
-- Online quiz attempt results with graded status
CREATE OR REPLACE VIEW vw_quiz_results AS
SELECT
    qa.id                                                 AS attempt_id,
    q.title                                               AS quiz_title,
    sub.name                                              AS subject,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    qa.started_at,
    qa.submitted_at,
    TIMESTAMPDIFF(MINUTE, qa.started_at, qa.submitted_at) AS duration_taken_mins,
    q.duration_mins                                       AS allowed_duration_mins,
    qa.score,
    q.total_marks,
    q.pass_marks,
    ROUND(qa.score / q.total_marks * 100, 2)             AS percentage,
    CASE WHEN qa.score >= q.pass_marks THEN 'PASS' ELSE 'FAIL' END AS result_status,
    qa.is_graded,
    fn_user_full_name(qa.graded_by)                       AS graded_by_name
FROM quiz_attempts qa
JOIN quizzes q     ON q.id   = qa.quiz_id
JOIN subjects sub  ON sub.id = q.subject_id
JOIN students s    ON s.id   = qa.student_id
WHERE qa.submitted_at IS NOT NULL;

-- ─── V5.6 vw_section_top_performers ─────────────────────────────────
-- Top 10 students per section in published exams (current term)
CREATE OR REPLACE VIEW vw_section_top_performers AS
SELECT
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    e.name                                                AS exam_name,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    fn_student_total_marks(s.id, e.id)                    AS total_marks,
    fn_student_exam_percentage(s.id, e.id)                AS percentage,
    fn_student_rank_in_section(s.id, e.id, sec.id)        AS rank_in_section
FROM students s
JOIN sections sec   ON sec.id = s.section_id
JOIN grades g       ON g.id   = sec.grade_id
JOIN campuses c     ON c.id   = g.campus_id
JOIN exams e        ON e.term_id = fn_current_term(c.id) AND e.is_published = 1
WHERE s.status = 'active'
  AND s.deleted_at IS NULL
ORDER BY sec.id, fn_student_total_marks(s.id, e.id) DESC;

-- ══════════════════════════════════════════════════════════════════════
-- § 6 · FINANCE VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V6.1 vw_invoices_full ────────────────────────────────────────────
-- Full invoice listing with student, balance, status
CREATE OR REPLACE VIEW vw_invoices_full AS
SELECT
    i.id                                                  AS invoice_id,
    i.invoice_number,
    i.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    ay.name                                               AS academic_year,
    t.name                                                AS term,
    i.issue_date,
    i.due_date,
    i.total_amount,
    i.discount_amount,
    i.net_amount,
    i.paid_amount,
    fn_invoice_balance(i.id)                              AS balance_due,
    fn_calculate_late_fee(i.id)                           AS late_fee_accrued,
    i.status,
    DATEDIFF(CURDATE(), i.due_date)                       AS days_overdue,
    fn_user_full_name(i.created_by)                       AS created_by_name,
    i.created_at,
    fn_user_full_name(i.cancelled_by)                     AS cancelled_by_name,
    i.cancelled_at
FROM invoices i
JOIN students s        ON s.id   = i.student_id
JOIN users u           ON u.id   = s.user_id
JOIN campuses c        ON c.id   = u.campus_id
JOIN academic_years ay ON ay.id  = i.academic_year_id
LEFT JOIN terms t      ON t.id   = i.term_id
LEFT JOIN sections sec ON sec.id = s.section_id
LEFT JOIN grades g     ON g.id   = sec.grade_id
WHERE i.deleted_at IS NULL;

-- ─── V6.2 vw_payments_full ────────────────────────────────────────────
-- All payments with invoice, student and receiver details
CREATE OR REPLACE VIEW vw_payments_full AS
SELECT
    p.id                                                  AS payment_id,
    i.invoice_number,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    c.name                                                AS campus,
    pm.name                                               AS payment_method,
    p.amount,
    p.transaction_ref,
    p.payment_date,
    fn_user_full_name(p.received_by)                      AS received_by_name,
    p.notes,
    p.voided_at,
    fn_user_full_name(p.voided_by)                        AS voided_by_name,
    p.created_at
FROM payments p
JOIN invoices i       ON i.id   = p.invoice_id
JOIN students s       ON s.id   = i.student_id
JOIN users u          ON u.id   = s.user_id
JOIN campuses c       ON c.id   = u.campus_id
JOIN payment_methods pm ON pm.id = p.payment_method_id
WHERE p.voided_at IS NULL;

-- ─── V6.3 vw_fee_collection_summary ──────────────────────────────────
-- Monthly fee collection summary per campus
CREATE OR REPLACE VIEW vw_fee_collection_summary AS
SELECT
    c.id                                                  AS campus_id,
    c.name                                                AS campus_name,
    YEAR(p.payment_date)                                  AS year,
    MONTH(p.payment_date)                                 AS month,
    MONTHNAME(p.payment_date)                             AS month_name,
    pm.name                                               AS payment_method,
    COUNT(DISTINCT p.id)                                  AS transactions,
    SUM(p.amount)                                         AS amount_collected
FROM payments p
JOIN invoices i       ON i.id   = p.invoice_id
JOIN students s       ON s.id   = i.student_id
JOIN users u          ON u.id   = s.user_id
JOIN campuses c       ON c.id   = u.campus_id
JOIN payment_methods pm ON pm.id = p.payment_method_id
WHERE p.voided_at IS NULL
GROUP BY c.id, YEAR(p.payment_date), MONTH(p.payment_date), pm.id
ORDER BY c.id, year DESC, month DESC;

-- ─── V6.4 vw_outstanding_fees ─────────────────────────────────────────
-- All students with outstanding balances, sorted highest first
CREATE OR REPLACE VIEW vw_outstanding_fees AS
SELECT
    s.id                                                  AS student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    ay.name                                               AS academic_year,
    fn_student_total_outstanding(s.id)                    AS total_outstanding,
    fn_student_total_paid(s.id, s.academic_year_id)       AS total_paid,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    MAX(i.due_date)                                       AS latest_due_date,
    MAX(DATEDIFF(CURDATE(), i.due_date))                  AS max_days_overdue
FROM students s
JOIN invoices i        ON i.student_id = s.id
JOIN users u           ON u.id  = s.user_id
JOIN campuses c        ON c.id  = u.campus_id
JOIN academic_years ay ON ay.id = i.academic_year_id
LEFT JOIN sections sec ON sec.id = s.section_id
LEFT JOIN grades g     ON g.id   = sec.grade_id
WHERE i.status NOT IN ('paid', 'cancelled')
  AND i.deleted_at IS NULL
  AND s.deleted_at IS NULL
GROUP BY s.id
HAVING total_outstanding > 0
ORDER BY total_outstanding DESC;

-- ─── V6.5 vw_expenses_summary ─────────────────────────────────────────
-- Monthly expense breakdown per campus and category
CREATE OR REPLACE VIEW vw_expenses_summary AS
SELECT
    c.id                                                  AS campus_id,
    c.name                                                AS campus_name,
    ec.name                                               AS category,
    YEAR(e.expense_date)                                  AS year,
    MONTH(e.expense_date)                                 AS month,
    MONTHNAME(e.expense_date)                             AS month_name,
    COUNT(e.id)                                           AS expense_count,
    SUM(e.amount)                                         AS total_amount,
    fn_user_full_name(e.approved_by)                      AS approved_by_name
FROM expenses e
JOIN campuses c           ON c.id  = e.campus_id
JOIN expense_categories ec ON ec.id = e.expense_category_id
WHERE e.approved_by IS NOT NULL
GROUP BY c.id, ec.id, YEAR(e.expense_date), MONTH(e.expense_date)
ORDER BY c.id, year DESC, month DESC, total_amount DESC;

-- ─── V6.6 vw_scholarship_summary ─────────────────────────────────────
-- Scholarship allocations per student and sponsor
CREATE OR REPLACE VIEW vw_scholarship_summary AS
SELECT
    ss.id                                                 AS assignment_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    sc.name                                               AS scholarship_name,
    sc.type                                               AS scholarship_type,
    sc.sponsor_name,
    sc.discount_type,
    sc.discount_value,
    fn_student_scholarship_discount(s.id, ss.academic_year_id) AS estimated_discount,
    ay.name                                               AS academic_year,
    fn_user_full_name(ss.approved_by)                     AS approved_by_name,
    ss.approved_at
FROM student_scholarships ss
JOIN students s        ON s.id   = ss.student_id
JOIN scholarships sc   ON sc.id  = ss.scholarship_id
JOIN academic_years ay ON ay.id  = ss.academic_year_id
LEFT JOIN sections sec ON sec.id = s.section_id;

-- ══════════════════════════════════════════════════════════════════════
-- § 7 · PAYROLL & HR VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V7.1 vw_payslips_full ────────────────────────────────────────────
-- Full payslip detail with net salary and payment status
CREATE OR REPLACE VIEW vw_payslips_full AS
SELECT
    ps.id                                                 AS payslip_id,
    pr.month,
    pr.year,
    fn_user_full_name(ps.user_id)                         AS employee_name,
    fn_user_role_slug(ps.user_id)                         AS role,
    u.email,
    d.name                                                AS department,
    ps.gross_salary,
    ps.total_deductions,
    ps.net_salary,
    pm.name                                               AS payment_method,
    ps.payment_date,
    ps.transaction_ref,
    pr.status                                             AS payroll_status,
    fn_user_full_name(pr.run_by)                          AS payroll_run_by,
    fn_user_full_name(pr.approved_by)                     AS approved_by_name,
    pr.approved_at,
    c.name                                                AS campus
FROM payslips ps
JOIN payroll_runs pr   ON pr.id  = ps.payroll_run_id
JOIN users u           ON u.id   = ps.user_id
JOIN campuses c        ON c.id   = pr.campus_id
LEFT JOIN teachers te  ON te.user_id = ps.user_id
LEFT JOIN staff st     ON st.user_id = ps.user_id
LEFT JOIN departments d ON d.id = COALESCE(te.department_id, st.department_id)
LEFT JOIN payment_methods pm ON pm.id = ps.payment_method_id
ORDER BY pr.year DESC, pr.month DESC;

-- ─── V7.2 vw_leave_requests_full ─────────────────────────────────────
-- All leave requests with approver and days info
CREATE OR REPLACE VIEW vw_leave_requests_full AS
SELECT
    lr.id                                                 AS request_id,
    fn_user_full_name(lr.user_id)                         AS employee_name,
    fn_user_role_slug(lr.user_id)                         AS role,
    lt.name                                               AS leave_type,
    lt.is_paid                                            AS is_paid_leave,
    lr.from_date,
    lr.to_date,
    DATEDIFF(lr.to_date, lr.from_date) + 1               AS days_requested,
    fn_leave_days_remaining(lr.user_id, lr.leave_type_id) AS days_remaining_after,
    lr.reason,
    lr.status,
    fn_user_full_name(lr.approved_by)                     AS approved_by_name,
    lr.approved_at,
    lr.created_at,
    fn_user_full_name(lr.updated_by)                      AS last_updated_by
FROM leave_requests lr
JOIN leave_types lt ON lt.id = lr.leave_type_id
ORDER BY lr.created_at DESC;

-- ─── V7.3 vw_staff_appraisals_full ───────────────────────────────────
-- Staff appraisal results with template and criteria scores
CREATE OR REPLACE VIEW vw_staff_appraisals_full AS
SELECT
    sa.id                                                 AS appraisal_id,
    fn_user_full_name(sa.user_id)                         AS employee_name,
    fn_user_role_slug(sa.user_id)                         AS role,
    at2.name                                              AS template_name,
    ay.name                                               AS academic_year,
    sa.total_score,
    fn_user_full_name(sa.appraised_by)                    AS appraised_by_name,
    sa.appraised_at,
    sa.remarks,
    fn_user_full_name(sa.updated_by)                      AS last_updated_by
FROM staff_appraisals sa
JOIN appraisal_templates at2 ON at2.id = sa.template_id
JOIN academic_years ay       ON ay.id  = sa.academic_year_id;

-- ─── V7.4 vw_employee_salary_overview ────────────────────────────────
-- Current salary structure per active employee
CREATE OR REPLACE VIEW vw_employee_salary_overview AS
SELECT
    u.id                                                  AS user_id,
    fn_user_full_name(u.id)                               AS employee_name,
    r.name                                                AS role,
    c.name                                                AS campus,
    ss.name                                               AS salary_structure,
    ss.basic_salary,
    fn_employee_gross_salary(u.id)                        AS gross_salary,
    fn_employee_total_deductions(u.id)                    AS total_deductions,
    fn_employee_net_salary(u.id)                          AS net_salary,
    esa.effective_from,
    esa.effective_to,
    fn_user_full_name(esa.created_by)                     AS assigned_by
FROM employee_salary_assignments esa
JOIN users u            ON u.id   = esa.user_id
JOIN roles r            ON r.id   = u.role_id
JOIN campuses c         ON c.id   = u.campus_id
JOIN salary_structures ss ON ss.id = esa.salary_structure_id
WHERE esa.effective_from <= CURDATE()
  AND (esa.effective_to IS NULL OR esa.effective_to >= CURDATE())
  AND u.is_active = 1
  AND u.deleted_at IS NULL;

-- ══════════════════════════════════════════════════════════════════════
-- § 8 · LIBRARY VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V8.1 vw_books_full ───────────────────────────────────────────────
-- Full book catalog with category, availability and campus
CREATE OR REPLACE VIEW vw_books_full AS
SELECT
    b.id                                                  AS book_id,
    b.title,
    b.isbn,
    b.author,
    b.publisher,
    b.edition,
    b.year,
    bc.name                                               AS category,
    l.name                                                AS language,
    b.total_copies,
    fn_book_available_copies(b.id)                        AS available_copies,
    b.total_copies - fn_book_available_copies(b.id)       AS issued_copies,
    b.location,
    b.is_ebook,
    b.ebook_url,
    c.name                                                AS campus,
    fn_user_full_name(b.created_by)                       AS added_by,
    fn_user_full_name(b.updated_by)                       AS last_updated_by
FROM books b
JOIN campuses c              ON c.id  = b.campus_id
LEFT JOIN book_categories bc ON bc.id = b.category_id
LEFT JOIN languages l        ON l.id  = b.language_id;

-- ─── V8.2 vw_book_issues_active ───────────────────────────────────────
-- All currently borrowed books with due dates and overdue flags
CREATE OR REPLACE VIEW vw_book_issues_active AS
SELECT
    bi.id                                                 AS issue_id,
    b.title                                               AS book_title,
    b.isbn,
    fn_user_full_name(bi.user_id)                         AS borrower_name,
    fn_user_role_slug(bi.user_id)                         AS borrower_role,
    bi.issued_date,
    bi.due_date,
    DATEDIFF(CURDATE(), bi.due_date)                      AS days_overdue,
    fn_book_overdue_fine(bi.id)                           AS overdue_fine,
    bi.fine_paid,
    fn_user_full_name(bi.issued_by)                       AS issued_by_name
FROM book_issues bi
JOIN books b ON b.id = bi.book_id
WHERE bi.returned_date IS NULL
ORDER BY bi.due_date ASC;

-- ─── V8.3 vw_library_overdue_report ──────────────────────────────────
-- Overdue books with escalating fine and borrower contact
CREATE OR REPLACE VIEW vw_library_overdue_report AS
SELECT
    bi.id                                                 AS issue_id,
    b.title                                               AS book_title,
    fn_user_full_name(bi.user_id)                         AS borrower_name,
    u.email                                               AS borrower_email,
    u.phone                                               AS borrower_phone,
    fn_user_role_slug(bi.user_id)                         AS borrower_role,
    bi.issued_date,
    bi.due_date,
    DATEDIFF(CURDATE(), bi.due_date)                      AS days_overdue,
    fn_book_overdue_fine(bi.id)                           AS fine_amount,
    bi.fine_paid
FROM book_issues bi
JOIN books b ON b.id = bi.book_id
JOIN users u ON u.id = bi.user_id
WHERE bi.returned_date IS NULL
  AND bi.due_date < CURDATE()
ORDER BY days_overdue DESC;

-- ══════════════════════════════════════════════════════════════════════
-- § 9 · TRANSPORT & HOSTEL VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V9.1 vw_transport_roster ─────────────────────────────────────────
-- Students assigned to each bus route with their stop
CREATE OR REPLACE VIEW vw_transport_roster AS
SELECT
    r.name                                                AS route_name,
    v.registration_no                                     AS vehicle,
    fn_user_full_name(ra.driver_id)                       AS driver_name,
    rs.stop_name,
    rs.arrival_time,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    st2.pickup_drop,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    ay.name                                               AS academic_year
FROM student_transport st2
JOIN route_stops rs        ON rs.id  = st2.route_stop_id
JOIN routes r              ON r.id   = rs.route_id
JOIN students s            ON s.id   = st2.student_id
JOIN academic_years ay     ON ay.id  = st2.academic_year_id
LEFT JOIN sections sec     ON sec.id = s.section_id
LEFT JOIN grades g         ON g.id   = sec.grade_id
LEFT JOIN route_assignments ra ON ra.route_id = r.id AND ra.academic_year_id = st2.academic_year_id
LEFT JOIN vehicles v       ON v.id   = ra.vehicle_id
WHERE ay.is_current = 1
ORDER BY r.name, rs.order_no;

-- ─── V9.2 vw_hostel_occupancy ─────────────────────────────────────────
-- Room occupancy rates per hostel
CREATE OR REPLACE VIEW vw_hostel_occupancy AS
SELECT
    h.id                                                  AS hostel_id,
    h.name                                                AS hostel_name,
    h.type,
    c.name                                                AS campus,
    fn_user_full_name(h.warden_id)                        AS warden_name,
    COUNT(DISTINCT hr.id)                                 AS total_rooms,
    SUM(hr.capacity)                                      AS total_beds,
    COUNT(DISTINCT CASE WHEN ha.status = 'active' THEN ha.id END) AS occupied_beds,
    SUM(hr.capacity) - COUNT(DISTINCT CASE WHEN ha.status = 'active' THEN ha.id END) AS available_beds,
    ROUND(COUNT(DISTINCT CASE WHEN ha.status = 'active' THEN ha.id END)
          / NULLIF(SUM(hr.capacity), 0) * 100, 2)        AS occupancy_pct
FROM hostels h
JOIN campuses c         ON c.id  = h.campus_id
JOIN hostel_rooms hr    ON hr.hostel_id = h.id
LEFT JOIN hostel_allocations ha ON ha.room_id = hr.id
    AND ha.status = 'active'
    AND ha.academic_year_id = (SELECT id FROM academic_years WHERE campus_id = c.id AND is_current = 1 LIMIT 1)
GROUP BY h.id;

-- ─── V9.3 vw_hostel_student_list ─────────────────────────────────────
-- Students currently allocated in hostels
CREATE OR REPLACE VIEW vw_hostel_student_list AS
SELECT
    h.name                                                AS hostel,
    hr.room_number,
    ha.bed_number,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    ha.check_in,
    ha.status,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    fn_user_full_name(ha.created_by)                      AS allocated_by
FROM hostel_allocations ha
JOIN students s       ON s.id  = ha.student_id
JOIN hostel_rooms hr  ON hr.id = ha.room_id
JOIN hostels h        ON h.id  = hr.hostel_id
LEFT JOIN sections sec ON sec.id = s.section_id
LEFT JOIN grades g    ON g.id   = sec.grade_id
WHERE ha.status = 'active'
ORDER BY h.name, hr.room_number, ha.bed_number;

-- ══════════════════════════════════════════════════════════════════════
-- § 10 · HEALTH & DISCIPLINE VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V10.1 vw_clinic_visits_full ──────────────────────────────────────
-- All clinic visit records with student info
CREATE OR REPLACE VIEW vw_clinic_visits_full AS
SELECT
    cv.id                                                 AS visit_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    cv.visit_date,
    cv.complaint,
    cv.diagnosis,
    cv.treatment,
    cv.attended_by,
    cv.referred,
    cv.referral_to,
    fn_student_guardian_phone(s.id)                       AS guardian_phone,
    fn_user_full_name(cv.created_by)                      AS recorded_by
FROM clinic_visits cv
JOIN students s       ON s.id  = cv.student_id
JOIN users u          ON u.id  = s.user_id
JOIN campuses c       ON c.id  = u.campus_id
LEFT JOIN sections sec ON sec.id = s.section_id
LEFT JOIN grades g    ON g.id   = sec.grade_id
ORDER BY cv.visit_date DESC;

-- ─── V10.2 vw_discipline_records_full ────────────────────────────────
-- All discipline incidents with severity, student, and reporter
CREATE OR REPLACE VIEW vw_discipline_records_full AS
SELECT
    dr.id                                                 AS record_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    c.name                                                AS campus,
    dc.name                                               AS violation_category,
    dc.severity,
    dr.description,
    dr.action_taken,
    dr.incident_date,
    dr.parent_notified,
    fn_user_full_name(dr.reported_by)                     AS reported_by_name,
    fn_user_full_name(dr.updated_by)                      AS last_updated_by,
    dr.created_at
FROM discipline_records dr
JOIN students s            ON s.id   = dr.student_id
JOIN discipline_categories dc ON dc.id = dr.category_id
JOIN users u               ON u.id   = s.user_id
JOIN campuses c            ON c.id   = u.campus_id
LEFT JOIN sections sec     ON sec.id = s.section_id
LEFT JOIN grades g         ON g.id   = sec.grade_id
ORDER BY dr.incident_date DESC;

-- ─── V10.3 vw_health_summary ──────────────────────────────────────────
-- Student health record overview
CREATE OR REPLACE VIEW vw_health_summary AS
SELECT
    hr.student_id,
    fn_user_full_name(s.user_id)                          AS student_name,
    s.admission_number,
    sec.name                                              AS section,
    g.name                                                AS grade,
    hr.blood_group,
    hr.allergies,
    hr.chronic_conditions,
    hr.doctor_name,
    hr.doctor_phone,
    hr.insurance_info,
    COUNT(cv.id)                                          AS total_clinic_visits,
    COUNT(imm.id)                                         AS total_immunizations,
    MAX(cv.visit_date)                                    AS last_clinic_visit,
    fn_user_full_name(hr.updated_by)                      AS last_updated_by,
    hr.updated_at
FROM health_records hr
JOIN students s        ON s.id   = hr.student_id
LEFT JOIN sections sec ON sec.id = s.section_id
LEFT JOIN grades g     ON g.id   = sec.grade_id
LEFT JOIN clinic_visits cv  ON cv.student_id  = s.id
LEFT JOIN immunizations imm ON imm.student_id = s.id
GROUP BY hr.student_id;

-- ══════════════════════════════════════════════════════════════════════
-- § 11 · COMMUNICATION VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V11.1 vw_announcements_active ───────────────────────────────────
-- Active (non-expired) announcements with creator info
CREATE OR REPLACE VIEW vw_announcements_active AS
SELECT
    a.id                                                  AS announcement_id,
    a.title,
    a.body,
    a.audience,
    a.is_emergency,
    a.published_at,
    a.expires_at,
    c.name                                                AS campus_name,
    fn_user_full_name(a.created_by)                       AS created_by_name,
    fn_user_full_name(a.updated_by)                       AS last_updated_by,
    a.updated_at
FROM announcements a
JOIN campuses c ON c.id = a.campus_id
WHERE a.published_at <= NOW()
  AND (a.expires_at IS NULL OR a.expires_at > NOW())
ORDER BY a.is_emergency DESC, a.published_at DESC;

-- ─── V11.2 vw_messages_inbox ──────────────────────────────────────────
-- Inbox view: messages received by a user (unread first)
CREATE OR REPLACE VIEW vw_messages_inbox AS
SELECT
    m.id                                                  AS message_id,
    m.recipient_id,
    fn_user_full_name(m.sender_id)                        AS sender_name,
    fn_user_role_slug(m.sender_id)                        AS sender_role,
    m.subject,
    LEFT(m.body, 200)                                     AS body_preview,
    m.is_read,
    m.read_at,
    m.parent_id,
    m.created_at
FROM messages m
ORDER BY m.is_read ASC, m.created_at DESC;

-- ─── V11.3 vw_notifications_unread ───────────────────────────────────
-- Unread notifications per user
CREATE OR REPLACE VIEW vw_notifications_unread AS
SELECT
    n.id                                                  AS notification_id,
    n.user_id,
    fn_user_full_name(n.user_id)                          AS user_name,
    nc.name                                               AS channel,
    n.title,
    n.body,
    n.reference_type,
    n.reference_id,
    n.sent_at,
    n.created_at,
    fn_user_full_name(n.created_by)                       AS sent_by
FROM notifications n
JOIN notification_channels nc ON nc.id = n.channel_id
WHERE n.is_read = 0
ORDER BY n.created_at DESC;

-- ══════════════════════════════════════════════════════════════════════
-- § 12 · DASHBOARD / KPI VIEWS
-- ══════════════════════════════════════════════════════════════════════

-- ─── V12.1 vw_campus_kpi_snapshot ────────────────────────────────────
-- One-row summary of key metrics per campus for the current academic year
CREATE OR REPLACE VIEW vw_campus_kpi_snapshot AS
SELECT
    c.id                                                  AS campus_id,
    c.name                                                AS campus_name,
    ay.name                                               AS academic_year,
    (SELECT COUNT(*) FROM students s
     JOIN users u ON u.id = s.user_id
     WHERE u.campus_id = c.id AND s.status = 'active'
       AND s.deleted_at IS NULL)                          AS active_students,
    (SELECT COUNT(*) FROM users u
     JOIN roles r ON r.id = u.role_id
     WHERE u.campus_id = c.id AND r.slug = 'teacher'
       AND u.is_active = 1 AND u.deleted_at IS NULL)      AS active_teachers,
    (SELECT COUNT(*) FROM users u
     JOIN roles r ON r.id = u.role_id
     WHERE u.campus_id = c.id AND r.slug = 'staff'
       AND u.is_active = 1 AND u.deleted_at IS NULL)      AS active_staff,
    (SELECT COUNT(*) FROM sections sec
     JOIN grades g ON g.id = sec.grade_id
     WHERE g.campus_id = c.id)                            AS total_sections,
    fn_campus_fee_collected(c.id, ay.id)                  AS fees_collected_ytd,
    fn_campus_total_expected(c.id, ay.id)                 AS fees_expected_ytd,
    ROUND(fn_campus_fee_collected(c.id, ay.id)
          / NULLIF(fn_campus_total_expected(c.id, ay.id),0) * 100, 2) AS collection_rate_pct,
    (SELECT COUNT(*) FROM invoices i
     JOIN students s ON s.id = i.student_id
     JOIN users u ON u.id = s.user_id
     WHERE u.campus_id = c.id AND i.status = 'overdue')  AS overdue_invoices,
    (SELECT COUNT(*) FROM book_issues bi
     JOIN books b ON b.id = bi.book_id
     WHERE b.campus_id = c.id AND bi.returned_date IS NULL
       AND bi.due_date < CURDATE())                       AS overdue_library_books
FROM campuses c
JOIN academic_years ay ON ay.campus_id = c.id AND ay.is_current = 1
WHERE c.is_active = 1;

-- ─── V12.2 vw_audit_trail ─────────────────────────────────────────────
-- Human-readable audit trail with actor names
CREATE OR REPLACE VIEW vw_audit_trail AS
SELECT
    al.id                                                 AS log_id,
    al.created_at                                         AS event_time,
    fn_user_full_name(al.user_id)                         AS actor_name,
    fn_user_role_slug(al.user_id)                         AS actor_role,
    al.campus_id,
    al.action,
    al.module,
    al.table_name,
    al.record_id,
    al.old_values,
    al.new_values,
    al.ip_address,
    al.http_method,
    al.endpoint,
    al.status,
    al.duration_ms,
    al.session_id
FROM audit_logs al
ORDER BY al.created_at DESC;

-- ─── V12.3 vw_grade_performance_summary ──────────────────────────────
-- Grade-level performance overview for the current term
CREATE OR REPLACE VIEW vw_grade_performance_summary AS
SELECT
    g.id                                                  AS grade_id,
    g.name                                                AS grade_name,
    el.name                                               AS education_level,
    c.name                                                AS campus,
    t.name                                                AS term,
    COUNT(DISTINCT s.id)                                  AS total_students,
    ROUND(AVG(fn_student_exam_percentage(s.id,
        (SELECT e.id FROM exams e WHERE e.term_id = t.id AND e.is_published=1 LIMIT 1))), 2)
                                                          AS avg_exam_pct,
    ROUND(AVG(fn_student_attendance_percentage(s.id, t.id)), 2)
                                                          AS avg_attendance_pct
FROM grades g
JOIN campuses c          ON c.id  = g.campus_id
JOIN education_levels el ON el.id = g.education_level_id
JOIN sections sec        ON sec.grade_id = g.id
JOIN students s          ON s.section_id = sec.id AND s.status = 'active'
JOIN terms t             ON t.is_current = 1
    AND t.academic_year_id = fn_current_academic_year(c.id)
GROUP BY g.id, t.id;

-- ─── V12.4 vw_system_activity_today ──────────────────────────────────
-- All system actions taken today for monitoring dashboard
CREATE OR REPLACE VIEW vw_system_activity_today AS
SELECT
    al.id                                                 AS log_id,
    al.created_at,
    fn_user_full_name(al.user_id)                         AS actor,
    fn_user_role_slug(al.user_id)                         AS role,
    al.action,
    al.module,
    al.table_name,
    al.record_id,
    al.ip_address,
    al.status,
    al.duration_ms
FROM audit_logs al
WHERE DATE(al.created_at) = CURDATE()
ORDER BY al.created_at DESC;

-- ══════════════════════════════════════════════════════════════════════
SET FOREIGN_KEY_CHECKS = 1;
-- ══════════════════════════════════════════════════════════════════════
-- END OF FUNCTIONS & VIEWS
-- ─────────────────────────────────────────────────────────────────────
-- FUNCTIONS  (45 total)
--   Auth & Session     : fn_user_full_name, fn_user_role_slug,
--                        fn_user_has_permission, fn_is_session_valid,
--                        fn_count_failed_logins, fn_is_account_locked
--   Students           : fn_student_full_name, fn_student_admission_number,
--                        fn_student_current_section, fn_student_age,
--                        fn_count_students_in_section,
--                        fn_student_guardian_name, fn_student_guardian_phone
--   Attendance         : fn_student_attendance_count,
--                        fn_student_attendance_percentage,
--                        fn_section_attendance_rate,
--                        fn_staff_attendance_hours,
--                        fn_consecutive_absences
--   Academic           : fn_current_academic_year, fn_current_term,
--                        fn_section_capacity_available,
--                        fn_subject_teacher_name,
--                        fn_teacher_weekly_periods
--   Exams & Results    : fn_student_subject_score,
--                        fn_student_total_marks,
--                        fn_student_exam_percentage,
--                        fn_get_grade_label,
--                        fn_student_rank_in_section,
--                        fn_section_pass_rate
--   Finance            : fn_invoice_balance, fn_student_total_outstanding,
--                        fn_student_total_paid, fn_calculate_late_fee,
--                        fn_campus_fee_collected, fn_campus_total_expected,
--                        fn_generate_invoice_number,
--                        fn_student_scholarship_discount
--   Payroll            : fn_employee_gross_salary,
--                        fn_employee_total_deductions,
--                        fn_employee_net_salary,
--                        fn_leave_days_remaining
--   Library            : fn_book_available_copies, fn_book_overdue_fine,
--                        fn_user_books_currently_borrowed,
--                        fn_can_borrow_book
--
-- VIEWS  (50 total)
--   Users & Roles      : vw_users_full, vw_role_permission_matrix,
--                        vw_active_sessions, vw_login_audit
--   Students           : vw_students_full, vw_student_enrollments_current,
--                        vw_student_guardians_full,
--                        vw_student_promotions_history,
--                        vw_alumni_directory
--   Attendance         : vw_attendance_daily, vw_attendance_monthly_summary,
--                        vw_absent_today, vw_staff_attendance_summary,
--                        vw_chronic_absentees
--   Academic           : vw_timetable_full, vw_teacher_workload,
--                        vw_section_overview, vw_homework_pending
--   Exams & Results    : vw_exam_schedule_full, vw_exam_results_full,
--                        vw_student_report_card, vw_exam_subject_analysis,
--                        vw_quiz_results, vw_section_top_performers
--   Finance            : vw_invoices_full, vw_payments_full,
--                        vw_fee_collection_summary, vw_outstanding_fees,
--                        vw_expenses_summary, vw_scholarship_summary
--   Payroll & HR       : vw_payslips_full, vw_leave_requests_full,
--                        vw_staff_appraisals_full,
--                        vw_employee_salary_overview
--   Library            : vw_books_full, vw_book_issues_active,
--                        vw_library_overdue_report
--   Transport & Hostel : vw_transport_roster, vw_hostel_occupancy,
--                        vw_hostel_student_list
--   Health & Discipline: vw_clinic_visits_full, vw_discipline_records_full,
--                        vw_health_summary
--   Communication      : vw_announcements_active, vw_messages_inbox,
--                        vw_notifications_unread
--   Dashboard / KPI    : vw_campus_kpi_snapshot, vw_audit_trail,
--                        vw_grade_performance_summary,
--                        vw_system_activity_today
-- ══════════════════════════════════════════════════════════════════════
