<?php
declare(strict_types=1);

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/station_presenter.php';

// Native mobile apps do not need CORS. Only browser clients (for example a
// Flutter web build) do, so send the header only for an explicit origin.
$allowedOrigin = getenv('JOMCHARGE_ALLOWED_ORIGIN');
if ($allowedOrigin !== false && trim($allowedOrigin) !== '') {
    header('Access-Control-Allow-Origin: ' . trim($allowedOrigin));
    header('Access-Control-Allow-Methods: GET, HEAD, OPTIONS');
    header('Vary: Origin');
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method === 'OPTIONS') {
    http_response_code(204);
    exit;
}
header('Content-Type: application/json; charset=UTF-8');
if ($method !== 'GET' && $method !== 'HEAD') {
    http_response_code(405);
    header('Allow: GET, HEAD, OPTIONS');
    echo json_encode(['error' => 'Method not allowed.']);
    exit;
}

$connection = null;
try {
    $connection = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');

    $connectorsByStation = [];
    $connectorResult = $connection->query(
        'SELECT c.station_id, c.connector_type, c.current_type, c.power_kw, c.quantity, c.status
         FROM station_connectors c
         ORDER BY c.station_id, c.power_kw IS NULL, c.power_kw DESC, c.connector_type'
    );
    while ($row = $connectorResult->fetch_assoc()) {
        $connectorsByStation[(int) $row['station_id']][] = $row;
    }
    $connectorResult->free();

    $stationResult = $connection->query(
        'SELECT id, name, latitude, longitude, status, status_override,
                address_line1, address_line2, town, state, postcode,
                operator_name, usage_type, usage_cost, number_of_points,
                ocm_status_updated_at, last_synced_at
         FROM stations
         WHERE is_active = 1
         ORDER BY id'
    );
    $stations = [];
    while ($row = $stationResult->fetch_assoc()) {
        $stations[] = jomcharge_present_station(
            $row,
            $connectorsByStation[(int) $row['id']] ?? []
        );
    }
    $stationResult->free();

    header('Cache-Control: public, max-age=60');
    echo json_encode(
        $stations,
        JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRESERVE_ZERO_FRACTION
    );
} catch (Throwable $error) {
    http_response_code(500);
    header('Cache-Control: no-store');
    error_log('Station API failed: ' . $error->getMessage());
    echo json_encode(['error' => 'Could not load stations.']);
} finally {
    $connection?->close();
}
