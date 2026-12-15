<?php
declare(strict_types=1);

// POST {station_id, user_id}, admin only -> 204. Removes one driver report.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/admin.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Admin report delete', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    jomcharge_require_admin($db, jomcharge_authorization_header());
    $body = jomcharge_json_body();
    $userId = $body['user_id'] ?? null;
    if (!is_int($userId) || $userId <= 0) {
        throw new ApiError(422, 'Choose a report.');
    }
    jomcharge_admin_delete_report($db, jomcharge_check_station_id($body['station_id'] ?? null), $userId);
    jomcharge_send(204);
});
