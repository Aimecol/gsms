<?php
// ──────────────────────────────────────────────────────────────────────────────
// dashboard/index.php  –  Example protected page
// Shows how to use auth_required() and require_permission() on any page.
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

// STEP 1: Validate session via fn_is_session_valid() – required on every page
auth_required();

// STEP 2: Check a specific permission via fn_user_has_permission()
// Uncomment the line below to gate this page to users with 'dashboard.view'
// require_permission('dashboard.view');

// Pull live user data using vw_users_full view
$db      = db();
$user_id = (int)$_SESSION['user_id'];

$stmt = $db->prepare("
    SELECT u.*, fn_user_full_name(u.user_id) AS full_name, fn_user_role_slug(u.user_id) AS role_slug
    FROM   vw_users_full u
    WHERE  u.user_id = ?
");
$stmt->bind_param('i', $user_id);
$stmt->execute();
$user = $stmt->get_result()->fetch_assoc();
$stmt->close();
?>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Dashboard &mdash; <?= htmlspecialchars(APP_NAME) ?></title>
<script src="https://cdn.tailwindcss.com"></script>
<link href="https://fonts.googleapis.com/css2?family=DM+Serif+Display:ital@0;1&family=DM+Sans:opsz,wght@9..40,400;9..40,500;9..40,600&display=swap" rel="stylesheet">
</head>
<body style="font-family:'DM Sans',sans-serif;background:#f5f0e8;min-height:100vh">

<?php include __DIR__ . '/../partials/auth_header.php'; ?>

<main style="max-width:900px;margin:2.5rem auto;padding:0 1.5rem">
  <h1 style="font-family:'DM Serif Display',serif;font-size:1.8rem;margin-bottom:.5rem">
    Welcome back, <?= htmlspecialchars($user['full_name'] ?? 'User') ?>
  </h1>
  <p style="color:rgba(15,25,35,.5);font-size:.9rem;margin-bottom:2rem">
    Signed in as <strong><?= htmlspecialchars($user['role_name'] ?? '') ?></strong>
    on <strong><?= htmlspecialchars($user['campus_name'] ?? 'N/A') ?></strong>
  </p>

  <div style="display:grid;grid-template-columns:repeat(auto-fill,minmax(220px,1fr));gap:1rem">
    <?php
    // Permission-gated menu items — fn_user_has_permission() filters what is shown
    $menu = [
      ['Students',    'students.view',   '#1a4a6b'],
      ['Attendance',  'attendance.view', '#0e6655'],
      ['Exams',       'exams.view',      '#c8522a'],
      ['Finance',     'finance.view',    '#7a5800'],
      ['Payroll',     'payroll.view',    '#5c3d11'],
      ['Library',     'library.view',    '#7c3aed'],
    ];
    foreach ($menu as [$label, $perm, $colour]):
      $stmt = $db->prepare("SELECT fn_user_has_permission(?,?) AS ok");
      $stmt->bind_param('is', $user_id, $perm);
      $stmt->execute();
      $ok = (int)$stmt->get_result()->fetch_assoc()['ok'];
      $stmt->close();
      if (!$ok) continue;
    ?>
    <a href="<?= BASE_URL ?>/<?= strtolower($label) ?>/index.php"
       style="background:#fff;border:1.5px solid rgba(15,25,35,.1);border-radius:10px;padding:1.25rem 1.5rem;text-decoration:none;color:#0f1923;display:block;transition:box-shadow .18s;box-shadow:0 2px 8px rgba(15,25,35,.05)"
       onmouseover="this.style.boxShadow='0 6px 20px rgba(15,25,35,.12)'"
       onmouseout="this.style.boxShadow='0 2px 8px rgba(15,25,35,.05)'">
      <div style="width:10px;height:10px;border-radius:50%;background:<?= $colour ?>;margin-bottom:.75rem"></div>
      <div style="font-weight:600;font-size:.95rem"><?= $label ?></div>
    </a>
    <?php endforeach; ?>
  </div>
</main>
</body>
</html>