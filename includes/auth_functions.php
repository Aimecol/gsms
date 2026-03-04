<?php
// ──────────────────────────────────────────────────────────────────────────────
// includes/auth_functions.php
// Pure PHP wrappers around the MySQL stored functions & direct table logic.
// No PDO. Only mysqli prepared statements.
// ──────────────────────────────────────────────────────────────────────────────

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/../config/app.php';

// ════════════════════════════════════════════════════════════════════════════
//  REGISTRATION
// ════════════════════════════════════════════════════════════════════════════

/**
 * register_user()
 * Inserts into `users`, then inserts into `user_sessions`.
 * Returns ['ok'=>true, 'user_id'=>X] or ['ok'=>false, 'errors'=>[...]]
 */
function register_user(array $data): array {
    $db     = db();
    $errors = [];

    // ── 1. Validate required fields
    $required = ['first_name','last_name','email','phone','password','role_id','campus_id'];
    foreach ($required as $f) {
        if (empty(trim($data[$f] ?? ''))) {
            $errors[] = ucfirst(str_replace('_', ' ', $f)) . ' is required.';
        }
    }
    if ($errors) return ['ok' => false, 'errors' => $errors];

    // ── 2. Sanitise
    $first_name  = trim($data['first_name']);
    $middle_name = trim($data['middle_name'] ?? '');
    $last_name   = trim($data['last_name']);
    $email       = strtolower(trim($data['email']));
    $phone       = trim($data['phone']);
    $role_id     = (int)$data['role_id'];
    $campus_id   = (int)$data['campus_id'];
    $gender      = in_array($data['gender'] ?? '', ['male','female','other','prefer_not_to_say'])
                   ? $data['gender'] : null;
    $dob         = !empty($data['date_of_birth']) ? $data['date_of_birth'] : null;

    // ── 3. Validate email format
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $errors[] = 'Invalid email address.';
    }
    // ── 4. Validate password strength
    if (strlen($data['password']) < 8) {
        $errors[] = 'Password must be at least 8 characters.';
    }
    if ($errors) return ['ok' => false, 'errors' => $errors];

    // ── 5. Check duplicate email
    $stmt = $db->prepare("SELECT id FROM users WHERE email = ? LIMIT 1");
    $stmt->bind_param('s', $email);
    $stmt->execute();
    if ($stmt->get_result()->num_rows > 0) {
        $errors[] = 'An account with this email already exists.';
    }
    $stmt->close();

    // ── 6. Check duplicate phone
    $stmt = $db->prepare("SELECT id FROM users WHERE phone = ? LIMIT 1");
    $stmt->bind_param('s', $phone);
    $stmt->execute();
    if ($stmt->get_result()->num_rows > 0) {
        $errors[] = 'An account with this phone number already exists.';
    }
    $stmt->close();

    if ($errors) return ['ok' => false, 'errors' => $errors];

    // ── 7. Hash password
    $password_hash = password_hash($data['password'], PASSWORD_BCRYPT, ['cost' => 12]);

    // ── 8. Insert user (Step 1+2 from guide)
    $stmt = $db->prepare("
        INSERT INTO users
            (campus_id, role_id, first_name, middle_name, last_name,
             email, phone, password_hash, gender, date_of_birth, is_active)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
    ");
    $stmt->bind_param(
        'iisssssss' . ($dob ? 's' : 's'),
        $campus_id, $role_id, $first_name, $middle_name, $last_name,
        $email, $phone, $password_hash, $gender, $dob
    );

    // Re-do with proper null handling
    $stmt->close();
    $stmt = $db->prepare("
        INSERT INTO users
            (campus_id, role_id, first_name, middle_name, last_name,
             email, phone, password_hash, gender, date_of_birth, is_active)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
    ");
    $stmt->bind_param(
        'iissssssss',
        $campus_id, $role_id, $first_name, $middle_name, $last_name,
        $email, $phone, $password_hash, $gender, $dob
    );

    if (!$stmt->execute()) {
        $stmt->close();
        return ['ok' => false, 'errors' => ['Registration failed. Please try again.']];
    }
    $user_id = $db->insert_id;
    $stmt->close();

    return ['ok' => true, 'user_id' => $user_id];
}


// ════════════════════════════════════════════════════════════════════════════
//  LOGIN
// ════════════════════════════════════════════════════════════════════════════

/**
 * attempt_login()
 * Steps 3 → 4 from the guide.
 * Returns ['ok'=>true, 'user'=>[...], 'token'=>'...'] or ['ok'=>false, 'error'=>'...']
 */
function attempt_login(string $identifier, string $password, string $ip, string $ua): array {
    $db = db();

    // ── 1. Check account locked first (fn_is_account_locked)
    $stmt = $db->prepare("SELECT fn_is_account_locked(?) AS locked");
    $stmt->bind_param('s', $identifier);
    $stmt->execute();
    $locked = (int)$stmt->get_result()->fetch_assoc()['locked'];
    $stmt->close();

    if ($locked) {
        log_login_attempt($identifier, null, $ip, $ua, 'locked', 'Account locked due to too many failed attempts');
        return ['ok' => false, 'error' => 'Account is temporarily locked. Please try again later or reset your password.'];
    }

    // ── 2. Look up user by email OR phone
    $stmt = $db->prepare("
        SELECT u.id, u.password_hash, u.is_active, u.two_fa_enabled,
               u.campus_id, u.role_id,
               fn_user_full_name(u.id)  AS full_name,
               fn_user_role_slug(u.id)  AS role_slug,
               r.name                   AS role_name
        FROM   users u
        JOIN   roles r ON r.id = u.role_id
        WHERE  (u.email = ? OR u.phone = ?)
        LIMIT  1
    ");
    $stmt->bind_param('ss', $identifier, $identifier);
    $stmt->execute();
    $user = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (!$user) {
        log_login_attempt($identifier, null, $ip, $ua, 'failed', 'User not found');
        return ['ok' => false, 'error' => 'Invalid email/phone or password.'];
    }

    // Cast user_id to integer immediately (database returns strings)
    $user['id'] = (int)$user['id'];

    // ── 3. Check active flag
    if (!$user['is_active']) {
        log_login_attempt($identifier, $user['id'], $ip, $ua, 'failed', 'Account inactive');
        return ['ok' => false, 'error' => 'Your account has been deactivated. Contact your administrator.'];
    }

    // ── 4. Verify password
    if (!password_verify($password, $user['password_hash'])) {
        log_login_attempt($identifier, $user['id'], $ip, $ua, 'failed', 'Wrong password');

        // Show remaining attempts
        $stmt = $db->prepare("SELECT fn_count_failed_logins(?, 30) AS fails");
        $stmt->bind_param('s', $identifier);
        $stmt->execute();
        $fails = (int)$stmt->get_result()->fetch_assoc()['fails'];
        $stmt->close();

        $remaining = max(0, 5 - $fails);
        $msg = $remaining > 0
            ? "Invalid email/phone or password. {$remaining} attempt(s) remaining."
            : 'Too many failed attempts. Account is now locked for 30 minutes.';

        return ['ok' => false, 'error' => $msg];
    }

    // ── 5. 2FA check (flag; actual 2FA code verification handled separately)
    if ($user['two_fa_enabled']) {
        log_login_attempt($identifier, $user['id'], $ip, $ua, '2fa_pending', null);
        return ['ok' => false, 'requires_2fa' => true, 'user_id' => $user['id'],
                'error' => '2FA verification required.'];
    }

    // ── 6. Generate session token & insert into user_sessions (Step 4)
    $token = generate_session_token();
    $stmt = $db->prepare("
        INSERT INTO user_sessions
            (user_id, session_token, ip_address, user_agent, device_type, is_active)
        VALUES (?, ?, ?, ?, 'web', 1)
    ");
    $stmt->bind_param('isss', $user['id'], $token, $ip, $ua);
    $stmt->execute();
    $stmt->close();

    // ── 7. Update last_login
    $stmt = $db->prepare("UPDATE users SET last_login=NOW() WHERE id=?");
    $stmt->bind_param('i', $user['id']);
    $stmt->execute();
    $stmt->close();

    // ── 8. Log success
    log_login_attempt($identifier, $user['id'], $ip, $ua, 'success', null);

    unset($user['password_hash']);
    return ['ok' => true, 'user' => $user, 'token' => $token];
}


// ════════════════════════════════════════════════════════════════════════════
//  LOGOUT
// ════════════════════════════════════════════════════════════════════════════

function logout_user(): void {
    if (!empty($_SESSION['token'])) {
        $token = $_SESSION['token'];
        $db    = db();
        $stmt  = $db->prepare(
            "UPDATE user_sessions SET is_active=0, ended_at=NOW() WHERE session_token=?"
        );
        $stmt->bind_param('s', $token);
        $stmt->execute();
        $stmt->close();
    }
    $_SESSION = [];
    if (ini_get('session.use_cookies')) {
        $p = session_get_cookie_params();
        setcookie(session_name(), '', time() - 42000,
            $p['path'], $p['domain'], $p['secure'], $p['httponly']);
    }
    session_destroy();
}


// ════════════════════════════════════════════════════════════════════════════
//  PASSWORD RESET
// ════════════════════════════════════════════════════════════════════════════

/**
 * initiate_password_reset()
 * Generates a token, saves to password_resets (expires 1 hour).
 * Returns the token so the caller can send it via email/SMS.
 */
function initiate_password_reset(string $email): array {
    $db = db();

    $stmt = $db->prepare("SELECT id FROM users WHERE email=? AND is_active=1 LIMIT 1");
    $stmt->bind_param('s', $email);
    $stmt->execute();
    $user = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    // Always return OK to prevent user enumeration
    if (!$user) {
        return ['ok' => true, 'token' => null];
    }

    // Invalidate old tokens
    $stmt = $db->prepare("DELETE FROM password_resets WHERE user_id=?");
    $stmt->bind_param('i', $user['id']);
    $stmt->execute();
    $stmt->close();

    $token      = bin2hex(random_bytes(32));
    $expires_at = date('Y-m-d H:i:s', strtotime('+1 hour'));

    $stmt = $db->prepare(
        "INSERT INTO password_resets (user_id, token, expires_at) VALUES (?, ?, ?)"
    );
    $stmt->bind_param('iss', $user['id'], $token, $expires_at);
    $stmt->execute();
    $stmt->close();

    return ['ok' => true, 'token' => $token, 'user_id' => $user['id']];
}

/**
 * complete_password_reset()
 * Validates token, updates password, marks token used.
 */
function complete_password_reset(string $token, string $new_password): array {
    $db = db();

    if (strlen($new_password) < 8) {
        return ['ok' => false, 'error' => 'Password must be at least 8 characters.'];
    }

    $stmt = $db->prepare("
        SELECT pr.id, pr.user_id
        FROM   password_resets pr
        WHERE  pr.token = ?
          AND  pr.expires_at > NOW()
          AND  pr.used_at IS NULL
        LIMIT 1
    ");
    $stmt->bind_param('s', $token);
    $stmt->execute();
    $reset = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (!$reset) {
        return ['ok' => false, 'error' => 'Invalid or expired reset link. Please request a new one.'];
    }

    $hash = password_hash($new_password, PASSWORD_BCRYPT, ['cost' => 12]);

    $stmt = $db->prepare("UPDATE users SET password_hash=? WHERE id=?");
    $stmt->bind_param('si', $hash, $reset['user_id']);
    $stmt->execute();
    $stmt->close();

    $stmt = $db->prepare("UPDATE password_resets SET used_at=NOW() WHERE id=?");
    $stmt->bind_param('i', $reset['id']);
    $stmt->execute();
    $stmt->close();

    // Invalidate ALL active sessions for this user (force re-login)
    $stmt = $db->prepare(
        "UPDATE user_sessions SET is_active=0, ended_at=NOW() WHERE user_id=?"
    );
    $stmt->bind_param('i', $reset['user_id']);
    $stmt->execute();
    $stmt->close();

    return ['ok' => true];
}


// ════════════════════════════════════════════════════════════════════════════
//  DOCUMENT UPLOAD  (Step 7)
// ════════════════════════════════════════════════════════════════════════════

/**
 * upload_user_document()
 * Handles a single file from $_FILES, saves to disk, inserts into user_documents.
 */
function upload_user_document(int $user_id, int $doc_type_id, array $file,
                               ?string $doc_number, ?string $issued, ?string $expiry,
                               int $created_by): array {
    if ($file['error'] !== UPLOAD_ERR_OK) {
        return ['ok' => false, 'error' => 'File upload error code: ' . $file['error']];
    }
    if ($file['size'] > MAX_UPLOAD_SIZE) {
        return ['ok' => false, 'error' => 'File exceeds 5 MB limit.'];
    }

    $finfo = new finfo(FILEINFO_MIME_TYPE);
    $mime  = $finfo->file($file['tmp_name']);
    if (!in_array($mime, ALLOWED_DOC_MIMES)) {
        return ['ok' => false, 'error' => 'Only PDF, JPEG, PNG, and WEBP files are allowed.'];
    }

    $ext      = pathinfo($file['name'], PATHINFO_EXTENSION);
    $filename = 'doc_' . $user_id . '_' . $doc_type_id . '_' . time() . '.' . strtolower($ext);
    $dest_dir = UPLOAD_PATH . 'user_docs/' . $user_id . '/';

    if (!is_dir($dest_dir)) {
        mkdir($dest_dir, 0755, true);
    }
    $dest = $dest_dir . $filename;
    if (!move_uploaded_file($file['tmp_name'], $dest)) {
        return ['ok' => false, 'error' => 'Could not save file. Check server permissions.'];
    }

    $file_url = UPLOAD_URL . 'user_docs/' . $user_id . '/' . $filename;
    $db       = db();

    $stmt = $db->prepare("
        INSERT INTO user_documents
            (user_id, document_type_id, document_number, file_url,
             issued_date, expiry_date, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?)
    ");
    $stmt->bind_param('iissssi',
        $user_id, $doc_type_id, $doc_number, $file_url,
        $issued, $expiry, $created_by
    );
    if (!$stmt->execute()) {
        $stmt->close();
        return ['ok' => false, 'error' => 'Could not save document record.'];
    }
    $stmt->close();

    return ['ok' => true, 'file_url' => $file_url];
}


// ════════════════════════════════════════════════════════════════════════════
//  HELPER UTILITIES
// ════════════════════════════════════════════════════════════════════════════

function generate_session_token(): string {
    return bin2hex(random_bytes(48));
}

function log_login_attempt(string $identifier, ?int $user_id, string $ip,
                            string $ua, string $status, ?string $reason): void {
    $db    = db();
    $email = filter_var($identifier, FILTER_VALIDATE_EMAIL) ? $identifier : null;
    $phone = $email ? null : $identifier;

    // Handle NULL user_id by using conditional query
    if ($user_id === null) {
        $stmt = $db->prepare("
            INSERT INTO login_attempts
                (email, phone, ip_address, user_agent, status, failure_reason)
            VALUES (?, ?, ?, ?, ?, ?)
        ");
        $stmt->bind_param('ssssss', $email, $phone, $ip, $ua, $status, $reason);
    } else {
        $stmt = $db->prepare("
            INSERT INTO login_attempts
                (email, phone, user_id, ip_address, user_agent, status, failure_reason)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        ");
        $stmt->bind_param('ssissss', $email, $phone, $user_id, $ip, $ua, $status, $reason);
    }
    $stmt->execute();
    $stmt->close();
}

function get_campuses(): array {
    $db   = db();
    $res  = $db->query("SELECT id, name FROM campuses WHERE deleted_at IS NULL ORDER BY name");
    return $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
}

function get_registrable_roles(): array {
    $db  = db();
    // Restrict self-registration to non-admin roles
    $res = $db->query("
        SELECT id, name FROM roles
        WHERE slug IN ('teacher','student','parent','staff','alumni')
        ORDER BY name
    ");
    return $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
}

function get_document_types(): array {
    $db  = db();
    $res = $db->query("SELECT id, name FROM document_types ORDER BY name");
    return $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
}

function get_client_ip(): string {
    foreach (['HTTP_CF_CONNECTING_IP','HTTP_X_FORWARDED_FOR','HTTP_X_REAL_IP','REMOTE_ADDR'] as $k) {
        if (!empty($_SERVER[$k])) {
            return trim(explode(',', $_SERVER[$k])[0]);
        }
    }
    return '0.0.0.0';
}

function get_user_agent(): string {
    return substr($_SERVER['HTTP_USER_AGENT'] ?? 'unknown', 0, 500);
}

// Returns role-based dashboard URL after login
function dashboard_url(string $role_slug): string {
    $map = [
        'super_admin'   => BASE_URL . '/dashboard/super_admin.php',
        'admin'         => BASE_URL . '/dashboard/admin.php',
        'principal'     => BASE_URL . '/dashboard/principal.php',
        'teacher'       => BASE_URL . '/dashboard/teacher.php',
        'student'       => BASE_URL . '/dashboard/student.php',
        'parent'        => BASE_URL . '/dashboard/parent.php',
        'staff'         => BASE_URL . '/dashboard/staff.php',
        'accountant'    => BASE_URL . '/dashboard/accountant.php',
        'librarian'     => BASE_URL . '/dashboard/librarian.php',
        'alumni'        => BASE_URL . '/dashboard/alumni.php',
    ];
    return $map[$role_slug] ?? BASE_URL . '/dashboard/index.php';
}