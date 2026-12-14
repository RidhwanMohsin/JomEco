<?php
declare(strict_types=1);

// POST {email, password} -> 200 {token, user}

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Sign in', function (): void {
    $body = jomcharge_json_body();
    $email = $body['email'] ?? null;
    $password = $body['password'] ?? null;
    if (!is_string($email) || !is_string($password) || trim($email) === '' || $password === '') {
        throw new ApiError(422, 'Enter your email and password.');
    }

    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_sign_in($db, strtolower(trim($email)), $password);
    $token = jomcharge_issue_token($db, $user['id']);
    jomcharge_send(200, ['token' => $token, 'user' => $user]);
});
