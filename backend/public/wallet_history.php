<?php
declare(strict_types=1);

// GET with Authorization: Bearer <token> -> 200 {transactions: [...]}, newest first

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['GET']);
jomcharge_handle('Wallet history', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    jomcharge_send(200, ['transactions' => jomcharge_wallet_history($db, $user['id'])]);
});
