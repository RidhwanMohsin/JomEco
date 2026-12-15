<?php
declare(strict_types=1);

// POST {station_id, outcome: "working" | "not_working"}, signed in
// -> 200 {driver_reports: {working, not_working, last_outcome, last_reported_at}}
// A driver's new report for a station replaces their earlier one.

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/stations.php';

jomcharge_start_request(['POST']);
jomcharge_handle('Station report', function (): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    $body = jomcharge_json_body();
    $summary = jomcharge_report_station(
        $db,
        $user['id'],
        jomcharge_check_station_id($body['station_id'] ?? null),
        jomcharge_check_outcome($body['outcome'] ?? null)
    );
    jomcharge_send(200, ['driver_reports' => $summary]);
});
