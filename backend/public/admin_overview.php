<?php
declare(strict_types=1);

// GET, admin only -> 200 {totals, reports, overrides}

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/admin.php';

jomcharge_start_request(['GET']);
jomcharge_handle('Admin overview', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    jomcharge_require_admin($db, jomcharge_authorization_header());
    jomcharge_send(200, jomcharge_admin_overview($db));
});
