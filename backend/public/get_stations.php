<?php
declare(strict_types=1);

// Native mobile apps do not need CORS. Only browser clients (for example a
// Flutter web build) do, so send the header only for an explicit origin.
$allowedOrigin = getenv('JOMCHARGE_ALLOWED_ORIGIN');
if ($allowedOrigin !== false && trim($allowedOrigin) !== '') {
    header('Access-Control-Allow-Origin: ' . trim($allowedOrigin));
    header('Vary: Origin');
}
header('Content-Type: application/json; charset=UTF-8');

mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);

try {
    $host = getenv('JOMCHARGE_DB_HOST') ?: '127.0.0.1';
    $database = getenv('JOMCHARGE_DB_NAME') ?: 'jomcharge_db';
    $username = getenv('JOMCHARGE_DB_USER');
    $password = getenv('JOMCHARGE_DB_PASSWORD');

    if ($username === false || $username === '' || $password === false || $password === '') {
        throw new RuntimeException('Database credentials are not configured.');
    }

    $connection = new mysqli($host, $username, $password, $database);
    $connection->set_charset('utf8mb4');
    $result = $connection->query(
        'SELECT id, name, latitude, longitude, status, status_override FROM stations'
    );
    $stations = [];

    while ($row = $result->fetch_assoc()) {
        $override = trim((string) ($row['status_override'] ?? ''));
        if ($override !== '') {
            $row['status'] = $override;
        }
        unset($row['status_override']);
        $stations[] = $row;
    }

    echo json_encode($stations, JSON_THROW_ON_ERROR);
    $result->free();
    $connection->close();
} catch (Throwable $error) {
    http_response_code(500);
    error_log('Station API failed: ' . $error->getMessage());
    echo json_encode(['error' => 'Could not load stations.']);
}
