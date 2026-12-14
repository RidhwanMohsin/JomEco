<?php
declare(strict_types=1);

// POST {name, email, password} -> 201 {token, user}

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Register', function (): void {
    $body = jomcharge_json_body();
    $name = jomcharge_clean_name($body['name'] ?? null);
    $email = jomcharge_clean_email($body['email'] ?? null);
    $password = jomcharge_check_new_password($body['password'] ?? null);

    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_register($db, $name, $email, $password);
    $token = jomcharge_issue_token($db, $user['id']);
    jomcharge_send(201, ['token' => $token, 'user' => $user]);
});
