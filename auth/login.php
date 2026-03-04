<?php
// ──────────────────────────────────────────────────────────────────────────────
// auth/login.php
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

// Already logged in -> go to dashboard
if (!empty($_SESSION['token'])) {
    redirect(dashboard_url($_SESSION['role_slug'] ?? ''));
}

$error   = '';
$success = '';
$flash   = flash_get();
if ($flash) {
    if ($flash['type'] === 'success') $success = $flash['msg'];
    else                              $error   = $flash['msg'];
}
if (!empty($_GET['error'])) $error = htmlspecialchars($_GET['error']);

// ── POST handler ──────────────────────────────────────────────────────────────
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();

    $identifier = trim($_POST['identifier'] ?? '');
    $password   = $_POST['password'] ?? '';

    if (!$identifier || !$password) {
        $error = 'Please enter your email/phone and password.';
    } else {
        $result = attempt_login($identifier, $password, get_client_ip(), get_user_agent());

        if ($result['ok']) {
            $user  = $result['user'];
            $token = $result['token'];

            $_SESSION['user_id']   = $user['id'];
            $_SESSION['full_name'] = $user['full_name'];
            $_SESSION['role_slug'] = $user['role_slug'];
            $_SESSION['role_name'] = $user['role_name'];
            $_SESSION['campus_id'] = $user['campus_id'];
            $_SESSION['token']     = $token;

            $next = filter_var($_GET['next'] ?? '', FILTER_SANITIZE_URL);
            redirect($next ?: dashboard_url($user['role_slug']));
        } else {
            $error = $result['error'] ?? 'Login failed.';
        }
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Sign In &mdash; <?= htmlspecialchars(APP_NAME) ?></title>
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=DM+Serif+Display:ital@0;1&family=DM+Sans:opsz,wght@9..40,300;9..40,400;9..40,500;9..40,600&display=swap" rel="stylesheet">
<style>
:root{--ink:#0f1923;--paper:#f5f0e8;--accent:#c8522a;--accent2:#1a4a6b;--line:rgba(15,25,35,.12)}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'DM Sans',sans-serif;background:var(--paper);color:var(--ink);min-height:100vh;display:flex}

.panel-left{width:52%;background:var(--ink);position:relative;overflow:hidden;display:flex;flex-direction:column;justify-content:space-between;padding:3rem}
.panel-left::before{content:'';position:absolute;inset:0;background:radial-gradient(ellipse 80% 60% at 20% 110%,#c8522a33 0%,transparent 60%),radial-gradient(ellipse 60% 80% at 90% 10%,#1a4a6b44 0%,transparent 55%)}
.grid-overlay{position:absolute;inset:0;background-image:linear-gradient(rgba(255,255,255,.04) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.04) 1px,transparent 1px);background-size:60px 60px}
.logo-mark{position:relative;z-index:2;width:52px;height:52px;background:var(--accent);border-radius:4px;display:flex;align-items:center;justify-content:center;font-family:'DM Serif Display',serif;color:#fff;font-size:1.5rem;letter-spacing:-1px;box-shadow:4px 4px 0 rgba(200,82,42,.3)}
.panel-headline{position:relative;z-index:2}
.panel-headline h1{font-family:'DM Serif Display',serif;color:#fff;font-size:clamp(2rem,3.5vw,3rem);line-height:1.1;margin-bottom:1rem}
.panel-headline h1 em{color:var(--accent);font-style:italic}
.panel-headline p{color:rgba(255,255,255,.55);font-size:.9rem;line-height:1.7;max-width:340px}
.feature-list{position:relative;z-index:2}
.feature-item{display:flex;align-items:center;gap:.75rem;padding:.6rem 0;border-top:1px solid rgba(255,255,255,.08);color:rgba(255,255,255,.65);font-size:.82rem}
.feature-item svg{flex-shrink:0;color:var(--accent)}

.panel-right{flex:1;display:flex;align-items:center;justify-content:center;padding:3rem 2rem}
.form-card{width:100%;max-width:420px}
.form-title{font-family:'DM Serif Display',serif;font-size:1.9rem;margin-bottom:.3rem}
.form-sub{color:rgba(15,25,35,.5);font-size:.88rem;margin-bottom:2rem}

.field-wrap{position:relative;margin-bottom:1.25rem}
.field-label{display:block;font-size:.78rem;font-weight:600;letter-spacing:.04em;text-transform:uppercase;color:rgba(15,25,35,.5);margin-bottom:.45rem}
.field-input{width:100%;padding:.8rem 1rem .8rem 2.75rem;border:1.5px solid var(--line);border-radius:6px;background:#fff;font-size:.92rem;font-family:'DM Sans',sans-serif;color:var(--ink);outline:none;transition:border-color .18s,box-shadow .18s}
.field-input:focus{border-color:var(--accent2);box-shadow:0 0 0 3px rgba(26,74,107,.1)}
.field-icon{position:absolute;left:.85rem;top:50%;transform:translateY(-50%);color:rgba(15,25,35,.3);pointer-events:none}
.field-icon-right{position:absolute;right:.85rem;top:50%;transform:translateY(-50%);color:rgba(15,25,35,.3);cursor:pointer;background:none;border:none;padding:0}

.alert-error{background:#fff0ee;border:1px solid #f5b8aa;border-radius:6px;padding:.8rem 1rem;font-size:.85rem;color:#8b2500;margin-bottom:1.25rem;display:flex;align-items:flex-start;gap:.6rem}
.alert-success{background:#edfaf3;border:1px solid #a3dfc1;border-radius:6px;padding:.8rem 1rem;font-size:.85rem;color:#0c5c35;margin-bottom:1.25rem;display:flex;align-items:flex-start;gap:.6rem}

.btn-primary{width:100%;padding:.85rem;background:var(--ink);color:#fff;border:none;border-radius:6px;font-size:.92rem;font-weight:600;font-family:'DM Sans',sans-serif;cursor:pointer;transition:background .2s,transform .1s,box-shadow .2s;position:relative;overflow:hidden}
.btn-primary:hover{background:var(--accent2);box-shadow:0 4px 16px rgba(26,74,107,.3)}
.btn-primary:active{transform:scale(.99)}
.btn-primary:disabled{opacity:.6;cursor:not-allowed}
.btn-outline{width:100%;padding:.75rem;background:transparent;color:var(--ink);border:1.5px solid var(--line);border-radius:6px;font-size:.88rem;font-weight:500;font-family:'DM Sans',sans-serif;cursor:pointer;transition:border-color .18s,background .18s;display:flex;align-items:center;justify-content:center;gap:.6rem;text-decoration:none}
.btn-outline:hover{border-color:var(--ink);background:rgba(15,25,35,.04)}

.divider{display:flex;align-items:center;gap:1rem;margin:1.5rem 0;color:rgba(15,25,35,.3);font-size:.8rem}
.divider::before,.divider::after{content:'';flex:1;height:1px;background:var(--line)}
.link-accent{color:var(--accent2);font-weight:500;text-decoration:none;font-size:.87rem}
.link-accent:hover{text-decoration:underline}

.spinner{display:inline-block;width:16px;height:16px;border:2px solid rgba(255,255,255,.3);border-top-color:#fff;border-radius:50%;animation:spin .7s linear infinite;vertical-align:middle;margin-right:.5rem}
@keyframes spin{to{transform:rotate(360deg)}}
.fade-in{animation:fadeIn .4s ease both}
@keyframes fadeIn{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}

@media(max-width:768px){.panel-left{display:none}.panel-right{padding:2rem 1.25rem}}
</style>
</head>
<body>

<!-- LEFT PANEL -->
<div class="panel-left">
  <div class="grid-overlay"></div>
  <div class="logo-mark">S</div>
  <div class="panel-headline">
    <h1>Manage your school<br>with <em>precision.</em></h1>
    <p>One unified platform for students, teachers, parents, and administrators across all campuses.</p>
  </div>
  <div class="feature-list">
    <?php foreach ([
      'Attendance tracking with biometric & QR support',
      'Real-time fee collection & financial reports',
      'Automated report cards & exam analytics',
      'Parent portal with live notifications',
      'Timetable, transport & hostel management',
    ] as $f): ?>
    <div class="feature-item">
      <svg width="16" height="16" fill="none" viewBox="0 0 16 16">
        <circle cx="8" cy="8" r="7.5" stroke="currentColor" stroke-opacity=".4"/>
        <path d="M5 8l2.5 2.5L11 5.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
      </svg>
      <?= htmlspecialchars($f) ?>
    </div>
    <?php endforeach; ?>
  </div>
</div>

<!-- RIGHT PANEL -->
<div class="panel-right">
  <div class="form-card fade-in">
    <p style="margin-bottom:.5rem;font-size:.75rem;font-weight:600;letter-spacing:.08em;text-transform:uppercase;color:rgba(15,25,35,.35)"><?= htmlspecialchars(APP_NAME) ?></p>
    <h2 class="form-title">Welcome back</h2>
    <p class="form-sub">Sign in with your email address or phone number.</p>

    <?php if ($error): ?>
    <div class="alert-error">
      <svg width="16" height="16" style="flex-shrink:0;margin-top:1px" fill="none" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/><path d="M8 4.5v4M8 10.5v.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>
      <?= htmlspecialchars($error) ?>
    </div>
    <?php endif; ?>
    <?php if ($success): ?>
    <div class="alert-success">
      <svg width="16" height="16" style="flex-shrink:0;margin-top:1px" fill="none" viewBox="0 0 16 16"><circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/><path d="M5 8l2.5 2.5L11 5.5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>
      <?= htmlspecialchars($success) ?>
    </div>
    <?php endif; ?>

    <form method="POST" id="loginForm" autocomplete="on">
      <input type="hidden" name="csrf_token" value="<?= csrf_token() ?>">

      <div class="field-wrap">
        <label class="field-label" for="identifier">Email or Phone</label>
        <span class="field-icon"><svg width="16" height="16" fill="none" viewBox="0 0 16 16"><path d="M2 4h12v8a1 1 0 01-1 1H3a1 1 0 01-1-1V4z" stroke="currentColor" stroke-width="1.3"/><path d="M2 4l6 5 6-5" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/></svg></span>
        <input type="text" id="identifier" name="identifier" class="field-input"
               placeholder="admin@school.edu or +250788..."
               value="<?= htmlspecialchars($_POST['identifier'] ?? '') ?>"
               autocomplete="username" required>
      </div>

      <div class="field-wrap">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:.45rem">
          <label class="field-label" for="password" style="margin-bottom:0">Password</label>
          <a href="forgot_password.php" class="link-accent" style="font-size:.78rem">Forgot password?</a>
        </div>
        <span class="field-icon"><svg width="16" height="16" fill="none" viewBox="0 0 16 16"><rect x="3" y="7" width="10" height="7" rx="1.5" stroke="currentColor" stroke-width="1.3"/><path d="M5 7V5.5a3 3 0 016 0V7" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/></svg></span>
        <input type="password" id="password" name="password" class="field-input"
               placeholder="Enter your password" autocomplete="current-password" required>
        <button type="button" class="field-icon-right" onclick="togglePwd()" title="Toggle password">
          <svg id="eyeIcon" width="16" height="16" fill="none" viewBox="0 0 16 16"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/></svg>
        </button>
      </div>

      <div style="display:flex;align-items:center;gap:.5rem;margin-bottom:1.5rem">
        <input type="checkbox" id="remember" name="remember" value="1" style="width:15px;height:15px;accent-color:var(--accent2)">
        <label for="remember" style="font-size:.85rem;color:rgba(15,25,35,.6);cursor:pointer">Keep me signed in on this device</label>
      </div>

      <button type="submit" class="btn-primary" id="submitBtn">Sign In</button>
    </form>

    <div class="divider">or</div>
    <div style="text-align:center;font-size:.87rem;color:rgba(15,25,35,.55)">
      Don't have an account?
      <a href="register.php" class="link-accent" style="margin-left:.25rem">Create account</a>
    </div>
    <div style="text-align:center;margin-top:2.5rem;font-size:.75rem;color:rgba(15,25,35,.3)">Protected by role-based access control &amp; session security</div>
  </div>
</div>

<script>
function togglePwd() {
  const p = document.getElementById('password');
  const i = document.getElementById('eyeIcon');
  p.type = p.type === 'password' ? 'text' : 'password';
  i.innerHTML = p.type === 'text'
    ? `<path d="M2 2l12 12M6.5 6.6A2 2 0 0110 9.5M4.2 4.3C2.5 5.5 1 8 1 8s2.5 5 7 5c1.4 0 2.7-.4 3.8-1M8 3c4.5 0 7 5 7 5s-.7 1.4-2 2.7" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/>`
    : `<path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/>`;
}
document.getElementById('loginForm').addEventListener('submit', function() {
  const b = document.getElementById('submitBtn');
  b.disabled = true;
  b.innerHTML = '<span class="spinner"></span>Signing in&hellip;';
});
</script>
</body>
</html>