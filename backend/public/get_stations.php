<?php
declare(strict_types=1);

require __DIR__ . '/../src/database.php';
require __DIR__ . '/../src/stations.php';
require_once __DIR__ . '/../src/http.php';

// Native mobile apps do not need CORS. Only browser clients (for example a
// Flutter web build) do, so send the header only for an explicit origin.
$allowedOrigin = jomcharge_cors_origin(
    jomcharge_env('JOMCHARGE_ALLOWED_ORIGIN'),
    $_SERVER['HTTP_ORIGIN'] ?? null,
);
if ($allowedOrigin !== null) {
    header('Access-Control-Allow-Origin: ' . $allowedOrigin);
    header('Access-Control-Allow-Methods: GET, HEAD, OPTIONS');
    header('Vary: Origin');
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method === 'OPTIONS') {
    http_response_code(204);
    exit;
}
header('Content-Type: application/json; charset=UTF-8');
header('X-Content-Type-Options: nosniff');
if ($method !== 'GET' && $method !== 'HEAD') {
    http_response_code(405);
    header('Allow: GET, HEAD, OPTIONS');
    echo json_encode(['error' => 'Method not allowed.']);
    exit;
}

$connection = null;
try {
    $connection = jomcharge_connect('JOMCHARGE_DB_USER', 'JOMCHARGE_DB_PASSWORD');
    $stations = jomcharge_load_stations($connection);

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
