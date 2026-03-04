# School Management System — Development Guide
### Stack: HTML · Tailwind CSS · PHP (MySQLi) · MySQL (sms_db)

> **How to read this document**
> Each development phase lists the **feature**, the **database tables** it reads/writes, the **stored functions** that compute derived values, and the **views** that power the UI queries — all without a single line of application code.

---

## Table of Contents

1. [Foundation — Auth & User Management](#phase-1)
2. [Organisation, Campus & Academic Structure](#phase-2)
3. [Student Information System (SIS)](#phase-3)
4. [Parents & Guardians Portal](#phase-4)
5. [Teachers & Staff Management](#phase-5)
6. [Timetable & Scheduling](#phase-6)
7. [Attendance Management](#phase-7)
8. [Lesson Plans, Homework & Assignments](#phase-8)
9. [Exams, Results & Report Cards](#phase-9)
10. [Online Exams & Quizzes (LMS)](#phase-10)
11. [Fee & Finance Management](#phase-11)
12. [Payroll Management](#phase-12)
13. [Leave Management](#phase-13)
14. [Library Management](#phase-14)
15. [Transport Management](#phase-15)
16. [Hostel / Boarding Management](#phase-16)
17. [Inventory & Asset Management](#phase-17)
18. [Health & Clinic Module](#phase-18)
19. [Discipline Management](#phase-19)
20. [Communication & Notifications](#phase-20)
21. [Events & Calendar](#phase-21)
22. [Clubs & Co-Curricular Activities](#phase-22)
23. [Certificates & Achievements](#phase-23)
24. [Staff Appraisal & Training](#phase-24)
25. [E-Learning / LMS Courses](#phase-25)
26. [University-Specific Features](#phase-26)
27. [Alumni Management](#phase-27)
28. [Analytics & Dashboard (KPI)](#phase-28)
29. [Audit Trail & System Security](#phase-29)
30. [System Settings](#phase-30)

---

<a name="phase-1"></a>
## Phase 1 — Foundation: Auth & User Management

> Build first. Every other module depends on a logged-in user with a verified role and permissions.

### 1.1 Registration & Login

| Step | Feature | Tables Used |
|------|---------|-------------|
| 1 | Create user account | `users`, `roles`, `campuses` |
| 2 | Hash & store password | `users` |
| 3 | Log login attempt | `login_attempts` |
| 4 | Create session on success | `user_sessions` |
| 5 | Store SSO tokens | `user_sso_providers` |
| 6 | Password reset flow | `password_resets` |
| 7 | Upload user documents | `user_documents`, `document_types` |

### 1.2 Auth Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_user_full_name(user_id)` | Returns full name (first + middle + last) | All pages with user display |
| `fn_user_role_slug(user_id)` | Returns role slug for the logged-in user | Session/permission checks |
| `fn_user_has_permission(user_id, perm_slug)` | Returns 1/0 — gate every page/action | Every protected route |
| `fn_is_session_valid(token)` | Validates session token is active & not timed out | Every page load (middleware) |
| `fn_count_failed_logins(email, minutes)` | Count recent failed attempts | Login throttling |
| `fn_is_account_locked(email)` | Returns 1 if account is currently locked | Before processing login |

### 1.3 Auth Views

| View | Purpose | Page |
|------|---------|------|
| `vw_users_full` | Full user profile incl. role, campus, nationality | User list / profile pages |
| `vw_role_permission_matrix` | Which permissions each role holds | Role management UI |
| `vw_active_sessions` | Currently active sessions with idle time | Security / session monitor |
| `vw_login_audit` | All login attempts with status & IP | Admin security log |

### 1.4 Roles & Permissions Setup

| Table | Purpose |
|-------|---------|
| `roles` | 20 seeded roles (Super Admin to Guest) |
| `permissions` | 80+ permission slugs grouped by module |
| `role_permissions` | Many-to-many mapping; also tracks `granted_by` |

---

<a name="phase-2"></a>
## Phase 2 — Organisation, Campus & Academic Structure

> Set up the skeleton that all academic data hangs from before adding any people.

### 2.1 Organisation & Campus Setup

| Feature | Tables Used |
|---------|-------------|
| Create organisation | `organisations`, `countries` |
| Add campuses | `campuses`, `countries` |
| Set campus principal | `campuses` -> `principal_id` -> `users` |
| Configure default language | `organisations` -> `default_lang_id` -> `languages` |

### 2.2 Academic Year & Terms

| Feature | Tables Used |
|---------|-------------|
| Create academic year | `academic_years` |
| Mark current year | `academic_years.is_current` |
| Create terms within a year | `terms` |
| Mark current term | `terms.is_current` |

### 2.3 Departments, Grades & Sections

| Feature | Tables Used |
|---------|-------------|
| Create departments | `departments`, `campuses` |
| Assign department head | `departments` -> `head_id` -> `users` |
| Define education levels | `education_levels` (seeded: Nursery to PhD) |
| Create grades per campus | `grades`, `education_levels` |
| Create sections per grade | `sections`, `grades` |
| Assign subjects to grades | `grade_subjects`, `subjects` |
| Create subjects | `subjects`, `departments` |

### 2.4 Academic Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_current_academic_year(campus_id)` | Returns active academic year ID | Every academic query |
| `fn_current_term(campus_id)` | Returns active term ID | Attendance, exams, timetable |
| `fn_section_capacity_available(section_id)` | Remaining seats in a section | Enrollment pages |
| `fn_subject_teacher_name(subject_id, section_id, term_id)` | Teacher for a subject/section combo | Student timetable view |
| `fn_teacher_weekly_periods(teacher_id, term_id)` | Total teaching slots per week | Workload reports |

### 2.5 Academic Views

| View | Purpose | Page |
|------|---------|------|
| `vw_timetable_full` | Full schedule incl. teacher, period, room | Timetable page |
| `vw_teacher_workload` | Periods/subjects/sections per teacher | HR workload dashboard |
| `vw_section_overview` | Student count, capacity, seats available | Admin section list |

### 2.6 Lookup / Seed Tables (Read-Only Reference)

| Table | Contents |
|-------|----------|
| `countries` | 25 countries with ISO code, phone code, currency |
| `languages` | 10 languages with ISO code |
| `document_types` | 12 types (Passport, Birth Cert, etc.) |
| `education_levels` | Nursery to PhD with sort order |
| `attendance_statuses` | 8 statuses with colour codes |
| `exam_types` | 10 types (Midterm, Final, Quiz, etc.) |
| `payment_methods` | 10 methods (Cash, MoMo, Bank Transfer, etc.) |

---

<a name="phase-3"></a>
## Phase 3 — Student Information System (SIS)

### 3.1 Admission & Profile

| Feature | Tables Used |
|---------|-------------|
| Register new student | `students`, `users` |
| Upload student photo | `students.photo_url` |
| Assign to section & academic year | `students`, `sections`, `academic_years` |
| Generate QR code / assign RFID tag | `students.qr_code`, `students.rfid_tag` |
| Store previous school info | `students.previous_school` |
| Soft-delete / deactivate student | `students.deleted_at`, `students.deleted_by` |

### 3.2 Enrollment & Promotion

| Feature | Tables Used |
|---------|-------------|
| Enroll student in a section/term | `student_enrollments` |
| Promote, transfer, or graduate | `student_promotions` |
| Track promotion history | `student_promotions` |

### 3.3 Student Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_student_full_name(student_id)` | Returns student's full name | All student-facing pages |
| `fn_student_admission_number(student_id)` | Returns admission number | Reports, ID cards |
| `fn_student_current_section(student_id)` | "Grade 5 - Section A" label | Student profile, lists |
| `fn_student_age(student_id)` | Age in years from DOB | Profile, health reports |
| `fn_count_students_in_section(section_id)` | Active count in a section | Section management |
| `fn_student_guardian_name(student_id)` | Primary guardian full name | Notification labels |
| `fn_student_guardian_phone(student_id)` | Primary guardian phone | Attendance, discipline |

### 3.4 Student Views

| View | Purpose | Page |
|------|---------|------|
| `vw_students_full` | Complete roster: name, section, guardian, balance | Student list, search |
| `vw_student_enrollments_current` | Active enrollments this term | Admin enrollment view |
| `vw_student_guardians_full` | Guardian contacts per student | Parent-teacher comms |
| `vw_student_promotions_history` | All promotions & transfers | Student history tab |

---

<a name="phase-4"></a>
## Phase 4 — Parents & Guardians Portal

### 4.1 Parent Account & Linking

| Feature | Tables Used |
|---------|-------------|
| Create parent account | `parents`, `users` |
| Link parent to student | `student_guardians` |
| Set primary guardian & pickup permission | `student_guardians.is_primary`, `can_pickup` |
| Record occupation & income | `parents.occupation`, `annual_income` |

### 4.2 Parent Dashboard Data

| What Parent Sees | View / Function |
|-----------------|-----------------|
| Child's full profile | `vw_students_full` filtered by student_id |
| Child's attendance this term | `fn_student_attendance_percentage(student_id, term_id)` |
| Child's exam results | `vw_exam_results_full` |
| Outstanding fee balance | `fn_student_total_outstanding(student_id)` |
| Messages & announcements | `vw_messages_inbox`, `vw_announcements_active` |
| Transport info | `vw_transport_roster` |
| Discipline records | `vw_discipline_records_full` |
| Health records | `vw_health_summary` |
| Unread notifications | `vw_notifications_unread` |

### 4.3 Guardian View

| View | Purpose | Page |
|------|---------|------|
| `vw_student_guardians_full` | All children linked to a parent account | Parent dashboard home |

---

<a name="phase-5"></a>
## Phase 5 — Teachers & Staff Management

### 5.1 Teacher Profiles

| Feature | Tables Used |
|---------|-------------|
| Create teacher profile | `teachers`, `users` |
| Assign to department | `teachers.department_id` -> `departments` |
| Assign subjects taught | `teacher_subjects` |
| Store qualifications & hire date | `teachers.qualification`, `hire_date` |
| Soft-delete teacher | `teachers.deleted_at`, `deleted_by` |

### 5.2 Non-Teaching Staff

| Feature | Tables Used |
|---------|-------------|
| Create staff profile | `staff`, `users` |
| Assign job title & department | `staff.job_title`, `department_id` |
| Contract type tracking | `staff.contract_type` |

### 5.3 Teacher & Staff Views

| View | Purpose | Page |
|------|---------|------|
| `vw_users_full` (role = teacher/staff) | Staff directory listing | HR staff list |
| `vw_teacher_workload` | Periods, subjects, sections per teacher | Workload management |
| `vw_employee_salary_overview` | Current salary structure per employee | HR payroll preview |
| `vw_staff_appraisals_full` | Appraisal results per staff | HR appraisal history |

---

<a name="phase-6"></a>
## Phase 6 — Timetable & Scheduling

### 6.1 Timetable Setup

| Feature | Tables Used |
|---------|-------------|
| Define time periods | `periods`, `campuses` |
| Assign subject/teacher to section+day+period | `timetables` |
| Prevent double-booking (DB unique key) | `timetables` UNIQUE on (section_id, term_id, period_id, day_of_week) |

### 6.2 Timetable Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_subject_teacher_name(subject_id, section_id, term_id)` | Teacher for a period slot | Student timetable card |
| `fn_teacher_weekly_periods(teacher_id, term_id)` | Teacher's total load | Workload indicator |

### 6.3 Timetable Views

| View | Purpose | Page |
|------|---------|------|
| `vw_timetable_full` | Full grid: day, period, subject, teacher, room | Timetable display (grid UI) |
| `vw_teacher_workload` | Summary per teacher | Admin workload chart |
| `vw_homework_pending` | Overdue homework with submission gap | Teacher homework tracker |

---

<a name="phase-7"></a>
## Phase 7 — Attendance Management

### 7.1 Student Attendance

| Feature | Tables Used |
|---------|-------------|
| Mark daily attendance | `student_attendance`, `attendance_statuses` |
| Mark per-period attendance | `student_attendance`, `periods`, `timetables` |
| Record marking method (manual/biometric/RFID/QR) | `student_attendance.method` |
| Edit attendance record (with audit) | `student_attendance`, `audit_logs` (via trigger) |

### 7.2 Staff Attendance

| Feature | Tables Used |
|---------|-------------|
| Record check-in/check-out | `staff_attendance` |
| Mark status (Present/Absent/Late) | `staff_attendance`, `attendance_statuses` |

### 7.3 Attendance Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_student_attendance_count(student_id, term_id, status_code)` | Count P/A/L per term | Report cards, analytics |
| `fn_student_attendance_percentage(student_id, term_id)` | % attendance this term | Student card, chronic list |
| `fn_section_attendance_rate(section_id, date)` | % present in a section today | Class-level dashboard |
| `fn_staff_attendance_hours(user_id, year, month)` | Total work hours logged | HR monthly summary |
| `fn_consecutive_absences(student_id)` | Days absent in a row up to today | Early-warning alerts |

### 7.4 Attendance Views

| View | Purpose | Page |
|------|---------|------|
| `vw_attendance_daily` | Full daily roll with status colour | Attendance register page |
| `vw_attendance_monthly_summary` | Days present/absent/late per student per month | Monthly report |
| `vw_absent_today` | All absent students today with guardian contact | Quick-call absentee list |
| `vw_staff_attendance_summary` | Monthly staff hours & days present | HR attendance dashboard |
| `vw_chronic_absentees` | Students below 75% attendance this term | At-risk alert panel |

---

<a name="phase-8"></a>
## Phase 8 — Lesson Plans, Homework & Assignments

### 8.1 Lesson Plans

| Feature | Tables Used |
|---------|-------------|
| Create lesson plan (draft) | `lesson_plans`, `timetables`, `teachers`, `terms` |
| Submit for approval | `lesson_plans.status` = submitted |
| Approve lesson plan | `lesson_plans.status` = approved, `approved_by`, `approved_at` |

### 8.2 Homework

| Feature | Tables Used |
|---------|-------------|
| Create homework task | `homework`, `timetables`, `teachers` |
| Student submits homework | `homework_submissions`, `students` |
| Teacher grades submission | `homework_submissions.marks`, `feedback`, `graded_by` |

### 8.3 Homework Views

| View | Purpose | Page |
|------|---------|------|
| `vw_homework_pending` | Overdue tasks with pending submission count | Teacher dashboard widget |

---

<a name="phase-9"></a>
## Phase 9 — Exams, Results & Report Cards

### 9.1 Exam Setup

| Feature | Tables Used |
|---------|-------------|
| Define exam (name, type, term) | `exams`, `exam_types`, `terms` |
| Schedule subject sittings | `exam_schedules`, `subjects`, `sections` |
| Set max/pass marks per schedule | `exam_schedules.max_marks`, `pass_marks` |
| Define grading scale | `grading_scales`, `grading_scale_entries` |
| Publish exam to students | `exams.is_published`, `published_by` |

### 9.2 Results Entry

| Feature | Tables Used |
|---------|-------------|
| Enter marks per student | `exam_results`, `exam_schedules`, `students` |
| Mark student as absent | `exam_results.is_absent` |
| Compute and save grade label | `exam_results.grade`, `gpa_value` |

### 9.3 Report Cards

| Feature | Tables Used |
|---------|-------------|
| Generate report card | `report_cards`, `students`, `terms`, `sections` |
| Store rank, GPA, attendance % | `report_cards.rank_in_class`, `gpa`, `attendance_pct` |
| Publish report card | `report_cards.published_by`, `published_at` |

### 9.4 Exam Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_student_subject_score(student_id, exam_id, subject_id)` | Score for one subject | Result entry pre-fill |
| `fn_student_total_marks(student_id, exam_id)` | Sum of all subjects | Ranking, report card |
| `fn_student_exam_percentage(student_id, exam_id)` | Percentage score | Report card display |
| `fn_get_grade_label(grading_scale_id, score)` | Letter grade (A+, B, etc.) | Auto-grading on entry |
| `fn_student_rank_in_section(student_id, exam_id, section_id)` | Class rank (position) | Report card rank field |
| `fn_section_pass_rate(exam_schedule_id)` | % of students who passed | Subject analysis page |

### 9.5 Exam & Result Views

| View | Purpose | Page |
|------|---------|------|
| `vw_exam_schedule_full` | Full exam timetable with section/room/time | Exam schedule page |
| `vw_exam_results_full` | All results with grade, rank, pass/fail | Results list |
| `vw_student_report_card` | Report card summary per student per term | Report card page |
| `vw_exam_subject_analysis` | Average, highest, lowest, pass rate per subject | Subject analytics |
| `vw_section_top_performers` | Top performers by section (published exams) | Honours board |

---

<a name="phase-10"></a>
## Phase 10 — Online Exams & Quizzes (LMS)

### 10.1 Quiz Setup

| Feature | Tables Used |
|---------|-------------|
| Create quiz | `quizzes`, `subjects`, `teachers` |
| Add questions | `quiz_questions` |
| Add MCQ options | `quiz_options` |
| Set window (start/end datetime) | `quizzes.start_datetime`, `end_datetime` |
| Publish quiz | `quizzes.is_published` |

### 10.2 Student Attempt

| Feature | Tables Used |
|---------|-------------|
| Start attempt | `quiz_attempts`, `students` |
| Save answers | `quiz_answers`, `quiz_options` |
| Submit attempt | `quiz_attempts.submitted_at` |
| Grade attempt | `quiz_attempts.score`, `is_graded`, `graded_by` |

### 10.3 Quiz Views

| View | Purpose | Page |
|------|---------|------|
| `vw_quiz_results` | All attempts with score, duration, pass/fail | Teacher quiz results page |

---

<a name="phase-11"></a>
## Phase 11 — Fee & Finance Management

### 11.1 Fee Structure

| Feature | Tables Used |
|---------|-------------|
| Create fee categories | `fee_categories`, `campuses` |
| Set amounts per grade/year | `fee_structures`, `academic_years`, `grades` |
| Set late fee per day | `fee_structures.late_fee_per_day` |
| Set up scholarships | `scholarships`, `campuses` |
| Assign scholarship to student | `student_scholarships` |

### 11.2 Invoicing & Payments

| Feature | Tables Used |
|---------|-------------|
| Generate invoice | `invoices`, `invoice_line_items` |
| Record payment | `payments`, `payment_methods` |
| Void a payment | `payments.voided_by`, `voided_at` |
| Cancel invoice | `invoices.cancelled_by`, `cancelled_at` |
| Track expenses | `expenses`, `expense_categories` |

### 11.3 Finance Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_invoice_balance(invoice_id)` | Remaining balance on invoice | Invoice detail page |
| `fn_student_total_outstanding(student_id)` | Total unpaid across all invoices | Student profile badge |
| `fn_student_total_paid(student_id, academic_year_id)` | Total paid this year | Finance summary |
| `fn_calculate_late_fee(invoice_id)` | Late fee based on overdue days | Invoice warning row |
| `fn_campus_fee_collected(campus_id, academic_year_id)` | Total collected this year | Finance KPI card |
| `fn_campus_total_expected(campus_id, academic_year_id)` | Total invoiced this year | Collection rate calc |
| `fn_generate_invoice_number(campus_id)` | Next sequential invoice number | Invoice creation |
| `fn_student_scholarship_discount(student_id, academic_year_id)` | Estimated total discount | Invoice discount line |

### 11.4 Finance Views

| View | Purpose | Page |
|------|---------|------|
| `vw_invoices_full` | All invoices with balance, late fee, overdue days | Invoice list |
| `vw_payments_full` | All valid payments with method & receiver | Payment history |
| `vw_fee_collection_summary` | Monthly collection by campus & method | Finance chart |
| `vw_outstanding_fees` | Students with unpaid balances, sorted | Debt recovery list |
| `vw_expenses_summary` | Monthly expenses by category & campus | Expense analytics |
| `vw_scholarship_summary` | All scholarship allocations with discount | Scholarship report |

---

<a name="phase-12"></a>
## Phase 12 — Payroll Management

### 12.1 Salary Structure Setup

| Feature | Tables Used |
|---------|-------------|
| Create salary structure | `salary_structures`, `campuses` |
| Add earnings & deductions | `salary_components` |
| Assign structure to employee | `employee_salary_assignments`, `users` |

### 12.2 Payroll Run & Payslips

| Feature | Tables Used |
|---------|-------------|
| Run monthly payroll | `payroll_runs`, `campuses` |
| Approve payroll | `payroll_runs.approved_by`, `status` |
| Generate payslips | `payslips`, `payroll_runs`, `users` |
| Add line items to payslip | `payslip_line_items`, `salary_components` |

### 12.3 Payroll Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_employee_gross_salary(user_id)` | Basic + all earning components | Payslip gross line |
| `fn_employee_total_deductions(user_id)` | Sum of all deductions | Payslip deductions line |
| `fn_employee_net_salary(user_id)` | Gross minus deductions | Payslip net line |

### 12.4 Payroll Views

| View | Purpose | Page |
|------|---------|------|
| `vw_payslips_full` | All payslips with employee, department, net | Payslip list |
| `vw_employee_salary_overview` | Current salary per active employee | HR salary dashboard |

---

<a name="phase-13"></a>
## Phase 13 — Leave Management

### 13.1 Leave Setup & Requests

| Feature | Tables Used |
|---------|-------------|
| Define leave types (seeded) | `leave_types`, `campuses` |
| Submit leave request | `leave_requests`, `users` |
| Approve / reject leave | `leave_requests.status`, `approved_by` |
| Attach supporting doc | `leave_requests.attachment_url` |

### 13.2 Leave Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_leave_days_remaining(user_id, leave_type_id)` | Remaining leave days this year | Leave request form |

### 13.3 Leave Views

| View | Purpose | Page |
|------|---------|------|
| `vw_leave_requests_full` | All requests with days requested, approver | Leave management list |

---

<a name="phase-14"></a>
## Phase 14 — Library Management

### 14.1 Book Catalogue

| Feature | Tables Used |
|---------|-------------|
| Add books (physical & e-book) | `books`, `book_categories`, `campuses` |
| Categorise books | `book_categories` (hierarchical) |
| Track copies per book | `books.total_copies`, `available` |

### 14.2 Issue & Return

| Feature | Tables Used |
|---------|-------------|
| Issue book to user | `book_issues`, `books`, `users` |
| Return book | `book_issues.returned_date`, `returned_to` |
| Track fine paid | `book_issues.fine_amount`, `fine_paid` |

### 14.3 Library Functions

| Function | Purpose | Used On |
|----------|---------|---------|
| `fn_book_available_copies(book_id)` | Real-time available count | Book catalogue card |
| `fn_book_overdue_fine(issue_id)` | Fine for a specific issue | Return desk page |
| `fn_user_books_currently_borrowed(user_id)` | Count of active borrows | Borrower profile |
| `fn_can_borrow_book(user_id)` | 1 if under limit and no overdue | Issue book button guard |

### 14.4 Library Views

| View | Purpose | Page |
|------|---------|------|
| `vw_books_full` | Full catalogue with availability | Library search page |
| `vw_book_issues_active` | All currently borrowed books | Active issues list |
| `vw_library_overdue_report` | Overdue books with fine & contact | Overdue recovery panel |

---

<a name="phase-15"></a>
## Phase 15 — Transport Management

### 15.1 Route & Vehicle Setup

| Feature | Tables Used |
|---------|-------------|
| Register vehicles | `vehicles`, `campuses` |
| Define routes | `routes`, `campuses` |
| Add route stops with GPS coords | `route_stops` |
| Assign vehicle + driver to route | `route_assignments`, `vehicles`, `users` |
| Assign student to a stop | `student_transport` |

### 15.2 Transport Views

| View | Purpose | Page |
|------|---------|------|
| `vw_transport_roster` | Students per route/stop with guardian phone | Transport manifest |

---

<a name="phase-16"></a>
## Phase 16 — Hostel / Boarding Management

### 16.1 Hostel Setup

| Feature | Tables Used |
|---------|-------------|
| Create hostel | `hostels`, `campuses` |
| Add rooms | `hostel_rooms`, `hostels` |
| Allocate student to room/bed | `hostel_allocations`, `academic_years` |
| Manage meal menus | `meal_menus`, `hostels` |

### 16.2 Hostel Views

| View | Purpose | Page |
|------|---------|------|
| `vw_hostel_occupancy` | Beds total, occupied, available per hostel | Hostel dashboard |
| `vw_hostel_student_list` | Students in each room/bed | Room allocation page |

---

<a name="phase-17"></a>
## Phase 17 — Inventory & Asset Management

### 17.1 Assets

| Feature | Tables Used |
|---------|-------------|
| Add asset (computer, desk, etc.) | `assets`, `asset_categories`, `campuses` |
| Assign asset to user | `assets.assigned_to` -> `users` |
| Log maintenance | `asset_maintenance` |
| Depreciate / dispose asset | `assets.condition_status` |

### 17.2 Stock / Consumables

| Feature | Tables Used |
|---------|-------------|
| Create stock items | `stock_items`, `campuses` |
| Record in/out/adjustments | `stock_transactions` |
| Monitor reorder level | `stock_items.reorder_level` |

---

<a name="phase-18"></a>
## Phase 18 — Health & Clinic Module

### 18.1 Health Records

| Feature | Tables Used |
|---------|-------------|
| Create student health record | `health_records`, `students` |
| Record immunizations | `immunizations`, `students` |
| Log clinic visit | `clinic_visits`, `students` |

### 18.2 Health Views

| View | Purpose | Page |
|------|---------|------|
| `vw_clinic_visits_full` | All visits with complaint, diagnosis, referral | Clinic log |
| `vw_health_summary` | Blood group, allergies, visit count per student | Health dashboard |

---

<a name="phase-19"></a>
## Phase 19 — Discipline Management

### 19.1 Discipline Records

| Feature | Tables Used |
|---------|-------------|
| Define violation categories | `discipline_categories` (seeded, 15 types) |
| Log incident | `discipline_records`, `students` |
| Record action taken | `discipline_records.action_taken` |
| Mark parent notified | `discipline_records.parent_notified` |

### 19.2 Discipline Views

| View | Purpose | Page |
|------|---------|------|
| `vw_discipline_records_full` | All incidents with severity, section, reporter | Discipline log |

---

<a name="phase-20"></a>
## Phase 20 — Communication & Notifications

### 20.1 Messaging & Announcements

| Feature | Tables Used |
|---------|-------------|
| Send internal message | `messages`, `users` |
| Reply to message (thread) | `messages.parent_id` |
| Create announcement | `announcements`, `campuses` |
| Set audience & expiry | `announcements.audience`, `expires_at` |

### 20.2 Notifications

| Feature | Tables Used |
|---------|-------------|
| Send notification | `notifications`, `notification_channels` |
| Mark notification read | `notifications.is_read`, `read_at` |

### 20.3 Communication Views

| View | Purpose | Page |
|------|---------|------|
| `vw_announcements_active` | Live announcements filtered by expiry | Notice board |
| `vw_messages_inbox` | Inbox sorted unread-first with sender role | Inbox page |
| `vw_notifications_unread` | Unread notifications per user | Notification bell |

---

<a name="phase-21"></a>
## Phase 21 — Events & Calendar

### 21.1 Event Management

| Feature | Tables Used |
|---------|-------------|
| Create event (holiday, exam, sports) | `events`, `event_categories`, `campuses` |
| Add participants | `event_participants`, `users` |
| Mark as holiday | `events.is_holiday` |

---

<a name="phase-22"></a>
## Phase 22 — Clubs & Co-Curricular Activities

### 22.1 Clubs

| Feature | Tables Used |
|---------|-------------|
| Create club | `clubs`, `campuses` |
| Assign patron (teacher) | `clubs.patron_id` -> `users` |
| Add student members | `club_members`, `academic_years` |
| Assign role (president, secretary) | `club_members.role` |

---

<a name="phase-23"></a>
## Phase 23 — Certificates & Achievements

### 23.1 Certificates

| Feature | Tables Used |
|---------|-------------|
| Define certificate types | `certificate_types` (10 seeded) |
| Issue certificate to student | `certificates`, `students` |
| Upload certificate file/PDF | `certificates.file_url` |

---

<a name="phase-24"></a>
## Phase 24 — Staff Appraisal & Training

### 24.1 Appraisals

| Feature | Tables Used |
|---------|-------------|
| Create appraisal template | `appraisal_templates`, `campuses` |
| Define criteria | `appraisal_criteria` |
| Score staff member | `staff_appraisals`, `appraisal_scores` |

### 24.2 Training Programs

| Feature | Tables Used |
|---------|-------------|
| Create training program | `training_programs`, `campuses` |
| Enroll participants | `training_participants`, `users` |
| Record attendance & certificate | `training_participants.attendance`, `certificate_url` |

### 24.3 Appraisal Views

| View | Purpose | Page |
|------|---------|------|
| `vw_staff_appraisals_full` | All appraisals with scores & appraiser | Appraisal history |

---

<a name="phase-25"></a>
## Phase 25 — E-Learning / LMS Courses

### 25.1 Course Management

| Feature | Tables Used |
|---------|-------------|
| Create course | `courses`, `subjects`, `teachers`, `academic_years` |
| Upload materials | `course_materials` (PDF, video, link) |
| Create discussion forum | `discussion_forums`, `courses` |
| Post in forum (threaded) | `forum_posts`, `forum_posts.parent_id` |
| Publish course | `courses.is_published` |

### 25.2 Gamification

| Feature | Tables Used |
|---------|-------------|
| Define badges | `gamification_badges` |
| Award badge to student | `student_badges`, `students` |

---

<a name="phase-26"></a>
## Phase 26 — University-Specific Features

### 26.1 Faculty & Program Management

| Feature | Tables Used |
|---------|-------------|
| Create faculty | `faculties`, `campuses` |
| Assign dean | `faculties.dean_id` -> `users` |
| Create program (BSc, MBA, PhD) | `programs`, `faculties` |
| Enroll student in program | `student_programs` |

### 26.2 Course Registration & Academic Advising

| Feature | Tables Used |
|---------|-------------|
| Register student in course | `course_registrations`, `courses`, `terms` |
| Drop or complete course | `course_registrations.status` |
| Assign academic advisor | `academic_advisors`, `users` |

### 26.3 Thesis, Internships & Research

| Feature | Tables Used |
|---------|-------------|
| Submit thesis proposal | `thesis_projects`, `students` |
| Assign supervisor | `thesis_projects.supervisor_id` -> `users` |
| Track thesis status | `thesis_projects.status` |
| Log internship | `internships`, `students` |
| Record publications | `research_publications`, `users` |

---

<a name="phase-27"></a>
## Phase 27 — Alumni Management

### 27.1 Alumni Profiles & Donations

| Feature | Tables Used |
|---------|-------------|
| Create alumni profile | `alumni`, `users`, `campuses` |
| Track employer & position | `alumni.current_employer`, `current_position` |
| Record alumni donation | `alumni_donations`, `payment_methods` |

### 27.2 Alumni Views

| View | Purpose | Page |
|------|---------|------|
| `vw_alumni_directory` | Alumni listing with campus, employer, LinkedIn | Alumni directory |

---

<a name="phase-28"></a>
## Phase 28 — Analytics & Dashboard (KPI)

### 28.1 Campus KPI Snapshot

| Metric | Source |
|--------|--------|
| Active students | `vw_campus_kpi_snapshot.active_students` |
| Active teachers | `vw_campus_kpi_snapshot.active_teachers` |
| Fee collection rate % | `fn_campus_fee_collected` / `fn_campus_total_expected` |
| Overdue invoices count | `vw_campus_kpi_snapshot.overdue_invoices` |
| Overdue library books | `vw_campus_kpi_snapshot.overdue_library_books` |

### 28.2 Grade & Performance Analytics

| Metric | Source |
|--------|--------|
| Avg exam % per grade/term | `vw_grade_performance_summary.avg_exam_pct` |
| Avg attendance % per grade | `vw_grade_performance_summary.avg_attendance_pct` |
| Top performers per section | `vw_section_top_performers` |
| Subject pass rates | `vw_exam_subject_analysis.pass_rate_pct` |
| Chronic absentees | `vw_chronic_absentees` |

### 28.3 Finance Analytics

| Metric | Source |
|--------|--------|
| Monthly collection by method | `vw_fee_collection_summary` |
| Outstanding balances list | `vw_outstanding_fees` |
| Monthly expenses by category | `vw_expenses_summary` |

### 28.4 Dashboard / KPI Views

| View | Purpose | Page |
|------|---------|------|
| `vw_campus_kpi_snapshot` | One-row KPI per active campus | Admin home dashboard |
| `vw_grade_performance_summary` | Avg exam & attendance per grade | Academic analytics page |
| `vw_section_top_performers` | Top students per section, ranked | Honours / leaderboard |
| `vw_system_activity_today` | All actions taken today | Live activity feed |

---

<a name="phase-29"></a>
## Phase 29 — Audit Trail & System Security

### 29.1 Automatic Audit Logging (Triggers — No PHP Required)

| Trigger Event | Tables Audited |
|---------------|----------------|
| User created/updated | `users` |
| Student created/updated/deleted | `students` |
| Attendance marked/edited | `student_attendance` |
| Exam result entered/changed | `exam_results` |
| Invoice created/updated | `invoices` |
| Payment recorded/updated | `payments` |
| Leave submitted/approved | `leave_requests` |
| Payroll run/approved | `payroll_runs` |
| Discipline incident logged | `discipline_records` |
| Book issued/returned | `book_issues` |
| Hostel allocation made | `hostel_allocations` |
| Asset added/updated | `assets` |
| Announcement published | `announcements` |
| Timetable set/changed | `timetables` |
| System setting changed | `system_settings` |

All audit data is written to `audit_logs`.
Fields captured: `user_id`, `action`, `module`, `table_name`, `record_id`, `old_values (JSON)`, `new_values (JSON)`, `ip_address`, `session_id`, `status`

### 29.2 Session & Login Security

| Table | Purpose |
|-------|---------|
| `user_sessions` | Active tokens with device type, IP, last active |
| `login_attempts` | Every login try (success, failed, locked, 2fa_pending) |

### 29.3 Audit Functions & Views

| Function / View | Purpose | Page |
|----------------|---------|------|
| `fn_is_session_valid(token)` | Validate session on every request | PHP middleware |
| `fn_is_account_locked(email)` | Block login if too many failures | Login handler |
| `fn_count_failed_logins(email, minutes)` | Count recent failures | Login throttle |
| `vw_audit_trail` | Human-readable log with actor names | Admin audit log page |
| `vw_active_sessions` | Live sessions with idle time | Security dashboard |
| `vw_login_audit` | All attempts with failure reason | Security log |
| `vw_system_activity_today` | Today's actions for live monitoring | Admin monitor panel |

---

<a name="phase-30"></a>
## Phase 30 — System Settings

### 30.1 Settings Management

| Feature | Tables Used |
|---------|-------------|
| Read/write global settings | `system_settings` (campus_id IS NULL) |
| Read/write campus-level settings | `system_settings` (with campus_id) |

### 30.2 Key Setting Groups (30 seeded keys)

| Group | Settings |
|-------|---------|
| App | `app.name`, `app.timezone`, `app.currency`, `app.language` |
| Auth | `auth.session_timeout_mins`, `auth.max_login_attempts`, `auth.lockout_duration_mins`, `auth.password_min_length`, `auth.require_2fa` |
| Fee | `fee.late_penalty_pct`, `fee.invoice_prefix` |
| Library | `library.max_books_per_student`, `library.loan_duration_days`, `library.overdue_fine_per_day` |
| Attendance | `attendance.lock_after_days` |
| Exams | `exam.result_visibility` |
| Notifications | `notification.sms_enabled`, `notification.email_enabled`, `notification.push_enabled` |
| SMTP | `smtp.host`, `smtp.port`, `smtp.from_email` |
| SMS | `sms.gateway`, `sms.api_key` |
| Storage | `storage.driver`, `storage.max_upload_mb` |
| Academic | `academic.promotion_auto` |
| Reports | `reports.logo_on_reports` |
| Security | `security.audit_retention_days` |

> Settings are consumed at runtime by: `fn_is_account_locked`, `fn_calculate_late_fee`, `fn_can_borrow_book`, `fn_is_session_valid`, and `fn_generate_invoice_number`.

---

## Master Reference — All 45 Functions

| Group | Functions |
|-------|-----------|
| **Auth (6)** | `fn_user_full_name`, `fn_user_role_slug`, `fn_user_has_permission`, `fn_is_session_valid`, `fn_count_failed_logins`, `fn_is_account_locked` |
| **Students (7)** | `fn_student_full_name`, `fn_student_admission_number`, `fn_student_current_section`, `fn_student_age`, `fn_count_students_in_section`, `fn_student_guardian_name`, `fn_student_guardian_phone` |
| **Attendance (5)** | `fn_student_attendance_count`, `fn_student_attendance_percentage`, `fn_section_attendance_rate`, `fn_staff_attendance_hours`, `fn_consecutive_absences` |
| **Academic (5)** | `fn_current_academic_year`, `fn_current_term`, `fn_section_capacity_available`, `fn_subject_teacher_name`, `fn_teacher_weekly_periods` |
| **Exams (6)** | `fn_student_subject_score`, `fn_student_total_marks`, `fn_student_exam_percentage`, `fn_get_grade_label`, `fn_student_rank_in_section`, `fn_section_pass_rate` |
| **Finance (8)** | `fn_invoice_balance`, `fn_student_total_outstanding`, `fn_student_total_paid`, `fn_calculate_late_fee`, `fn_campus_fee_collected`, `fn_campus_total_expected`, `fn_generate_invoice_number`, `fn_student_scholarship_discount` |
| **Payroll (4)** | `fn_employee_gross_salary`, `fn_employee_total_deductions`, `fn_employee_net_salary`, `fn_leave_days_remaining` |
| **Library (4)** | `fn_book_available_copies`, `fn_book_overdue_fine`, `fn_user_books_currently_borrowed`, `fn_can_borrow_book` |

---

## Master Reference — All 50 Views

| Group | Views |
|-------|-------|
| **Users & Roles (4)** | `vw_users_full`, `vw_role_permission_matrix`, `vw_active_sessions`, `vw_login_audit` |
| **Students (5)** | `vw_students_full`, `vw_student_enrollments_current`, `vw_student_guardians_full`, `vw_student_promotions_history`, `vw_alumni_directory` |
| **Attendance (5)** | `vw_attendance_daily`, `vw_attendance_monthly_summary`, `vw_absent_today`, `vw_staff_attendance_summary`, `vw_chronic_absentees` |
| **Academic (4)** | `vw_timetable_full`, `vw_teacher_workload`, `vw_section_overview`, `vw_homework_pending` |
| **Exams (6)** | `vw_exam_schedule_full`, `vw_exam_results_full`, `vw_student_report_card`, `vw_exam_subject_analysis`, `vw_quiz_results`, `vw_section_top_performers` |
| **Finance (6)** | `vw_invoices_full`, `vw_payments_full`, `vw_fee_collection_summary`, `vw_outstanding_fees`, `vw_expenses_summary`, `vw_scholarship_summary` |
| **Payroll & HR (4)** | `vw_payslips_full`, `vw_leave_requests_full`, `vw_staff_appraisals_full`, `vw_employee_salary_overview` |
| **Library (3)** | `vw_books_full`, `vw_book_issues_active`, `vw_library_overdue_report` |
| **Transport & Hostel (3)** | `vw_transport_roster`, `vw_hostel_occupancy`, `vw_hostel_student_list` |
| **Health & Discipline (3)** | `vw_clinic_visits_full`, `vw_discipline_records_full`, `vw_health_summary` |
| **Communication (3)** | `vw_announcements_active`, `vw_messages_inbox`, `vw_notifications_unread` |
| **Dashboard / KPI (4)** | `vw_campus_kpi_snapshot`, `vw_audit_trail`, `vw_grade_performance_summary`, `vw_system_activity_today` |

---

## PHP MySQLi Integration Notes

| Task | Approach |
|------|---------|
| Query a view | `SELECT * FROM vw_students_full WHERE campus_name = ?` using `mysqli_prepare` |
| Call a stored function | `SELECT fn_student_attendance_percentage(?, ?) AS pct` |
| Session validation (every page) | `SELECT fn_is_session_valid(?) AS valid` |
| Permission gate (every action) | `SELECT fn_user_has_permission(?, ?) AS allowed` |
| Pass the acting user | Always send `$_SESSION['user_id']` as `created_by` / `updated_by` in every INSERT/UPDATE |
| Audit logs | Written automatically by DB triggers — zero PHP required |
| Actor tracking | Every business table has `created_by`, `updated_by`, `deleted_by` columns wired to `users.id` |

---

*End of SMS Development Guide — 30 Phases · 105+ Tables · 45 Functions · 50 Views*
