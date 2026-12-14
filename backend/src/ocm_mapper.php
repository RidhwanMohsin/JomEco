<?php
declare(strict_types=1);

/*
 * Maps Open Charge Map POI records to JomCharge station rows.
 * Pure functions: no database or network access, so they can be tested.
 */

const JOMCHARGE_JOHOR_STATES = ['JOHOR', 'JOHORDARULTAZIM'];
const JOMCHARGE_JOHOR_BOUNDS = [
    'min_lat' => 1.2,
    'max_lat' => 2.8,
    'min_lng' => 102.5,
    'max_lng' => 104.5,
];

/**
 * Normalizes one OCM POI.
 *
 * @return array{result: 'ok', station: array<string, mixed>}
 *       | array{result: 'invalid'|'outside_johor'}
 */
function jomcharge_map_ocm_station(mixed $poi): array
{
    if (!is_array($poi) || !is_array($poi['AddressInfo'] ?? null)) {
        return ['result' => 'invalid'];
    }

    $address = $poi['AddressInfo'];
    $id = $poi['ID'] ?? null;
    $name = jomcharge_clean_text($address['Title'] ?? null, 255);
    $latitude = $address['Latitude'] ?? null;
    $longitude = $address['Longitude'] ?? null;

    if (
        (!is_int($id) && !is_string($id))
        || !preg_match('/^[1-9][0-9]*$/D', (string) $id)
        || $name === null
        || !is_numeric($latitude)
        || !is_numeric($longitude)
    ) {
        return ['result' => 'invalid'];
    }

    $latitude = (float) $latitude;
    $longitude = (float) $longitude;
    if (
        !is_finite($latitude) || !is_finite($longitude)
        || $latitude < -90 || $latitude > 90
        || $longitude < -180 || $longitude > 180
    ) {
        return ['result' => 'invalid'];
    }

    $state = jomcharge_clean_text($address['StateOrProvince'] ?? null, 100);
    if (!jomcharge_is_in_johor($state, $latitude, $longitude)) {
        return ['result' => 'outside_johor'];
    }

    $connections = $poi['Connections'] ?? null;
    $connectors = [];
    if (is_array($connections)) {
        foreach ($connections as $connection) {
            $connector = jomcharge_map_ocm_connector($connection);
            if ($connector !== null) {
                $connectors[] = $connector;
            }
        }
    }

    $numberOfPoints = $poi['NumberOfPoints'] ?? null;

    return [
        'result' => 'ok',
        'station' => [
            'ocm_id' => (string) $id,
            'name' => $name,
            'latitude' => $latitude,
            'longitude' => $longitude,
            'status' => jomcharge_clean_text($poi['StatusType']['Title'] ?? null, 50) ?? 'Unknown',
            'address_line1' => jomcharge_clean_text($address['AddressLine1'] ?? null, 255),
            'address_line2' => jomcharge_clean_text($address['AddressLine2'] ?? null, 255),
            'town' => jomcharge_clean_text($address['Town'] ?? null, 100),
            'state' => jomcharge_clean_state($state),
            'postcode' => jomcharge_clean_text($address['Postcode'] ?? null, 20),
            'operator_name' => jomcharge_clean_text($poi['OperatorInfo']['Title'] ?? null, 255),
            'usage_type' => jomcharge_clean_text($poi['UsageType']['Title'] ?? null, 100),
            'usage_cost' => jomcharge_clean_text($poi['UsageCost'] ?? null, 255),
            'number_of_points' => is_int($numberOfPoints) && $numberOfPoints > 0 && $numberOfPoints <= 65535
                ? $numberOfPoints
                : null,
            'ocm_status_updated_at' => jomcharge_parse_ocm_date($poi['DateLastStatusUpdate'] ?? null),
            'connectors' => $connectors,
        ],
    ];
}

/** @return array<string, mixed>|null */
function jomcharge_map_ocm_connector(mixed $connection): ?array
{
    if (!is_array($connection)) {
        return null;
    }

    $ocmId = $connection['ID'] ?? null;
    $power = $connection['PowerKW'] ?? null;
    $quantity = $connection['Quantity'] ?? null;

    return [
        'ocm_connection_id' => (is_int($ocmId) || is_string($ocmId))
            && preg_match('/^[1-9][0-9]*$/D', (string) $ocmId)
            ? (string) $ocmId
            : null,
        'connector_type' => jomcharge_clean_text($connection['ConnectionType']['Title'] ?? null, 100) ?? 'Unknown',
        'current_type' => jomcharge_clean_text($connection['CurrentType']['Title'] ?? null, 20),
        'power_kw' => is_numeric($power) && (float) $power > 0 && (float) $power < 100000
            ? round((float) $power, 2)
            : null,
        'quantity' => is_int($quantity) && $quantity > 0 && $quantity <= 65535 ? $quantity : null,
        'status' => jomcharge_clean_text($connection['StatusType']['Title'] ?? null, 50),
    ];
}

function jomcharge_is_in_johor(?string $state, float $latitude, float $longitude): bool
{
    if ($state !== null) {
        $normalized = strtoupper(preg_replace('/[^A-Z]/i', '', $state) ?? '');
        return in_array($normalized, JOMCHARGE_JOHOR_STATES, true);
    }

    // No state recorded: fall back to Johor's bounding box.
    return $latitude >= JOMCHARGE_JOHOR_BOUNDS['min_lat']
        && $latitude <= JOMCHARGE_JOHOR_BOUNDS['max_lat']
        && $longitude >= JOMCHARGE_JOHOR_BOUNDS['min_lng']
        && $longitude <= JOMCHARGE_JOHOR_BOUNDS['max_lng'];
}

/** Stores one spelling for every Johor variant ("Johor, ", "JOHOR DARUL TA'ZIM"). */
function jomcharge_clean_state(?string $state): ?string
{
    return $state === null ? null : 'Johor';
}

/** Trims text, collapses whitespace and truncates; empty becomes null. */
function jomcharge_clean_text(mixed $value, int $maxLength): ?string
{
    if (!is_string($value)) {
        return null;
    }
    $text = trim(preg_replace('/\s+/u', ' ', $value) ?? '');
    $text = rtrim($text, ', ');
    if ($text === '') {
        return null;
    }
    return mb_substr($text, 0, $maxLength, 'UTF-8');
}

/** Converts an OCM ISO-8601 timestamp to a UTC "Y-m-d H:i:s" string. */
function jomcharge_parse_ocm_date(mixed $value): ?string
{
    if (!is_string($value) || trim($value) === '') {
        return null;
    }
    try {
        $date = new DateTimeImmutable($value);
    } catch (Exception) {
        return null;
    }
    return $date->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
}
