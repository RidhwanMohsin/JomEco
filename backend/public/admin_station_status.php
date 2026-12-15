<?php
declare(strict_types=1);

// POST {station_id, status}, admin only. status is "Operational",
// "Under Maintenance", "Not Operational", or null to use Open Charge Map's
// status again. -> 200 {station_id, status}

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/admin.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Admin station status', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    jomcharge_require_admin($db, jomcharge_authorization_header());
    $body = jomcharge_json_body();
    if (!array_key_exists('status', $body)) {
        throw new ApiError(422, 'Choose Operational, Under Maintenance or Not Operational.');
    }
    $stationId = jomcharge_check_station_id($body['station_id'] ?? null);
    $status = jomcharge_admin_set_status($db, $stationId, jomcharge_check_admin_status($body['status']));
    jomcharge_send(200, ['station_id' => $stationId, 'status' => $status]);
});
