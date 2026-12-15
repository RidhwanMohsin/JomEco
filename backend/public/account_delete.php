<?php
declare(strict_types=1);

// POST {password}, signed in -> 204. Deletes the account, its wallet,
// history, favourites and every session. Cannot be undone.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Delete account', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    $body = jomcharge_json_body();
    jomcharge_delete_account($db, $user['id'], $body['password'] ?? null);
    jomcharge_send(204);
});
