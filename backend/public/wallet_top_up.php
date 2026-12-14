<?php
declare(strict_types=1);

// POST {amount_sen} with Authorization: Bearer <token> -> 200 {balance_sen}
// Sample money: no real payment is taken.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Top up', function (): void {
    $body = jomcharge_json_body();
    $amount = jomcharge_check_top_up_amount($body['amount_sen'] ?? null);

    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    $balance = jomcharge_change_balance($db, $user['id'], $amount, 'top_up');
    jomcharge_send(200, ['balance_sen' => $balance]);
});
