# Phase 1 — Auth & User Management: Implementation Guide
### Stack: HTML · Tailwind CSS · PHP (MySQLi, no PDO)

---

## File Structure

```
sms_auth/
├── config/
│   ├── db.php                  ← MySQLi connection singleton
│   └── app.php                 ← APP_NAME, BASE_URL, role constants
│
├── includes/
│   ├── session.php             ← Session bootstrap, CSRF, flash, middleware
│   └── auth_functions.php      ← All auth business logic (no HTML)
│
├── auth/
│   ├── login.php               ← Login form + POST handler
│   ├── register.php            ← Multi-section registration + doc upload
│   ├── logout.php              ← Session termination
│   ├── forgot_password.php     ← Initiate reset
│   └── reset_password.php      ← Complete reset with token
│
├── partials/
│   └── auth_header.php         ← Reusable nav bar (protected pages)
│
├── dashboard/
│   └── index.php               ← Example protected page
│
└── uploads/
    └── user_docs/              ← Document upload storage (chmod 755)
```

---

## How Each Guide Step Maps to Code

| Step | Feature | File | Function / Logic |
|------|---------|------|-----------------|
| 1 | Create user account | `auth/register.php` → `auth_functions.php` | `register_user()` → INSERT into `users`, `roles`, `campuses` |
| 2 | Hash & store password | `auth_functions.php` | `password_hash(..., PASSWORD_BCRYPT, ['cost'=>12])` |
| 3 | Log login attempt | `auth_functions.php` | `log_login_attempt()` → INSERT into `login_attempts` |
| 4 | Create session on success | `auth_functions.php` | `attempt_login()` → INSERT into `user_sessions` |
| 5 | Store SSO tokens | `user_sso_providers` | Schema ready; wire OAuth provider callback to insert row |
| 6 | Password reset flow | `forgot_password.php` + `reset_password.php` | `initiate_password_reset()` + `complete_password_reset()` |
| 7 | Upload user documents | `auth/register.php` | `upload_user_document()` → INSERT into `user_documents` |

---

## Stored Functions Used

| Function | Where Called | Purpose |
|----------|-------------|---------|
| `fn_is_session_valid(token)` | `session.php` → `auth_required()` | Validate session + timeout on **every page load** |
| `fn_user_has_permission(user_id, slug)` | `session.php` → `require_permission()` | Gate individual pages/actions |
| `fn_user_full_name(user_id)` | `attempt_login()` SQL query | Build display name for session |
| `fn_user_role_slug(user_id)` | `attempt_login()` SQL query | Get role slug for redirect routing |
| `fn_count_failed_logins(email, minutes)` | `attempt_login()` | Show remaining attempts warning |
| `fn_is_account_locked(email)` | `attempt_login()` — first check | Block processing if locked |

---

## Views Used

| View | Where Used | Purpose |
|------|-----------|---------|
| `vw_users_full` | `dashboard/index.php` | Full profile join (role, campus, nationality) |
| `vw_role_permission_matrix` | Admin role management page | See what each role can do |
| `vw_active_sessions` | Security monitor page | List live sessions with idle time |
| `vw_login_audit` | Admin security log page | Full login history per user |

---

## Security Measures Implemented

| Threat | Mitigation |
|--------|-----------|
| CSRF | `csrf_token()` + `csrf_verify()` on every POST |
| Brute force | `fn_is_account_locked()` + `fn_count_failed_logins()` — auto-locks after 5 fails in 30 min |
| Session hijack | DB-stored token validated on every request via `fn_is_session_valid()` |
| SQL injection | 100% prepared statements with `bind_param()` — no string interpolation |
| XSS | All output via `htmlspecialchars()` |
| Password storage | `password_hash()` with BCRYPT cost 12 |
| Clickjacking | Add `X-Frame-Options: DENY` header in production |
| User enumeration | Forgot password always returns same message regardless of email existence |
| File upload abuse | MIME type check via `finfo`, extension whitelist, size cap (5 MB) |
| Session fixation | Session token is regenerated on login; old token invalidated |

---

## MySQL Stored Functions Reference

These are already in `sms_functions_and_views.sql`. Call them from PHP like this:

