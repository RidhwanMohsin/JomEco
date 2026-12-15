<?php
declare(strict_types=1);

/*
 * Shapes database rows into the public get_stations.php JSON.
 * Pure functions, so they can be tested without a database.
 */

/**
 * @param array<string, mixed>             $row        A stations row.
 * @param list<array<string, mixed>>       $connectors station_connectors rows for it.
 * @return array<string, mixed>
 */
function jomcharge_present_station(array $row, array $connectors): array
{
    $override = trim((string) ($row['status_override'] ?? ''));
    $status = $override !== '' ? $override : trim((string) ($row['status'] ?? ''));

    $presentedConnectors = array_map('jomcharge_present_connector', $connectors);
    $powers = array_filter(
        array_column($presentedConnectors, 'power_kw'),
        static fn ($power) => $power !== null
    );

    return [
        'id' => (int) $row['id'],
        'name' => (string) $row['name'],
        'latitude' => (float) $row['latitude'],
        'longitude' => (float) $row['longitude'],
        'status' => $status !== '' ? $status : 'Unknown',
        'address_line1' => jomcharge_nullable_string($row['address_line1'] ?? null),
        'address_line2' => jomcharge_nullable_string($row['address_line2'] ?? null),
        'town' => jomcharge_nullable_string($row['town'] ?? null),
        'state' => jomcharge_nullable_string($row['state'] ?? null),
        'postcode' => jomcharge_nullable_string($row['postcode'] ?? null),
        'operator' => jomcharge_nullable_string($row['operator_name'] ?? null),
        'usage_type' => jomcharge_nullable_string($row['usage_type'] ?? null),
        'usage_cost' => jomcharge_nullable_string($row['usage_cost'] ?? null),
        'number_of_points' => isset($row['number_of_points']) ? (int) $row['number_of_points'] : null,
        'max_power_kw' => $powers === [] ? null : max($powers),
        'connectors' => $presentedConnectors,
        'status_updated_at' => jomcharge_iso_utc($row['ocm_status_updated_at'] ?? null),
        'last_synced_at' => jomcharge_iso_utc($row['last_synced_at'] ?? null),
    ];
}

/**
 * @param array<string, mixed> $row A station_connectors row.
 * @return array<string, mixed>
 */
function jomcharge_present_connector(array $row): array
{
    return [
        'type' => jomcharge_nullable_string($row['connector_type'] ?? null) ?? 'Unknown',
        'current_type' => jomcharge_nullable_string($row['current_type'] ?? null),
        // DECIMAL columns arrive as strings even with native types enabled.
        'power_kw' => isset($row['power_kw']) ? (float) $row['power_kw'] : null,
        'quantity' => isset($row['quantity']) ? (int) $row['quantity'] : null,
        'status' => jomcharge_nullable_string($row['status'] ?? null),
    ];
}

function jomcharge_nullable_string(mixed $value): ?string
{
    if ($value === null) {
        return null;
    }
    $text = trim((string) $value);
    return $text === '' ? null : $text;
}

/** Formats a UTC "Y-m-d H:i:s" DATETIME as ISO 8601 ("...Z"). */
function jomcharge_iso_utc(mixed $value): ?string
{
    if (!is_string($value) || $value === '') {
        return null;
    }
    $date = DateTimeImmutable::createFromFormat('Y-m-d H:i:s', $value, new DateTimeZone('UTC'));
    return $date === false ? null : $date->format('Y-m-d\TH:i:s\Z');
}

/** How far back driver reports count. */
const JOMCHARGE_REPORT_DAYS = 30;

/**
 * Sums driver reports per station. Rows are oldest first and hold
 * station_id, outcome and reported_unix; the newest one sets "last".
 *
 * @param list<array<string, mixed>> $rows
 * @return array<int, array<string, mixed>> Summaries by station id.
 */
function jomcharge_summarise_reports(array $rows): array
{
    $summaries = [];
    foreach ($rows as $row) {
        $outcome = $row['outcome'] ?? null;
        if ($outcome !== 'working' && $outcome !== 'not_working') {
            continue;
        }
        $id = (int) $row['station_id'];
        $summary = $summaries[$id] ?? jomcharge_empty_reports();
        $summary[$outcome]++;
        $summary['last_outcome'] = $outcome;
        $unix = $row['reported_unix'] ?? null;
        $summary['last_reported_at'] = $unix === null ? null : gmdate('Y-m-d\TH:i:s\Z', (int) $unix);
        $summaries[$id] = $summary;
    }
    return $summaries;
}

/** @return array<string, mixed> */
function jomcharge_empty_reports(): array
{
    return ['working' => 0, 'not_working' => 0, 'last_outcome' => null, 'last_reported_at' => null];
}
