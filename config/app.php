<?php
// ──────────────────────────────────────────────────────────────────────────────
// config/app.php  –  Application-wide constants
// ──────────────────────────────────────────────────────────────────────────────

define('APP_NAME',    'School Management System');
define('BASE_URL',    'http://localhost/sms');   // adjust to your server path
define('UPLOAD_PATH', __DIR__ . '/../uploads/');
define('UPLOAD_URL',  BASE_URL . '/uploads/');

// Session name
define('SESSION_NAME', 'sms_session');

// Max file upload size (bytes) — 5 MB
define('MAX_UPLOAD_SIZE', 5 * 1024 * 1024);

// Allowed document MIME types
define('ALLOWED_DOC_MIMES', ['application/pdf', 'image/jpeg', 'image/png', 'image/webp']);

// Role slugs (matches seeded roles table)
define('ROLE_SUPER_ADMIN',   'super_admin');
define('ROLE_ADMIN',         'admin');
define('ROLE_PRINCIPAL',     'principal');
define('ROLE_TEACHER',       'teacher');
define('ROLE_STUDENT',       'student');
define('ROLE_PARENT',        'parent');
define('ROLE_STAFF',         'staff');
define('ROLE_LIBRARIAN',     'librarian');
define('ROLE_ACCOUNTANT',    'accountant');
define('ROLE_ALUMNI',        'alumni');