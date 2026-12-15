<?php
// Copy to config.local.php (same folder, outside public/) on hosts that
// cannot set environment variables, and fill in real values there.
// config.local.php is git-ignored. Never commit or upload this file with
// real values into the public folder. Environment variables, when set,
// take priority over this file.
return [
    'JOMCHARGE_DB_HOST' => '127.0.0.1',
    'JOMCHARGE_DB_NAME' => 'jomcharge_db',
    'JOMCHARGE_DB_USER' => 'jomcharge_api',
    'JOMCHARGE_DB_PASSWORD' => '',
    'JOMCHARGE_SYNC_DB_USER' => 'jomcharge_sync',
    'JOMCHARGE_SYNC_DB_PASSWORD' => '',
    'OPENCHARGEMAP_API_KEY' => '',
    // Only for a browser (Flutter web) client, e.g. 'https://app.example.com'.
    'JOMCHARGE_ALLOWED_ORIGIN' => '',
];