```php
// fn_is_session_valid
$stmt = $db->prepare("SELECT fn_is_session_valid(?) AS valid");
$stmt->bind_param('s', $token);
$stmt->execute();
$valid = (int) $stmt->get_result()->fetch_assoc()['valid'];
$stmt->close();

// fn_user_has_permission
$stmt = $db->prepare("SELECT fn_user_has_permission(?, ?) AS allowed");
$stmt->bind_param('is', $user_id, $perm_slug);
$stmt->execute();
$allowed = (int) $stmt->get_result()->fetch_assoc()['allowed'];
$stmt->close();

// fn_is_account_locked
$stmt = $db->prepare("SELECT fn_is_account_locked(?) AS locked");
$stmt->bind_param('s', $email);
$stmt->execute();
$locked = (int) $stmt->get_result()->fetch_assoc()['locked'];
$stmt->close();

// fn_count_failed_logins (last 30 minutes)
$stmt = $db->prepare("SELECT fn_count_failed_logins(?, 30) AS fails");
$stmt->bind_param('s', $email);
$stmt->execute();
$fails = (int) $stmt->get_result()->fetch_assoc()['fails'];
$stmt->close();

// fn_user_full_name
$stmt = $db->prepare("SELECT fn_user_full_name(?) AS name");
$stmt->bind_param('i', $user_id);
$stmt->execute();
$name = $stmt->get_result()->fetch_assoc()['name'];
$stmt->close();
```

---

## How to Protect Any Page (2 lines)

```php
<?php
// At the top of EVERY protected .php file:
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

auth_required();                        // validates fn_is_session_valid()
require_permission('students.view');    // validates fn_user_has_permission()
// ... rest of page
?>
```

---

## Role-Based Redirects After Login

After successful login, `dashboard_url($role_slug)` in `auth_functions.php` routes:

| Role Slug | Redirected To |
|-----------|--------------|
| `super_admin` | `/dashboard/super_admin.php` |
| `admin` | `/dashboard/admin.php` |
| `principal` | `/dashboard/principal.php` |
| `teacher` | `/dashboard/teacher.php` |
| `student` | `/dashboard/student.php` |
| `parent` | `/dashboard/parent.php` |
| `staff` | `/dashboard/staff.php` |
| `accountant` | `/dashboard/accountant.php` |
| `librarian` | `/dashboard/librarian.php` |
| `alumni` | `/dashboard/alumni.php` |

---

## Database Tables Written Per Action

### Registration
```
INSERT → users           (campus_id, role_id, name fields, email, phone, password_hash)
INSERT → user_documents  (user_id, document_type_id, file_url, issued/expiry dates)
```

### Login
```
SELECT fn_is_account_locked(email)
SELECT users + roles via fn_user_full_name / fn_user_role_slug
INSERT → login_attempts   (status: 'failed' | 'success' | 'locked' | '2fa_pending')
INSERT → user_sessions    (user_id, session_token, ip_address, user_agent)
UPDATE → users.last_login
```

### Session Validation (every page)
```
SELECT fn_is_session_valid(token)
UPDATE → user_sessions.last_active
```

### Password Reset
```
DELETE → password_resets  (old tokens)
INSERT → password_resets  (token, expires_at = +1 hour)
UPDATE → users.password_hash
UPDATE → user_sessions    SET is_active=0  (force re-login on all devices)
```

### Logout
```
UPDATE → user_sessions SET is_active=0, ended_at=NOW()
```

---

## Production Checklist

- [ ] Set `BASE_URL` to your real domain in `config/app.php`
- [ ] Set `secure => true` in `session_set_cookie_params()` (requires HTTPS)
- [ ] Replace the placeholder email/SMS in `forgot_password.php` with real mailer (PHPMailer / SendGrid)
- [ ] Set `UPLOAD_PATH` to a directory **outside** webroot to prevent direct file access
- [ ] Add `X-Frame-Options: DENY` and `Content-Security-Policy` headers
- [ ] Enable `HTTPS` — session cookies must be `Secure`
- [ ] Rotate `AUTH_PEPPER` environment variable (add to password hashing for extra layer)
- [ ] Set `error_reporting(0)` and `log_errors = On` in production php.ini
- [ ] Verify `uploads/` directory is `chmod 755` and writable by the web server user
- [ ] Test `fn_is_account_locked` and `fn_is_session_valid` with `auth.max_login_attempts` system setting
