<?php
declare(strict_types=1);

// POST {current_password, new_password}, signed in -> 204.
// Other devices are signed out; this one stays signed in.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Change password', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $header = jomcharge_authorization_header();
    $user = jomcharge_require_user($db, $header);
    $body = jomcharge_json_body();
    jomcharge_change_password(
        $db,
        $user['id'],
        $body['current_password'] ?? null,
        $body['new_password'] ?? null,
        jomcharge_token_hash((string) jomcharge_bearer_token($header))
    );
    jomcharge_send(204);
});
