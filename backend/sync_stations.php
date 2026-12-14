<?php
declare(strict_types=1);

if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit("This script must be run from the command line.\n");
}

$apiKey = getenv('OPENCHARGEMAP_API_KEY');
if ($apiKey === false || trim($apiKey) === '') {
    fwrite(STDERR, "Set OPENCHARGEMAP_API_KEY before running this script.\n");
    exit(1);
}

$host = getenv('JOMCHARGE_DB_HOST') ?: '127.0.0.1';
$database = getenv('JOMCHARGE_DB_NAME') ?: 'jomcharge_db';
$username = getenv('JOMCHARGE_SYNC_DB_USER');
$password = getenv('JOMCHARGE_SYNC_DB_PASSWORD');
if ($username === false || $username === '' || $password === false || $password === '') {
    fwrite(STDERR, "Set JOMCHARGE_SYNC_DB_USER and JOMCHARGE_SYNC_DB_PASSWORD before running this script.\n");
    exit(1);
}

$query = http_build_query([
    'output' => 'json',
    'countrycode' => 'MY',
    'maxresults' => '5000',
    'key' => $apiKey,
]);
$url = 'https://api.openchargemap.io/v3/poi/?' . $query;
$connection = null;
$transactionStarted = false;

try {
    $curl = curl_init($url);
    if ($curl === false) {
        throw new RuntimeException('Could not initialize the Open Charge Map request.');
    }

    curl_setopt_array($curl, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 60,
        CURLOPT_HTTPHEADER => ['Accept: application/json'],
        CURLOPT_USERAGENT => 'JomChargeStationSync/1.0',
    ]);

    $response = curl_exec($curl);
    $curlError = curl_error($curl);
    $statusCode = (int) curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);

    if ($response === false) {
        throw new RuntimeException("Open Charge Map request failed: {$curlError}");
    }
    if ($statusCode !== 200) {
        throw new RuntimeException("Open Charge Map returned HTTP {$statusCode}.");
    }

    $stations = json_decode($response, true, 512, JSON_THROW_ON_ERROR);
    if (!is_array($stations) || !array_is_list($stations)) {
        throw new RuntimeException('Open Charge Map returned an unexpected response.');
    }

    mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
    $connection = new mysqli($host, $username, $password, $database);
    $connection->set_charset('utf8mb4');

    $statement = $connection->prepare(
        'INSERT INTO stations (ocm_id, name, latitude, longitude, status)
         VALUES (?, ?, ?, ?, ?)
         ON DUPLICATE KEY UPDATE
             name = VALUES(name),
             latitude = VALUES(latitude),
             longitude = VALUES(longitude),
             status = VALUES(status)'
    );
    $connection->begin_transaction();
    $transactionStarted = true;

    $inserted = 0;
    $updated = 0;
    $unchanged = 0;
    $skipped = 0;
    $outsideJohor = 0;

    foreach ($stations as $station) {
        if (!is_array($station)) {
            $skipped++;
            continue;
        }

        $address = $station['AddressInfo'] ?? null;
        $id = $station['ID'] ?? null;
        if (!is_array($address)) {
            $skipped++;
            continue;
        }

        $name = $address['Title'] ?? null;
        $latitude = $address['Latitude'] ?? null;
        $longitude = $address['Longitude'] ?? null;
        $stateValue = $address['StateOrProvince'] ?? null;
        $state = is_string($stateValue) ? trim($stateValue) : '';

        if (
            (!is_int($id) && !is_string($id))
            || !preg_match('/^[1-9][0-9]*$/D', (string) $id)
            || !is_string($name)
            || trim($name) === ''
            || !is_numeric($latitude)
            || !is_numeric($longitude)
        ) {
            $skipped++;
            continue;
        }

        $latitude = (float) $latitude;
        $longitude = (float) $longitude;
        if (
            !is_finite($latitude)
            || !is_finite($longitude)
            || $latitude < -90
            || $latitude > 90
            || $longitude < -180
            || $longitude > 180
        ) {
            $skipped++;
            continue;
        }

        $normalizedState = strtoupper(
            preg_replace('/[^A-Z]/i', '', $state) ?? ''
        );
        $isJohor = in_array(
            $normalizedState,
            ['JOHOR', 'JOHORDARULTAZIM'],
            true
        );
        $hasJohorCoordinates = $latitude >= 1.2
            && $latitude <= 2.8
            && $longitude >= 102.5
            && $longitude <= 104.5;

        if (!$isJohor && !($state === '' && $hasJohorCoordinates)) {
            $outsideJohor++;
            continue;
        }

        $ocmId = (string) $id;
        $name = mb_substr(trim($name), 0, 255, 'UTF-8');
        $statusType = $station['StatusType'] ?? null;
        $statusValue = is_array($statusType)
            ? ($statusType['Title'] ?? null)
            : null;
        $status = is_string($statusValue) && trim($statusValue) !== ''
            ? trim($statusValue)
            : 'Unknown';
        $status = mb_substr($status, 0, 50, 'UTF-8');

        $statement->bind_param(
            'ssdds',
            $ocmId,
            $name,
            $latitude,
            $longitude,
            $status
        );
        $statement->execute();

        if ($statement->affected_rows === 1) {
            $inserted++;
        } elseif ($statement->affected_rows === 2) {
            $updated++;
        } else {
            $unchanged++;
        }
    }

    $statement->close();
    $connection->commit();
    $transactionStarted = false;
    $connection->close();

    printf(
        "Johor sync complete: %d inserted, %d updated, %d unchanged, %d invalid, %d outside Johor.\n",
        $inserted,
        $updated,
        $unchanged,
        $skipped,
        $outsideJohor
    );
} catch (Throwable $error) {
    if ($connection instanceof mysqli) {
        if ($transactionStarted) {
            try {
                $connection->rollback();
            } catch (Throwable $rollbackError) {
                fwrite(STDERR, "Station sync rollback failed: {$rollbackError->getMessage()}\n");
            }
        }
        $connection->close();
    }

    fwrite(STDERR, "Station sync failed: {$error->getMessage()}\n");
    exit(1);
}
