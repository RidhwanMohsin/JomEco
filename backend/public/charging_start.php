<?php
declare(strict_types=1);

// POST with Authorization: Bearer <token> -> 200 {balance_sen, charged_sen}
// Deducts the connector unlock fee. The server sets the fee, not the app.
// 402 when the balance is too low. Sample money: no real payment is taken.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Start charging', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    $fee = JOMCHARGE_UNLOCK_FEE_SEN;
    $balance = jomcharge_change_balance($db, $user['id'], -$fee, 'charge');
    jomcharge_send(200, ['balance_sen' => $balance, 'charged_sen' => $fee]);
});
