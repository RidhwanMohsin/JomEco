<?php
declare(strict_types=1);

// Signed in (Authorization: Bearer <token>).
// GET  -> 200 {stations: [...]}  the user's favourite stations, newest first
// POST {station_id, favourite: true|false} -> 200 {stations: [...]}

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/stations.php';

$method = jomcharge_start_request(['GET', 'POST']);
jomcharge_handle('Favourites', function () use ($method): void {
    $db = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $user = jomcharge_require_user($db, jomcharge_authorization_header());
    if ($method === 'POST') {
        $body = jomcharge_json_body();
        $favourite = $body['favourite'] ?? null;
        if (!is_bool($favourite)) {
            throw new ApiError(422, 'Say whether to save or remove the station.');
        }
        jomcharge_set_favourite($db, $user['id'], jomcharge_check_station_id($body['station_id'] ?? null), $favourite);
    }
    jomcharge_send(200, ['stations' => jomcharge_load_stations($db, $user['id'])]);
});
