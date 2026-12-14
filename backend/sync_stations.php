<?php
declare(strict_types=1);

require __DIR__ . '/src/database.php';
require __DIR__ . '/src/ocm_mapper.php';

if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit("This script must be run from the command line.\n");
}

// Skip deactivating missing stations when a run sees fewer than this share
// of the currently active synced stations (protects against partial data).
const JOMCHARGE_MIN_SEEN_RATIO = 0.5;

$apiKey = getenv('OPENCHARGEMAP_API_KEY');
if ($apiKey === false || trim($apiKey) === '') {
    fwrite(STDERR, "Set OPENCHARGEMAP_API_KEY before running this script.\n");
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
    $pois = jomcharge_fetch_pois($url);

    $connection = jomcharge_connect('JOMCHARGE_SYNC_DB_USER', 'JOMCHARGE_SYNC_DB_PASSWORD');
    $syncedAt = gmdate('Y-m-d H:i:s');

    $upsertStation = $connection->prepare(
        'INSERT INTO stations (
             ocm_id, name, latitude, longitude, status,
             address_line1, address_line2, town, state, postcode,
             operator_name, usage_type, usage_cost, number_of_points,
             ocm_status_updated_at
         )
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON DUPLICATE KEY UPDATE
             name = VALUES(name),
             latitude = VALUES(latitude),
             longitude = VALUES(longitude),
             status = VALUES(status),
             address_line1 = VALUES(address_line1),
             address_line2 = VALUES(address_line2),
             town = VALUES(town),
             state = VALUES(state),
             postcode = VALUES(postcode),
             operator_name = VALUES(operator_name),
             usage_type = VALUES(usage_type),
             usage_cost = VALUES(usage_cost),
             number_of_points = VALUES(number_of_points),
             ocm_status_updated_at = VALUES(ocm_status_updated_at)'
    );
    $findStationId = $connection->prepare('SELECT id FROM stations WHERE ocm_id = ?');
    $deleteConnectors = $connection->prepare('DELETE FROM station_connectors WHERE station_id = ?');
    $insertConnector = $connection->prepare(
        'INSERT INTO station_connectors (
             station_id, ocm_connection_id, connector_type, current_type,
             power_kw, quantity, status
         )
         VALUES (?, ?, ?, ?, ?, ?, ?)'
    );
    $markSeen = $connection->prepare(
        'UPDATE stations SET last_synced_at = ?, is_active = 1 WHERE ocm_id = ?'
    );

    $connection->begin_transaction();
    $transactionStarted = true;

    $counts = ['inserted' => 0, 'updated' => 0, 'unchanged' => 0, 'invalid' => 0, 'outside_johor' => 0];
    $connectorCount = 0;

    foreach ($pois as $poi) {
        $mapped = jomcharge_map_ocm_station($poi);
        if ($mapped['result'] !== 'ok') {
            $counts[$mapped['result']]++;
            continue;
        }
        $station = $mapped['station'];

        $upsertStation->bind_param(
            'ssddsssssssssis',
            $station['ocm_id'],
            $station['name'],
            $station['latitude'],
            $station['longitude'],
            $station['status'],
            $station['address_line1'],
            $station['address_line2'],
            $station['town'],
            $station['state'],
            $station['postcode'],
            $station['operator_name'],
            $station['usage_type'],
            $station['usage_cost'],
            $station['number_of_points'],
            $station['ocm_status_updated_at']
        );
        $upsertStation->execute();
        $counts[match ($upsertStation->affected_rows) {
            1 => 'inserted',
            2 => 'updated',
            default => 'unchanged',
        }]++;

        $findStationId->bind_param('s', $station['ocm_id']);
        $findStationId->execute();
        $stationId = $findStationId->get_result()->fetch_column();
        if (!is_int($stationId)) {
            throw new RuntimeException("Station {$station['ocm_id']} was not found after saving.");
        }

        $deleteConnectors->bind_param('i', $stationId);
        $deleteConnectors->execute();
        foreach ($station['connectors'] as $connector) {
            $insertConnector->bind_param(
                'isssdis',
                $stationId,
                $connector['ocm_connection_id'],
                $connector['connector_type'],
                $connector['current_type'],
                $connector['power_kw'],
                $connector['quantity'],
                $connector['status']
            );
            $insertConnector->execute();
            $connectorCount++;
        }

        $markSeen->bind_param('ss', $syncedAt, $station['ocm_id']);
        $markSeen->execute();
    }

    $seen = $counts['inserted'] + $counts['updated'] + $counts['unchanged'];
    $deactivated = 0;
    $countMissing = $connection->prepare(
        'SELECT COUNT(*) FROM stations
         WHERE ocm_id IS NOT NULL AND is_active = 1
           AND (last_synced_at IS NULL OR last_synced_at < ?)'
    );
    $countMissing->bind_param('s', $syncedAt);
    $countMissing->execute();
    $previouslyActive = (int) $countMissing->get_result()->fetch_column() + $seen;
    $countMissing->close();

    if ($seen > 0 && $seen >= $previouslyActive * JOMCHARGE_MIN_SEEN_RATIO) {
        $deactivate = $connection->prepare(
            'UPDATE stations SET is_active = 0
             WHERE ocm_id IS NOT NULL AND is_active = 1
               AND (last_synced_at IS NULL OR last_synced_at < ?)'
        );
        $deactivate->bind_param('s', $syncedAt);
        $deactivate->execute();
        $deactivated = $deactivate->affected_rows;
        $deactivate->close();
    } else {
        fwrite(
            STDERR,
            "Warning: only {$seen} of {$previouslyActive} Johor stations were returned; "
            . "skipped deactivating missing stations.\n"
        );
    }

    $upsertStation->close();
    $findStationId->close();
    $deleteConnectors->close();
    $insertConnector->close();
    $markSeen->close();
    $connection->commit();
    $transactionStarted = false;
    $connection->close();

    printf(
        "Johor sync complete: %d inserted, %d updated, %d unchanged, %d connectors, "
        . "%d deactivated, %d invalid, %d outside Johor.\n",
        $counts['inserted'],
        $counts['updated'],
        $counts['unchanged'],
        $connectorCount,
        $deactivated,
        $counts['invalid'],
        $counts['outside_johor']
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

/** @return list<mixed> */
function jomcharge_fetch_pois(string $url): array
{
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

    $pois = json_decode($response, true, 512, JSON_THROW_ON_ERROR);
    if (!is_array($pois) || !array_is_list($pois)) {
        throw new RuntimeException('Open Charge Map returned an unexpected response.');
    }
    return $pois;
}
