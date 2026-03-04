<?php
// ──────────────────────────────────────────────────────────────────────────────
// includes/session.php  –  Session bootstrap + token validation middleware
// Call require_once on EVERY protected page before any output.
// ──────────────────────────────────────────────────────────────────────────────

require_once __DIR__ . '/../config/db.php';
require_once __DIR__ . '/../config/app.php';

if (session_status() === PHP_SESSION_NONE) {
    session_name(SESSION_NAME);
    session_set_cookie_params([
        'lifetime' => 0,
        'path'     => '/',
        'secure'   => false,   // set true in production (HTTPS)
        'httponly' => true,
        'samesite' => 'Strict',
    ]);
    session_start();
}

// ── auth_required() ─────────────────────────────────────────────────────────
// Call at the top of every protected page. Validates the DB-stored token
// using fn_is_session_valid(), refreshes last_active, or kills session.
function auth_required(): void {
    if (empty($_SESSION['token'])) {
        redirect_to_login();
    }

    $token = $_SESSION['token'];
    $db    = db();

    // Use the stored function — fn_is_session_valid reads system_settings timeout
    $stmt = $db->prepare("SELECT fn_is_session_valid(?) AS valid");
    $stmt->bind_param('s', $token);
    $stmt->execute();
    $row = $stmt->get_result()->fetch_assoc();
    $stmt->close();

    if (empty($row['valid'])) {
        // Expire the session row in DB
        $stmt2 = $db->prepare(
            "UPDATE user_sessions SET is_active=0, ended_at=NOW() WHERE session_token=?"
        );
        $stmt2->bind_param('s', $token);
        $stmt2->execute();
        $stmt2->close();

        session_destroy();
        redirect_to_login('Your session has expired. Please log in again.');
    }

    // Refresh last_active
    $stmt3 = $db->prepare(
        "UPDATE user_sessions SET last_active=NOW() WHERE session_token=?"
    );
    $stmt3->bind_param('s', $token);
    $stmt3->execute();
    $stmt3->close();
}

// ── require_permission() ────────────────────────────────────────────────────
// Gate individual pages/actions by permission slug.
function require_permission(string $perm_slug): void {
    auth_required();
    $user_id = (int)($_SESSION['user_id'] ?? 0);
    $db      = db();

    $stmt = $db->prepare("SELECT fn_user_has_permission(?, ?) AS allowed");
    $stmt->bind_param('is', $user_id, $perm_slug);
    $stmt->execute();
    $allowed = (int)$stmt->get_result()->fetch_assoc()['allowed'];
    $stmt->close();

    if (!$allowed) {
        http_response_code(403);
        die('403 – You do not have permission to access this page.');
    }
}

// ── redirect helpers ────────────────────────────────────────────────────────
function redirect_to_login(string $msg = ''): never {
    $_SESSION = [];
    session_destroy();
    $qs = $msg ? '?error=' . urlencode($msg) : '';
    header('Location: ' . BASE_URL . '/auth/login.php' . $qs);
    exit;
}

function redirect(string $url): never {
    header('Location: ' . $url);
    exit;
}

// ── CSRF helpers ────────────────────────────────────────────────────────────
function csrf_token(): string {
    if (empty($_SESSION['csrf_token'])) {
        $_SESSION['csrf_token'] = bin2hex(random_bytes(32));
    }
    return $_SESSION['csrf_token'];
}

function csrf_verify(): void {
    $posted = $_POST['csrf_token'] ?? '';
    if (!hash_equals($_SESSION['csrf_token'] ?? '', $posted)) {
        http_response_code(419);
        die('CSRF token mismatch.');
    }
    // Rotate token after use
    unset($_SESSION['csrf_token']);
}

// ── flash messages ───────────────────────────────────────────────────────────
function flash_set(string $type, string $msg): void {
    $_SESSION['flash'] = ['type' => $type, 'msg' => $msg];
}

function flash_get(): ?array {
    $f = $_SESSION['flash'] ?? null;
    unset($_SESSION['flash']);
    return $f;
}