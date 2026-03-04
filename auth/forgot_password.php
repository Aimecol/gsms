<?php
// ──────────────────────────────────────────────────────────────────────────────
// auth/forgot_password.php
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

$msg    = '';
$isOk   = false;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();
    $email = strtolower(trim($_POST['email'] ?? ''));

    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
        $msg = 'Please enter a valid email address.';
    } else {
        $result = initiate_password_reset($email);
        // Always show success (anti-enumeration)
        $isOk = true;
        $msg  = 'If that email is in our system, a password reset link has been sent. Check your inbox.';

        // ── In production: send $result['token'] via email/SMS here ──
        // Example: mail($email, 'Reset your password', BASE_URL.'/auth/reset_password.php?token='.$result['token']);
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Forgot Password &mdash; <?= htmlspecialchars(APP_NAME) ?></title>
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=DM+Serif+Display:ital@0;1&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600&display=swap" rel="stylesheet">
<style>
:root{--ink:#0f1923;--paper:#f5f0e8;--accent:#c8522a;--accent2:#1a4a6b;--line:rgba(15,25,35,.12)}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'DM Sans',sans-serif;background:var(--paper);color:var(--ink);min-height:100vh;display:flex;align-items:center;justify-content:center;padding:2rem}
.card{width:100%;max-width:420px;background:#fff;border:1.5px solid var(--line);border-radius:12px;padding:2.5rem;box-shadow:0 8px 40px rgba(15,25,35,.08)}
.back-link{display:inline-flex;align-items:center;gap:.4rem;font-size:.82rem;color:var(--muted,rgba(15,25,35,.5));text-decoration:none;margin-bottom:1.5rem;transition:color .18s}
.back-link:hover{color:var(--ink)}
.icon-box{width:52px;height:52px;background:#fff0ee;border-radius:10px;display:flex;align-items:center;justify-content:center;margin-bottom:1.25rem}
h1{font-family:'DM Serif Display',serif;font-size:1.75rem;margin-bottom:.4rem}
.sub{font-size:.88rem;color:rgba(15,25,35,.5);margin-bottom:1.75rem;line-height:1.6}
.field-label{display:block;font-size:.78rem;font-weight:600;letter-spacing:.04em;text-transform:uppercase;color:rgba(15,25,35,.45);margin-bottom:.4rem}
.field-input{width:100%;padding:.78rem 1rem;border:1.5px solid var(--line);border-radius:6px;background:#fafaf8;font-size:.92rem;font-family:'DM Sans',sans-serif;color:var(--ink);outline:none;transition:border-color .18s,box-shadow .18s}
.field-input:focus{border-color:var(--accent2);box-shadow:0 0 0 3px rgba(26,74,107,.08);background:#fff}
.btn-primary{width:100%;margin-top:1.25rem;padding:.82rem;background:var(--ink);color:#fff;border:none;border-radius:6px;font-size:.92rem;font-weight:600;font-family:'DM Sans',sans-serif;cursor:pointer;transition:background .2s,box-shadow .2s}
.btn-primary:hover{background:var(--accent2);box-shadow:0 4px 16px rgba(26,74,107,.3)}
.btn-primary:disabled{opacity:.6;cursor:not-allowed}
.alert-ok{background:#edfaf3;border:1px solid #a3dfc1;border-radius:8px;padding:1rem;font-size:.86rem;color:#0c5c35;display:flex;align-items:flex-start;gap:.6rem;margin-top:1rem}
.alert-err{background:#fff0ee;border:1px solid #f5b8aa;border-radius:8px;padding:1rem;font-size:.86rem;color:#8b2500;display:flex;align-items:flex-start;gap:.6rem;margin-top:1rem}
.link-accent{color:var(--accent2);font-weight:500;text-decoration:none;font-size:.87rem}
.link-accent:hover{text-decoration:underline}
.fade-in{animation:fadeIn .35s ease both}
@keyframes fadeIn{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
.spinner{display:inline-block;width:15px;height:15px;border:2px solid rgba(255,255,255,.3);border-top-color:#fff;border-radius:50%;animation:spin .7s linear infinite;vertical-align:middle;margin-right:.4rem}
@keyframes spin{to{transform:rotate(360deg)}}
</style>
</head>
<body>
<div class="card fade-in">
  <a href="login.php" class="back-link">
    <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><path d="M9 11L5 7l4-4" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>
    Back to sign in
  </a>
  <div class="icon-box">
    <svg width="22" height="22" fill="none" viewBox="0 0 22 22" color="var(--accent)">
      <rect x="3" y="10" width="16" height="11" rx="2" stroke="currentColor" stroke-width="1.5"/>
      <path d="M7 10V7a4 4 0 018 0v3" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>
      <circle cx="11" cy="15.5" r="1.5" fill="currentColor"/>
    </svg>
  </div>
  <h1>Forgot password?</h1>
  <p class="sub">Enter your registered email address and we'll send you a link to reset your password.</p>

  <?php if ($msg && $isOk): ?>
  <div class="alert-ok">
    <svg width="16" height="16" style="flex-shrink:0;margin-top:1px" fill="none" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/><path d="M5 8l2.5 2.5L11 5.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>
    <?= htmlspecialchars($msg) ?>
  </div>
  <p style="text-align:center;margin-top:1.5rem;font-size:.87rem;color:rgba(15,25,35,.5)">
    <a href="login.php" class="link-accent">Return to sign in</a>
  </p>
  <?php else: ?>
    <?php if ($msg): ?>
    <div class="alert-err">
      <svg width="16" height="16" style="flex-shrink:0;margin-top:1px" fill="none" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/><path d="M8 4.5v4M8 10.5v.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>
      <?= htmlspecialchars($msg) ?>
    </div>
    <?php endif; ?>
    <form method="POST" id="fpForm">
      <input type="hidden" name="csrf_token" value="<?= csrf_token() ?>">
      <div>
        <label class="field-label" for="email">Email Address</label>
        <input type="email" id="email" name="email" class="field-input"
               placeholder="your@email.com"
               value="<?= htmlspecialchars($_POST['email'] ?? '') ?>"
               required autocomplete="email">
      </div>
      <button type="submit" class="btn-primary" id="fpBtn">Send Reset Link</button>
    </form>
    <p style="text-align:center;margin-top:1.5rem;font-size:.87rem;color:rgba(15,25,35,.5)">
      Remembered it? <a href="login.php" class="link-accent">Sign in</a>
    </p>
  <?php endif; ?>
</div>
<script>
document.getElementById('fpForm')?.addEventListener('submit', function() {
  const b = document.getElementById('fpBtn');
  b.disabled = true;
  b.innerHTML = '<span class="spinner"></span>Sending…';
});
</script>
</body>
</html>