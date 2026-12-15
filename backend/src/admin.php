<?php
declare(strict_types=1);

/*
 * Admin tools. Admins are marked by hand in the database (users.is_admin,
 * migration 005); the API can read the flag but never set it.
 */

require_once __DIR__ . '/stations.php';

/** Statuses an admin can set by hand. Null clears the override. */
const JOMCHARGE_ADMIN_STATUSES = ['Operational', 'Under Maintenance', 'Not Operational'];

/** How many recent driver reports the admin overview lists. */
const JOMCHARGE_ADMIN_REPORT_LIMIT = 50;

/**
 * The signed-in user, who must be an admin.
 *
 * @return array<string, mixed>
 */
function jomcharge_require_admin(mysqli $db, ?string $authorizationHeader): array
{
    $user = jomcharge_require_user($db, $authorizationHeader);
    if (!$user['is_admin']) {
        throw new ApiError(403, 'Only JomCharge admins can do this.');
    }
    return $user;
}

/** A status from the request body: one of the admin statuses, or null. */
function jomcharge_check_admin_status(mixed $value): ?string
{
    if ($value === null) {
        return null;
    }
    if (!is_string($value) || !in_array($value, JOMCHARGE_ADMIN_STATUSES, true)) {
        throw new ApiError(422, 'Choose Operational, Under Maintenance or Not Operational.');
    }
    return $value;
}

/**
 * Sets or clears (null) a station's status override. Returns the status
 * the app now shows.
 */
function jomcharge_admin_set_status(mysqli $db, int $stationId, ?string $status): string
{
    $update = $db->prepare('UPDATE stations SET status_override = ? WHERE id = ? AND is_active = 1');
    $update->bind_param('si', $status, $stationId);
    $update->execute();

    $find = $db->prepare('SELECT status, status_override FROM stations WHERE id = ? AND is_active = 1');
    $find->bind_param('i', $stationId);
    $find->execute();
    $row = $find->get_result()->fetch_assoc();
    if ($row === null) {
        throw new ApiError(404, 'That station is no longer listed.');
    }
    return jomcharge_present_station(
        ['id' => $stationId, 'name' => '', 'latitude' => 0, 'longitude' => 0] + $row,
        []
    )['status'];
}

/** Removes one driver's report for a station. Missing reports are fine. */
function jomcharge_admin_delete_report(mysqli $db, int $stationId, int $userId): void
{
    $delete = $db->prepare('DELETE FROM station_reports WHERE station_id = ? AND user_id = ?');
    $delete->bind_param('ii', $stationId, $userId);
    $delete->execute();
}

/**
 * Totals, recent driver reports and hand-set statuses for the admin page.
 *
 * @return array<string, mixed>
 */
function jomcharge_admin_overview(mysqli $db): array
{
    $count = static function (string $sql) use ($db): int {
        return (int) $db->query($sql)->fetch_row()[0];
    };
    $days = JOMCHARGE_REPORT_DAYS;

    $reports = $db->query(
        'SELECT r.station_id, s.name AS station_name, r.user_id, u.name AS reporter_name,
                r.outcome, UNIX_TIMESTAMP(r.created_at) AS reported_unix
         FROM station_reports r
         JOIN stations s ON s.id = r.station_id
         JOIN users u ON u.id = r.user_id
         ORDER BY r.created_at DESC, r.station_id
         LIMIT ' . JOMCHARGE_ADMIN_REPORT_LIMIT
    )->fetch_all(MYSQLI_ASSOC);

    $overrides = $db->query(
        'SELECT id, name, status, status_override FROM stations
         WHERE is_active = 1 AND status_override IS NOT NULL AND status_override <> \'\'
         ORDER BY name'
    )->fetch_all(MYSQLI_ASSOC);

    return [
        'totals' => [
            'users' => $count('SELECT COUNT(id) FROM users'),
            'stations' => $count('SELECT COUNT(id) FROM stations WHERE is_active = 1'),
            'reports_30_days' => $count(
                "SELECT COUNT(station_id) FROM station_reports WHERE created_at >= NOW() - INTERVAL {$days} DAY"
            ),
            'problem_reports_30_days' => $count(
                "SELECT COUNT(station_id) FROM station_reports
                 WHERE outcome = 'not_working' AND created_at >= NOW() - INTERVAL {$days} DAY"
            ),
        ],
        'reports' => array_map('jomcharge_admin_report', $reports),
        'overrides' => array_map(
            static fn (array $row): array => [
                'station_id' => (int) $row['id'],
                'station_name' => (string) $row['name'],
                'status' => (string) $row['status_override'],
                'source_status' => jomcharge_nullable_string($row['status'] ?? null),
            ],
            $overrides
        ),
    ];
}

/**
 * @param array<string, mixed> $row
 * @return array<string, mixed>
 */
function jomcharge_admin_report(array $row): array
{
    $unix = $row['reported_unix'] ?? null;
    return [
        'station_id' => (int) $row['station_id'],
        'station_name' => (string) $row['station_name'],
        'user_id' => (int) $row['user_id'],
        'reporter_name' => (string) $row['reporter_name'],
        'outcome' => (string) $row['outcome'],
        'reported_at' => $unix === null ? null : gmdate('Y-m-d\TH:i:s\Z', (int) $unix),
    ];
}
