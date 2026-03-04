<?php
// ──────────────────────────────────────────────────────────────────────────────
// partials/auth_header.php
// Include at the top of every protected page AFTER auth_required() is called.
// Renders the top navigation bar with user info, role badge, and logout.
// ──────────────────────────────────────────────────────────────────────────────
if (!defined('APP_NAME')) {
    require_once __DIR__ . '/../config/app.php';
}
$full_name = htmlspecialchars($_SESSION['full_name'] ?? 'User');
$role_name = htmlspecialchars($_SESSION['role_name'] ?? '');
$role_slug = $_SESSION['role_slug'] ?? '';

// Avatar initials
$parts    = explode(' ', $_SESSION['full_name'] ?? 'U');
$initials = strtoupper(($parts[0][0] ?? '') . (end($parts)[0] ?? ''));

// Role badge colour
$badge_colours = [
    'super_admin'   => '#7c3aed',
    'admin'         => '#1a4a6b',
    'principal'     => '#0e6655',
    'teacher'       => '#0f6ea3',
    'student'       => '#c8522a',
    'parent'        => '#7a5800',
    'staff'         => '#444',
    'accountant'    => '#1a6b46',
    'librarian'     => '#5c3d11',
    'alumni'        => '#6b2d6b',
];
$badge_bg = $badge_colours[$role_slug] ?? '#333';
?>
<header style="background:#0f1923;border-bottom:1px solid rgba(255,255,255,.07);padding:.9rem 2rem;display:flex;align-items:center;justify-content:space-between;font-family:'DM Sans',sans-serif;position:sticky;top:0;z-index:100">
  <!-- Logo -->
  <div style="display:flex;align-items:center;gap:.7rem">
    <div style="width:30px;height:30px;background:#c8522a;border-radius:4px;display:flex;align-items:center;justify-content:center;font-family:'DM Serif Display',serif;color:#fff;font-size:.9rem;font-weight:700;letter-spacing:-1px;flex-shrink:0">S</div>
    <span style="color:#fff;font-size:.9rem;font-weight:500;letter-spacing:-.01em"><?= htmlspecialchars(APP_NAME) ?></span>
  </div>

  <!-- User info -->
  <div style="display:flex;align-items:center;gap:1rem">
    <div style="text-align:right">
      <div style="color:#fff;font-size:.85rem;font-weight:500"><?= $full_name ?></div>
      <div style="display:flex;align-items:center;gap:.4rem;justify-content:flex-end">
        <span style="display:inline-block;background:<?= $badge_bg ?>;color:#fff;font-size:.65rem;font-weight:600;letter-spacing:.05em;text-transform:uppercase;padding:.15rem .5rem;border-radius:3px"><?= $role_name ?></span>
      </div>
    </div>
    <div style="width:34px;height:34px;background:rgba(255,255,255,.12);border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:.78rem;font-weight:700;color:#fff;letter-spacing:-.02em;flex-shrink:0"><?= $initials ?></div>
    <a href="<?= BASE_URL ?>/auth/logout.php"
       style="display:flex;align-items:center;gap:.4rem;color:rgba(255,255,255,.45);font-size:.8rem;text-decoration:none;padding:.4rem .75rem;border:1px solid rgba(255,255,255,.1);border-radius:5px;transition:all .18s"
       onmouseover="this.style.color='#fff';this.style.borderColor='rgba(255,255,255,.3)'"
       onmouseout="this.style.color='rgba(255,255,255,.45)';this.style.borderColor='rgba(255,255,255,.1)'">
      <svg width="13" height="13" fill="none" viewBox="0 0 14 14"><path d="M9 2h2.5A1.5 1.5 0 0113 3.5v7A1.5 1.5 0 0111.5 12H9M6 4.5L3 7l3 2.5M3 7h8" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"/></svg>
      Sign out
    </a>
  </div>
</header>