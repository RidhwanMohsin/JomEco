<?php
declare(strict_types=1);

require_once __DIR__ . '/station_presenter.php';

/**
 * Active stations in the public JSON shape, by id. With [$favouritesOf]
 * set, only that user's favourites, newest favourite first.
 *
 * @return list<array<string, mixed>>
 */
function jomcharge_load_stations(mysqli $db, ?int $favouritesOf = null): array
{
    $join = '';
    $order = 's.id';
    if ($favouritesOf !== null) {
        $join = 'JOIN favourite_stations f ON f.station_id = s.id AND f.user_id = ?';
        $order = 'f.created_at DESC, s.id';
    }

    $stations = $db->prepare(
        "SELECT s.id, s.name, s.latitude, s.longitude, s.status, s.status_override,
                s.address_line1, s.address_line2, s.town, s.state, s.postcode,
                s.operator_name, s.usage_type, s.usage_cost, s.number_of_points,
                s.ocm_status_updated_at, s.last_synced_at
         FROM stations s {$join}
         WHERE s.is_active = 1
         ORDER BY {$order}"
    );
    if ($favouritesOf !== null) {
        $stations->bind_param('i', $favouritesOf);
    }
    $stations->execute();
    $rows = $stations->get_result()->fetch_all(MYSQLI_ASSOC);
    if ($rows === []) {
        return [];
    }

    $connectorsByStation = [];
    $connectorJoin = $favouritesOf === null
        ? ''
        : 'JOIN favourite_stations f ON f.station_id = c.station_id AND f.user_id = ?';
    $connectors = $db->prepare(
        "SELECT c.station_id, c.connector_type, c.current_type, c.power_kw, c.quantity, c.status
         FROM station_connectors c {$connectorJoin}
         ORDER BY c.station_id, c.power_kw IS NULL, c.power_kw DESC, c.connector_type"
    );
    if ($favouritesOf !== null) {
        $connectors->bind_param('i', $favouritesOf);
    }
    $connectors->execute();
    foreach ($connectors->get_result()->fetch_all(MYSQLI_ASSOC) as $row) {
        $connectorsByStation[(int) $row['station_id']][] = $row;
    }

    $reports = jomcharge_report_summaries($db);
    return array_map(
        static fn (array $row): array => [
            ...jomcharge_present_station(
                $row,
                $connectorsByStation[(int) $row['id']] ?? []
            ),
            'driver_reports' => $reports[(int) $row['id']] ?? jomcharge_empty_reports(),
        ],
        $rows
    );
}

/** A station id from the request body, or a 422. */
function jomcharge_check_station_id(mixed $value): int
{
    if (!is_int($value) || $value <= 0) {
        throw new ApiError(422, 'Choose a station.');
    }
    return $value;
}

/** Saves or removes [$stationId] as a favourite of [$userId]. */
function jomcharge_set_favourite(mysqli $db, int $userId, int $stationId, bool $favourite): void
{
    if (!$favourite) {
        $delete = $db->prepare('DELETE FROM favourite_stations WHERE user_id = ? AND station_id = ?');
        $delete->bind_param('ii', $userId, $stationId);
        $delete->execute();
        return;
    }

    $exists = $db->prepare('SELECT 1 FROM stations WHERE id = ? AND is_active = 1');
    $exists->bind_param('i', $stationId);
    $exists->execute();
    if ($exists->get_result()->fetch_row() === null) {
        throw new ApiError(404, 'That station is no longer listed.');
    }
    $insert = $db->prepare('INSERT IGNORE INTO favourite_stations (user_id, station_id) VALUES (?, ?)');
    $insert->bind_param('ii', $userId, $stationId);
    $insert->execute();
}

/**
 * Driver report summaries from the last JOMCHARGE_REPORT_DAYS days, by
 * station id (all stations, or just [$stationId]). Empty when the reports
 * table is not set up yet (migration 004 and its grant), so stations still
 * load.
 *
 * @return array<int, array<string, mixed>>
 */
function jomcharge_report_summaries(mysqli $db, ?int $stationId = null): array
{
    $where = $stationId === null ? '' : 'AND station_id = ?';
    try {
        $query = $db->prepare(
            "SELECT station_id, outcome, UNIX_TIMESTAMP(created_at) AS reported_unix
             FROM station_reports
             WHERE created_at >= NOW() - INTERVAL " . JOMCHARGE_REPORT_DAYS . " DAY {$where}
             ORDER BY created_at, station_id"
        );
        if ($stationId !== null) {
            $query->bind_param('i', $stationId);
        }
        $query->execute();
        return jomcharge_summarise_reports($query->get_result()->fetch_all(MYSQLI_ASSOC));
    } catch (mysqli_sql_exception $error) {
        // 1146: no such table. 1142: no grant on it yet. Both mean the
        // migration has not been applied.
        if (in_array($error->getCode(), [1142, 1146], true)) {
            return [];
        }
        throw $error;
    }
}

/** A report outcome from the request body, or a 422. */
function jomcharge_check_outcome(mixed $value): string
{
    if ($value !== 'working' && $value !== 'not_working') {
        throw new ApiError(422, 'Say whether charging worked.');
    }
    return $value;
}

/**
 * Records [$userId]'s report for an active station, replacing their earlier
 * one, and returns the station's updated summary.
 *
 * @return array<string, mixed>
 */
function jomcharge_report_station(mysqli $db, int $userId, int $stationId, string $outcome): array
{
    $exists = $db->prepare('SELECT 1 FROM stations WHERE id = ? AND is_active = 1');
    $exists->bind_param('i', $stationId);
    $exists->execute();
    if ($exists->get_result()->fetch_row() === null) {
        throw new ApiError(404, 'That station is no longer listed.');
    }
    // Update first, insert only when there is no earlier report. (INSERT ...
    // ON DUPLICATE KEY UPDATE would need UPDATE on the key columns too.)
    $update = $db->prepare(
        'UPDATE station_reports SET outcome = ?, created_at = CURRENT_TIMESTAMP
         WHERE user_id = ? AND station_id = ?'
    );
    $update->bind_param('sii', $outcome, $userId, $stationId);
    $update->execute();
    if ($update->affected_rows === 0) {
        // IGNORE: a report saved in the same second already holds this value.
        $insert = $db->prepare(
            'INSERT IGNORE INTO station_reports (user_id, station_id, outcome) VALUES (?, ?, ?)'
        );
        $insert->bind_param('iis', $userId, $stationId, $outcome);
        $insert->execute();
    }
    return jomcharge_report_summaries($db, $stationId)[$stationId] ?? jomcharge_empty_reports();
}
