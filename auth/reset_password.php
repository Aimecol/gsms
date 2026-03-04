<?php
// ──────────────────────────────────────────────────────────────────────────────
// auth/reset_password.php
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

$token  = trim($_GET['token'] ?? $_POST['token'] ?? '');
$error  = '';
$done   = false;

// Validate token exists and is not expired before showing form
if (!$token) {
    flash_set('error', 'Invalid reset link.');
    redirect(BASE_URL . '/auth/forgot_password.php');
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();
    $token = trim($_POST['token'] ?? '');
    $pass  = $_POST['password'] ?? '';
    $conf  = $_POST['password_confirm'] ?? '';

    if ($pass !== $conf) {
        $error = 'Passwords do not match.';
    } else {
        $result = complete_password_reset($token, $pass);
        if ($result['ok']) {
            flash_set('success', 'Password reset successfully. Please sign in with your new password.');
            redirect(BASE_URL . '/auth/login.php');
        } else {
            $error = $result['error'];
        }
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Reset Password &mdash; <?= htmlspecialchars(APP_NAME) ?></title>
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=DM+Serif+Display:ital@0;1&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600&display=swap" rel="stylesheet">
<style>
:root{--ink:#0f1923;--paper:#f5f0e8;--accent:#c8522a;--accent2:#1a4a6b;--line:rgba(15,25,35,.12)}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'DM Sans',sans-serif;background:var(--paper);color:var(--ink);min-height:100vh;display:flex;align-items:center;justify-content:center;padding:2rem}
.card{width:100%;max-width:420px;background:#fff;border:1.5px solid var(--line);border-radius:12px;padding:2.5rem;box-shadow:0 8px 40px rgba(15,25,35,.08)}
.icon-box{width:52px;height:52px;background:#e8f0f8;border-radius:10px;display:flex;align-items:center;justify-content:center;margin-bottom:1.25rem}
h1{font-family:'DM Serif Display',serif;font-size:1.75rem;margin-bottom:.4rem}
.sub{font-size:.88rem;color:rgba(15,25,35,.5);margin-bottom:1.75rem;line-height:1.6}
.field-label{display:block;font-size:.78rem;font-weight:600;letter-spacing:.04em;text-transform:uppercase;color:rgba(15,25,35,.45);margin-bottom:.4rem}
.field-wrap{margin-bottom:1.1rem;position:relative}
.field-input{width:100%;padding:.78rem 2.8rem .78rem 1rem;border:1.5px solid var(--line);border-radius:6px;background:#fafaf8;font-size:.92rem;font-family:'DM Sans',sans-serif;color:var(--ink);outline:none;transition:border-color .18s,box-shadow .18s}
.field-input:focus{border-color:var(--accent2);box-shadow:0 0 0 3px rgba(26,74,107,.08);background:#fff}
.toggle-pwd{position:absolute;right:.85rem;top:50%;transform:translateY(-50%);background:none;border:none;cursor:pointer;color:rgba(15,25,35,.35);padding:0}
.pwd-bar-track{height:4px;background:var(--line);border-radius:2px;overflow:hidden;margin:.4rem 0 .3rem}
.pwd-bar-fill{height:100%;border-radius:2px;transition:width .3s,background .3s;width:0}
.btn-primary{width:100%;margin-top:1.25rem;padding:.82rem;background:var(--ink);color:#fff;border:none;border-radius:6px;font-size:.92rem;font-weight:600;font-family:'DM Sans',sans-serif;cursor:pointer;transition:background .2s,box-shadow .2s}
.btn-primary:hover{background:var(--accent2);box-shadow:0 4px 16px rgba(26,74,107,.3)}
.btn-primary:disabled{opacity:.6;cursor:not-allowed}
.alert-err{background:#fff0ee;border:1px solid #f5b8aa;border-radius:8px;padding:.9rem 1rem;font-size:.86rem;color:#8b2500;margin-bottom:1.1rem;display:flex;align-items:flex-start;gap:.6rem}
.match-hint{font-size:.75rem;margin-top:.3rem}
.match-ok{color:#1a7a49}.match-bad{color:var(--accent)}
.spinner{display:inline-block;width:15px;height:15px;border:2px solid rgba(255,255,255,.3);border-top-color:#fff;border-radius:50%;animation:spin .7s linear infinite;vertical-align:middle;margin-right:.4rem}
@keyframes spin{to{transform:rotate(360deg)}}
.fade-in{animation:fadeIn .35s ease both}
@keyframes fadeIn{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
</style>
</head>
<body>
<div class="card fade-in">
  <div class="icon-box">
    <svg width="22" height="22" fill="none" viewBox="0 0 22 22" color="var(--accent2)">
      <path d="M15 9V7a4 4 0 00-8 0v2M6 9h10a2 2 0 012 2v7a2 2 0 01-2 2H6a2 2 0 01-2-2v-7a2 2 0 012-2z" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>
      <circle cx="11" cy="15" r="1.5" fill="currentColor"/>
    </svg>
  </div>
  <h1>Set new password</h1>
  <p class="sub">Your new password must be at least 8 characters and different from your previous one.</p>

  <?php if ($error): ?>
  <div class="alert-err">
    <svg width="16" height="16" style="flex-shrink:0;margin-top:1px" fill="none" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/><path d="M8 4.5v4M8 10.5v.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>
    <?= htmlspecialchars($error) ?>
  </div>
  <?php endif; ?>

  <form method="POST" id="rpForm">
    <input type="hidden" name="csrf_token" value="<?= csrf_token() ?>">
    <input type="hidden" name="token"      value="<?= htmlspecialchars($token) ?>">

    <div class="field-wrap">
      <label class="field-label" for="password">New Password</label>
      <input type="password" id="password" name="password" class="field-input"
             placeholder="Minimum 8 characters" required autocomplete="new-password"
             oninput="strength(this.value)">
      <button type="button" class="toggle-pwd" onclick="tp('password','e1')">
        <svg id="e1" width="15" height="15" fill="none" viewBox="0 0 16 16"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/></svg>
      </button>
      <div class="pwd-bar-track"><div class="pwd-bar-fill" id="bar"></div></div>
    </div>

    <div class="field-wrap">
      <label class="field-label" for="password_confirm">Confirm New Password</label>
      <input type="password" id="password_confirm" name="password_confirm" class="field-input"
             placeholder="Re-enter password" required autocomplete="new-password"
             oninput="matchChk()">
      <button type="button" class="toggle-pwd" onclick="tp('password_confirm','e2')">
        <svg id="e2" width="15" height="15" fill="none" viewBox="0 0 16 16"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/></svg>
      </button>
      <p class="match-hint" id="matchHint" style="display:none"></p>
    </div>

    <button type="submit" class="btn-primary" id="rpBtn">Reset Password</button>
  </form>
</div>
<script>
function strength(v) {
  const s = [/^.{8,}$/, /[A-Z]/, /[0-9]/, /[^A-Za-z0-9]/].filter(r=>r.test(v)).length;
  const b = document.getElementById('bar');
  b.style.width  = (s*25)+'%';
  b.style.background = ['#e74c3c','#e67e22','#f1c40f','#2ecc71'][s-1]||'#e74c3c';
}
function matchChk() {
  const h = document.getElementById('matchHint');
  const ok = document.getElementById('password').value === document.getElementById('password_confirm').value;
  h.style.display = document.getElementById('password_confirm').value ? 'block' : 'none';
  h.textContent = ok ? 'Passwords match.' : 'Passwords do not match.';
  h.className = 'match-hint ' + (ok ? 'match-ok' : 'match-bad');
}
function tp(id, eid) {
  const i=document.getElementById(id), ic=document.getElementById(eid);
  i.type = i.type==='password' ? 'text' : 'password';
  ic.innerHTML = i.type==='text'
    ? `<path d="M2 2l12 12M6.5 6.6A2 2 0 0110 9.5M4.2 4.3C2.5 5.5 1 8 1 8s2.5 5 7 5c1.4 0 2.7-.4 3.8-1M8 3c4.5 0 7 5 7 5s-.7 1.4-2 2.7" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/>`
    : `<path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/>`;
}
document.getElementById('rpForm').addEventListener('submit', function(e) {
  const p1=document.getElementById('password').value;
  const p2=document.getElementById('password_confirm').value;
  if (p1!==p2){e.preventDefault();return;}
  const b=document.getElementById('rpBtn');
  b.disabled=true; b.innerHTML='<span class="spinner"></span>Resetting…';
});
</script>
</body>
</html>