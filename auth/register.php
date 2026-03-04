<?php
// ──────────────────────────────────────────────────────────────────────────────
// auth/register.php  –  Multi-step registration (Steps 1–7 from guide)
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

if (!empty($_SESSION['token'])) {
    redirect(dashboard_url($_SESSION['role_slug'] ?? ''));
}

$campuses  = get_campuses();
$roles     = get_registrable_roles();
$doc_types = get_document_types();

$errors  = [];
$success = false;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_verify();

    $step = (int)($_POST['step'] ?? 1);

    if ($step === 1) {
        // Basic account + password
        if ($_POST['password'] !== $_POST['password_confirm']) {
            $errors[] = 'Passwords do not match.';
        } else {
            $result = register_user($_POST);
            if ($result['ok']) {
                // Step 7 – document upload (optional)
                $user_id = $result['user_id'];
                $doc_errors = [];

                if (!empty($_FILES['document']['name'][0])) {
                    foreach ($_FILES['document']['tmp_name'] as $i => $tmp) {
                        if ($tmp === '') continue;
                        $single_file = [
                            'name'     => $_FILES['document']['name'][$i],
                            'type'     => $_FILES['document']['type'][$i],
                            'tmp_name' => $tmp,
                            'error'    => $_FILES['document']['error'][$i],
                            'size'     => $_FILES['document']['size'][$i],
                        ];
                        $doc_type_id = (int)($_POST['doc_type_id'][$i] ?? 0);
                        $doc_number  = trim($_POST['doc_number'][$i] ?? '');
                        $issued      = $_POST['doc_issued'][$i] ?? null;
                        $expiry      = $_POST['doc_expiry'][$i] ?? null;
                        if ($doc_type_id) {
                            $dr = upload_user_document($user_id, $doc_type_id, $single_file, $doc_number, $issued, $expiry, $user_id);
                            if (!$dr['ok']) $doc_errors[] = $dr['error'];
                        }
                    }
                }

                flash_set('success', 'Account created! Please sign in.');
                redirect(BASE_URL . '/auth/login.php');
            } else {
                $errors = $result['errors'];
            }
        }
    }
}
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Create Account &mdash; <?= htmlspecialchars(APP_NAME) ?></title>
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=DM+Serif+Display:ital@0;1&family=DM+Sans:opsz,wght@9..40,300;9..40,400;9..40,500;9..40,600&display=swap" rel="stylesheet">
<style>
:root{--ink:#0f1923;--paper:#f5f0e8;--accent:#c8522a;--accent2:#1a4a6b;--line:rgba(15,25,35,.12);--muted:rgba(15,25,35,.45)}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'DM Sans',sans-serif;background:var(--paper);color:var(--ink);min-height:100vh}

/* Progress */
.progress-bar{background:var(--ink);padding:1.2rem 3rem;display:flex;align-items:center;justify-content:space-between;position:sticky;top:0;z-index:100}
.progress-logo{font-family:'DM Serif Display',serif;color:#fff;font-size:1.1rem;display:flex;align-items:center;gap:.6rem}
.progress-logo span{width:28px;height:28px;background:var(--accent);border-radius:3px;display:flex;align-items:center;justify-content:center;font-size:.8rem}
.steps-track{display:flex;align-items:center;gap:0}
.step-dot{display:flex;align-items:center;gap:0}
.dot{width:28px;height:28px;border-radius:50%;border:2px solid rgba(255,255,255,.25);display:flex;align-items:center;justify-content:center;font-size:.72rem;font-weight:600;color:rgba(255,255,255,.4);transition:all .25s}
.dot.active{border-color:var(--accent);background:var(--accent);color:#fff}
.dot.done{border-color:rgba(255,255,255,.5);background:rgba(255,255,255,.15);color:#fff}
.step-label{font-size:.72rem;color:rgba(255,255,255,.4);margin-left:.4rem;transition:color .25s}
.step-label.active{color:#fff}
.step-connector{width:32px;height:1px;background:rgba(255,255,255,.15);margin:0 .5rem}

/* Layout */
.reg-container{max-width:720px;margin:0 auto;padding:2.5rem 1.5rem 4rem}
.reg-header{margin-bottom:2rem}
.reg-header h1{font-family:'DM Serif Display',serif;font-size:2rem;margin-bottom:.3rem}
.reg-header p{color:var(--muted);font-size:.9rem}

/* Sections */
.section-card{background:#fff;border:1.5px solid var(--line);border-radius:10px;padding:1.75rem;margin-bottom:1.25rem}
.section-title{font-size:.72rem;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);margin-bottom:1.25rem;display:flex;align-items:center;gap:.6rem}
.section-title::after{content:'';flex:1;height:1px;background:var(--line)}

/* Grid */
.form-grid{display:grid;gap:1rem}
.col-2{grid-template-columns:1fr 1fr}
.col-3{grid-template-columns:1fr 1fr 1fr}
@media(max-width:560px){.col-2,.col-3{grid-template-columns:1fr}}

/* Fields */
.field-wrap{position:relative}
.field-label{display:block;font-size:.78rem;font-weight:600;letter-spacing:.04em;text-transform:uppercase;color:var(--muted);margin-bottom:.4rem}
.field-label .req{color:var(--accent)}
.field-input,.field-select,.field-textarea{width:100%;padding:.72rem .95rem;border:1.5px solid var(--line);border-radius:6px;background:#fafaf8;font-size:.9rem;font-family:'DM Sans',sans-serif;color:var(--ink);outline:none;transition:border-color .18s,box-shadow .18s}
.field-input:focus,.field-select:focus,.field-textarea:focus{border-color:var(--accent2);box-shadow:0 0 0 3px rgba(26,74,107,.08);background:#fff}
.field-hint{font-size:.75rem;color:var(--muted);margin-top:.3rem}
.field-icon-wrap{position:relative}
.field-icon-wrap .field-input{padding-right:2.75rem}
.field-icon-wrap .toggle-pwd{position:absolute;right:.85rem;top:50%;transform:translateY(-50%);background:none;border:none;color:var(--muted);cursor:pointer;padding:0}

/* Password strength */
.pwd-strength{margin-top:.4rem}
.pwd-bar-track{height:4px;background:var(--line);border-radius:2px;overflow:hidden;margin-bottom:.3rem}
.pwd-bar-fill{height:100%;border-radius:2px;transition:width .3s,background .3s;width:0}
.pwd-hint-list{display:flex;gap:.6rem;flex-wrap:wrap}
.pwd-rule{font-size:.72rem;color:var(--muted);display:flex;align-items:center;gap:.3rem}
.pwd-rule.ok{color:#1a7a49}
.pwd-rule svg{width:10px;height:10px}

/* Alerts */
.alert-error{background:#fff0ee;border:1px solid #f5b8aa;border-radius:8px;padding:1rem 1.1rem;font-size:.86rem;color:#8b2500;margin-bottom:1.5rem}
.alert-error ul{margin-top:.4rem;padding-left:1.2rem}
.alert-error li{margin-bottom:.2rem}

/* Document upload */
.doc-upload-area{border:2px dashed var(--line);border-radius:8px;padding:1.5rem;text-align:center;cursor:pointer;transition:border-color .18s,background .18s;position:relative}
.doc-upload-area:hover{border-color:var(--accent2);background:rgba(26,74,107,.03)}
.doc-upload-area input[type=file]{position:absolute;inset:0;opacity:0;cursor:pointer}
.doc-row{display:grid;grid-template-columns:1fr 1fr auto;gap:.75rem;align-items:end;padding:.75rem;background:#fafaf8;border:1px solid var(--line);border-radius:6px;margin-bottom:.6rem}
.doc-remove{background:none;border:1px solid #f5b8aa;color:#c8522a;border-radius:4px;padding:.35rem .6rem;cursor:pointer;font-size:.8rem;white-space:nowrap;font-family:'DM Sans',sans-serif}
.doc-remove:hover{background:#fff0ee}

/* Submit */
.form-footer{display:flex;align-items:center;justify-content:space-between;margin-top:1.5rem;padding-top:1.5rem;border-top:1px solid var(--line)}
.btn-primary{padding:.82rem 2rem;background:var(--ink);color:#fff;border:none;border-radius:6px;font-size:.92rem;font-weight:600;font-family:'DM Sans',sans-serif;cursor:pointer;transition:background .2s,box-shadow .2s;display:inline-flex;align-items:center;gap:.5rem}
.btn-primary:hover{background:var(--accent2);box-shadow:0 4px 16px rgba(26,74,107,.3)}
.btn-primary:disabled{opacity:.6;cursor:not-allowed}
.btn-ghost{padding:.82rem 1.5rem;background:transparent;color:var(--muted);border:1.5px solid var(--line);border-radius:6px;font-size:.88rem;font-weight:500;font-family:'DM Sans',sans-serif;cursor:pointer;text-decoration:none;display:inline-flex;align-items:center;gap:.4rem}
.btn-ghost:hover{border-color:var(--ink);color:var(--ink)}

.link-accent{color:var(--accent2);font-weight:500;text-decoration:none}
.link-accent:hover{text-decoration:underline}

.spinner{display:inline-block;width:15px;height:15px;border:2px solid rgba(255,255,255,.3);border-top-color:#fff;border-radius:50%;animation:spin .7s linear infinite}
@keyframes spin{to{transform:rotate(360deg)}}
.fade-in{animation:fadeIn .35s ease both}
@keyframes fadeIn{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}

/* Optional badge */
.badge-optional{font-size:.68rem;font-weight:500;background:rgba(15,25,35,.07);color:var(--muted);padding:.15rem .45rem;border-radius:3px;text-transform:none;letter-spacing:0;margin-left:.4rem}
</style>
</head>
<body>

<!-- PROGRESS BAR -->
<div class="progress-bar">
  <div class="progress-logo">
    <span>S</span><?= htmlspecialchars(APP_NAME) ?>
  </div>
  <div class="steps-track">
    <div class="step-dot">
      <div class="dot active" id="dot1">1</div>
      <span class="step-label active" id="lbl1">Account</span>
    </div>
    <div class="step-connector"></div>
    <div class="step-dot">
      <div class="dot" id="dot2">2</div>
      <span class="step-label" id="lbl2">Profile</span>
    </div>
    <div class="step-connector"></div>
    <div class="step-dot">
      <div class="dot" id="dot3">3</div>
      <span class="step-label" id="lbl3">Documents</span>
    </div>
  </div>
</div>

<!-- MAIN FORM -->
<div class="reg-container">
  <div class="reg-header fade-in">
    <h1>Create your account</h1>
    <p>Fill in the details below. All sections marked <span style="color:var(--accent)">*</span> are required.</p>
  </div>

  <?php if ($errors): ?>
  <div class="alert-error fade-in">
    <strong>Please fix the following errors:</strong>
    <ul><?php foreach ($errors as $e): ?><li><?= htmlspecialchars($e) ?></li><?php endforeach; ?></ul>
  </div>
  <?php endif; ?>

  <form method="POST" enctype="multipart/form-data" id="regForm" autocomplete="on" novalidate>
    <input type="hidden" name="csrf_token" value="<?= csrf_token() ?>">
    <input type="hidden" name="step" value="1">

    <!-- ── STEP 1 : Account credentials ───────────────────────────────── -->
    <div id="step1" class="fade-in">

      <div class="section-card">
        <div class="section-title">
          <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><rect x="1" y="1" width="12" height="12" rx="2" stroke="currentColor" stroke-width="1.3"/><path d="M4 7h6M4 4.5h6M4 9.5h4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/></svg>
          Campus &amp; Role
        </div>
        <div class="form-grid col-2">
          <div>
            <label class="field-label" for="campus_id">Campus <span class="req">*</span></label>
            <select id="campus_id" name="campus_id" class="field-select" required>
              <option value="">Select campus&hellip;</option>
              <?php foreach ($campuses as $c): ?>
              <option value="<?= $c['id'] ?>" <?= (($_POST['campus_id'] ?? '') == $c['id'] ? 'selected' : '') ?>>
                <?= htmlspecialchars($c['name']) ?>
              </option>
              <?php endforeach; ?>
            </select>
          </div>
          <div>
            <label class="field-label" for="role_id">Role <span class="req">*</span></label>
            <select id="role_id" name="role_id" class="field-select" required>
              <option value="">Select role&hellip;</option>
              <?php foreach ($roles as $r): ?>
              <option value="<?= $r['id'] ?>" <?= (($_POST['role_id'] ?? '') == $r['id'] ? 'selected' : '') ?>>
                <?= htmlspecialchars($r['name']) ?>
              </option>
              <?php endforeach; ?>
            </select>
          </div>
        </div>
      </div>

      <div class="section-card">
        <div class="section-title">
          <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><circle cx="7" cy="5" r="2.5" stroke="currentColor" stroke-width="1.3"/><path d="M2 12c0-2.76 2.24-5 5-5s5 2.24 5 5" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/></svg>
          Personal Information
        </div>
        <div class="form-grid col-3">
          <div>
            <label class="field-label" for="first_name">First Name <span class="req">*</span></label>
            <input type="text" id="first_name" name="first_name" class="field-input"
                   placeholder="Jane" value="<?= htmlspecialchars($_POST['first_name'] ?? '') ?>" required>
          </div>
          <div>
            <label class="field-label" for="middle_name">Middle Name <span class="badge-optional">optional</span></label>
            <input type="text" id="middle_name" name="middle_name" class="field-input"
                   placeholder="Mary" value="<?= htmlspecialchars($_POST['middle_name'] ?? '') ?>">
          </div>
          <div>
            <label class="field-label" for="last_name">Last Name <span class="req">*</span></label>
            <input type="text" id="last_name" name="last_name" class="field-input"
                   placeholder="Doe" value="<?= htmlspecialchars($_POST['last_name'] ?? '') ?>" required>
          </div>
        </div>
        <div class="form-grid col-2" style="margin-top:1rem">
          <div>
            <label class="field-label" for="gender">Gender</label>
            <select id="gender" name="gender" class="field-select">
              <option value="">Prefer not to say</option>
              <option value="male"   <?= (($_POST['gender'] ?? '') === 'male'   ? 'selected':'') ?>>Male</option>
              <option value="female" <?= (($_POST['gender'] ?? '') === 'female' ? 'selected':'') ?>>Female</option>
              <option value="other"  <?= (($_POST['gender'] ?? '') === 'other'  ? 'selected':'') ?>>Other</option>
            </select>
          </div>
          <div>
            <label class="field-label" for="date_of_birth">Date of Birth <span class="badge-optional">optional</span></label>
            <input type="date" id="date_of_birth" name="date_of_birth" class="field-input"
                   max="<?= date('Y-m-d') ?>" value="<?= htmlspecialchars($_POST['date_of_birth'] ?? '') ?>">
          </div>
        </div>
      </div>

      <div class="section-card">
        <div class="section-title">
          <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><path d="M2 3.5h10v7a1 1 0 01-1 1H3a1 1 0 01-1-1v-7z" stroke="currentColor" stroke-width="1.3"/><path d="M2 3.5l5 4 5-4" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/></svg>
          Contact &amp; Credentials
        </div>
        <div class="form-grid col-2">
          <div>
            <label class="field-label" for="email">Email Address <span class="req">*</span></label>
            <input type="email" id="email" name="email" class="field-input"
                   placeholder="jane@school.edu"
                   value="<?= htmlspecialchars($_POST['email'] ?? '') ?>" required autocomplete="email">
          </div>
          <div>
            <label class="field-label" for="phone">Phone Number <span class="req">*</span></label>
            <input type="tel" id="phone" name="phone" class="field-input"
                   placeholder="+250 788 123 456"
                   value="<?= htmlspecialchars($_POST['phone'] ?? '') ?>" required autocomplete="tel">
          </div>
        </div>
        <div class="form-grid col-2" style="margin-top:1rem">
          <div>
            <label class="field-label" for="password">Password <span class="req">*</span></label>
            <div class="field-icon-wrap">
              <input type="password" id="password" name="password" class="field-input"
                     placeholder="Min. 8 characters" required autocomplete="new-password"
                     oninput="checkStrength(this.value)">
              <button type="button" class="toggle-pwd" onclick="togglePass('password','eye1')">
                <svg id="eye1" width="15" height="15" fill="none" viewBox="0 0 16 16"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/></svg>
              </button>
            </div>
            <div class="pwd-strength">
              <div class="pwd-bar-track"><div class="pwd-bar-fill" id="pwdBar"></div></div>
              <div class="pwd-hint-list">
                <span class="pwd-rule" id="r8"><svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/></svg> 8+ chars</span>
                <span class="pwd-rule" id="rUC"><svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/></svg> Uppercase</span>
                <span class="pwd-rule" id="rN"><svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/></svg> Number</span>
                <span class="pwd-rule" id="rSp"><svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/></svg> Symbol</span>
              </div>
            </div>
          </div>
          <div>
            <label class="field-label" for="password_confirm">Confirm Password <span class="req">*</span></label>
            <div class="field-icon-wrap">
              <input type="password" id="password_confirm" name="password_confirm" class="field-input"
                     placeholder="Re-enter password" required autocomplete="new-password"
                     oninput="checkMatch()">
              <button type="button" class="toggle-pwd" onclick="togglePass('password_confirm','eye2')">
                <svg id="eye2" width="15" height="15" fill="none" viewBox="0 0 16 16"><path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/></svg>
              </button>
            </div>
            <p class="field-hint" id="matchHint" style="display:none"></p>
          </div>
        </div>
      </div>

      <!-- ── STEP 7 : Document Upload (optional) ──────────────────────── -->
      <div class="section-card">
        <div class="section-title">
          <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><path d="M3 1h6l3 3v9H3V1z" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/><path d="M9 1v3h3" stroke="currentColor" stroke-width="1.3" stroke-linejoin="round"/><path d="M5 6h4M5 8.5h4M5 11h2" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/></svg>
          Identity Documents <span class="badge-optional">optional</span>
        </div>
        <p style="font-size:.82rem;color:var(--muted);margin-bottom:1rem">
          Upload supporting documents (passport, national ID, etc.). PDF, JPEG, PNG accepted. Max 5 MB each.
        </p>

        <div id="docList"></div>
        <button type="button" class="btn-ghost" style="font-size:.82rem;padding:.55rem 1rem" onclick="addDocRow()">
          <svg width="13" height="13" fill="none" viewBox="0 0 14 14"><path d="M7 2v10M2 7h10" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>
          Add Document
        </button>
      </div>

    </div>
    <!-- / step1 -->

    <!-- FORM FOOTER -->
    <div class="form-footer">
      <a href="login.php" class="btn-ghost">
        <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><path d="M9 11L5 7l4-4" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>
        Back to login
      </a>
      <button type="submit" class="btn-primary" id="submitBtn">
        Create Account
        <svg width="14" height="14" fill="none" viewBox="0 0 14 14"><path d="M5 3l4 4-4 4" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>
      </button>
    </div>

    <p style="text-align:center;margin-top:1rem;font-size:.8rem;color:var(--muted)">
      Already have an account? <a href="login.php" class="link-accent">Sign in</a>
    </p>
  </form>
</div>

<!-- Document type options rendered as JS variable -->
<script>
const DOC_TYPES = <?= json_encode($doc_types) ?>;
let docIndex = 0;

function addDocRow() {
  const list = document.getElementById('docList');
  const idx  = docIndex++;
  const opts = DOC_TYPES.map(t => `<option value="${t.id}">${t.name}</option>`).join('');
  const row  = document.createElement('div');
  row.className = 'doc-row fade-in';
  row.id = `doc-${idx}`;
  row.innerHTML = `
    <div>
      <label class="field-label" style="font-size:.72rem">Document Type</label>
      <select name="doc_type_id[]" class="field-select" style="font-size:.83rem;padding:.55rem .8rem">
        <option value="">Select type…</option>${opts}
      </select>
    </div>
    <div>
      <label class="field-label" style="font-size:.72rem">Document Number</label>
      <input type="text" name="doc_number[]" class="field-input" style="font-size:.83rem;padding:.55rem .8rem" placeholder="e.g. P1234567">
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:.5rem;margin-top:.5rem">
        <div>
          <label class="field-label" style="font-size:.68rem">Issued</label>
          <input type="date" name="doc_issued[]" class="field-input" style="font-size:.8rem;padding:.45rem .7rem">
        </div>
        <div>
          <label class="field-label" style="font-size:.68rem">Expiry</label>
          <input type="date" name="doc_expiry[]" class="field-input" style="font-size:.8rem;padding:.45rem .7rem">
        </div>
      </div>
    </div>
    <div>
      <label class="field-label" style="font-size:.72rem">File</label>
      <div class="doc-upload-area" style="padding:.75rem;min-height:unset">
        <svg width="20" height="20" fill="none" viewBox="0 0 20 20" style="color:var(--muted);margin-bottom:.25rem"><path d="M10 3v10M6 7l4-4 4 4" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/><path d="M4 16h12" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>
        <p style="font-size:.72rem;color:var(--muted)">Click to upload</p>
        <input type="file" name="document[]" accept=".pdf,.jpg,.jpeg,.png,.webp" onchange="showFileName(this)">
      </div>
      <p class="field-hint" id="fname-${idx}" style="font-size:.72rem"></p>
      <button type="button" class="doc-remove" style="margin-top:.4rem;width:100%" onclick="removeDoc(${idx})">Remove</button>
    </div>
  `;
  list.appendChild(row);
}

function removeDoc(idx) {
  const el = document.getElementById(`doc-${idx}`);
  if (el) el.remove();
}

function showFileName(input) {
  const p = input.closest('.doc-row').querySelector('[id^="fname-"]');
  if (p && input.files[0]) p.textContent = '✓ ' + input.files[0].name;
}

// Password strength
function checkStrength(val) {
  const rules = {r8:/^.{8,}$/, rUC:/[A-Z]/, rN:/[0-9]/, rSp:/[^A-Za-z0-9]/};
  let score = 0;
  for (const [id, rx] of Object.entries(rules)) {
    const el = document.getElementById(id);
    const ok = rx.test(val);
    el.classList.toggle('ok', ok);
    el.innerHTML = ok
      ? `<svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/><path d="M3 5l1.5 1.5L7 3.5" stroke="currentColor" stroke-width="1.2" stroke-linecap="round"/></svg> ` + el.textContent.replace(/^[\s\S]{2}/,'')
      : `<svg viewBox="0 0 10 10" fill="none"><circle cx="5" cy="5" r="4" stroke="currentColor"/></svg> ` + el.textContent.replace(/^[\s\S]{2}/,'');
    if (ok) score++;
  }
  const bar = document.getElementById('pwdBar');
  const colours = ['#e74c3c','#e67e22','#f1c40f','#2ecc71'];
  bar.style.width = (score * 25) + '%';
  bar.style.background = colours[score - 1] || '#e74c3c';
}

function checkMatch() {
  const p1 = document.getElementById('password').value;
  const p2 = document.getElementById('password_confirm').value;
  const hint = document.getElementById('matchHint');
  hint.style.display = p2 ? 'block' : 'none';
  if (p2 && p1 !== p2) {
    hint.textContent = 'Passwords do not match.';
    hint.style.color = 'var(--accent)';
  } else if (p2) {
    hint.textContent = 'Passwords match.';
    hint.style.color = '#1a7a49';
  }
}

function togglePass(inputId, iconId) {
  const inp = document.getElementById(inputId);
  const ico = document.getElementById(iconId);
  inp.type = inp.type === 'password' ? 'text' : 'password';
  ico.innerHTML = inp.type === 'text'
    ? `<path d="M2 2l12 12M6.5 6.6A2 2 0 0110 9.5M4.2 4.3C2.5 5.5 1 8 1 8s2.5 5 7 5c1.4 0 2.7-.4 3.8-1M8 3c4.5 0 7 5 7 5s-.7 1.4-2 2.7" stroke="currentColor" stroke-width="1.3" stroke-linecap="round"/>`
    : `<path d="M1 8s2.5-5 7-5 7 5 7 5-2.5 5-7 5-7-5-7-5z" stroke="currentColor" stroke-width="1.3"/><circle cx="8" cy="8" r="2" stroke="currentColor" stroke-width="1.3"/>`;
}

// Submit spinner
document.getElementById('regForm').addEventListener('submit', function(e) {
  const p1 = document.getElementById('password').value;
  const p2 = document.getElementById('password_confirm').value;
  if (p1 !== p2) { e.preventDefault(); return; }
  const b = document.getElementById('submitBtn');
  b.disabled = true;
  b.innerHTML = '<span class="spinner"></span> Creating account…';
});
</script>
</body>
</html>