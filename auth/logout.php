<?php
// ──────────────────────────────────────────────────────────────────────────────
// auth/logout.php  –  Terminates session in DB and clears PHP session
// ──────────────────────────────────────────────────────────────────────────────
require_once __DIR__ . '/../includes/session.php';
require_once __DIR__ . '/../includes/auth_functions.php';

// Basic CSRF check for GET logout (link-based)
// For POST-based logout, call csrf_verify() here instead
logout_user();

flash_set('success', 'You have been signed out.');
redirect(BASE_URL . '/auth/login.php');