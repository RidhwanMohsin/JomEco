<?php
declare(strict_types=1);

// POST with Authorization: Bearer <token> -> 204. Ends that device's session.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Sign out', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    jomcharge_revoke_token($db, jomcharge_authorization_header());
    jomcharge_send(204);
});
