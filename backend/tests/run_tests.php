<?php
declare(strict_types=1);

/*
 * Backend unit tests. No database or network access.
 * Run: C:\xampp\php\php.exe backend\tests\run_tests.php
 */

require __DIR__ . '/../src/ocm_mapper.php';
require __DIR__ . '/../src/station_presenter.php';

$failures = 0;
$passes = 0;

function check(string $label, mixed $actual, mixed $expected): void
{
    global $failures, $passes;
    if ($actual === $expected) {
        $passes++;
        return;
    }
    $failures++;
    fwrite(STDERR, "FAIL: {$label}\n  expected: " . var_export($expected, true)
        . "\n  actual:   " . var_export($actual, true) . "\n");
}

function poi(array $overrides = []): array
{
    return array_replace_recursive([
        'ID' => 504996,
        'UsageCost' => 'RM1.35/kWh',
        'NumberOfPoints' => 2,
        'DateLastStatusUpdate' => '2026-08-19T23:46:00Z',
        'StatusType' => ['Title' => 'Operational'],
        'OperatorInfo' => ['Title' => 'CHARGE+'],
        'UsageType' => ['Title' => 'Public - Membership Required'],
        'AddressInfo' => [
            'Title' => 'Charge+ | R&R Skudai Southbound',
            'AddressLine1' => '8, Jalan R&R Skudai',
            'AddressLine2' => null,
            'Town' => 'Senai',
            'StateOrProvince' => 'Johor',
            'Postcode' => '81400',
            'Latitude' => 1.5913124998664046,
            'Longitude' => 103.63531489813738,
        ],
        'Connections' => [[
            'ID' => 865719,
            'ConnectionType' => ['Title' => 'CCS (Type 2)'],
            'CurrentType' => ['Title' => 'DC'],
            'StatusType' => ['Title' => 'Operational'],
            'PowerKW' => 120,
            'Quantity' => 2,
        ]],
    ], $overrides);
}

// --- ocm_mapper: valid record -------------------------------------------
$mapped = jomcharge_map_ocm_station(poi());
check('valid poi maps', $mapped['result'], 'ok');
$station = $mapped['station'];
check('ocm_id is a string', $station['ocm_id'], '504996');
check('name', $station['name'], 'Charge+ | R&R Skudai Southbound');
check('status', $station['status'], 'Operational');
check('town', $station['town'], 'Senai');
check('state', $station['state'], 'Johor');
check('postcode', $station['postcode'], '81400');
check('operator', $station['operator_name'], 'CHARGE+');
check('usage cost', $station['usage_cost'], 'RM1.35/kWh');
check('points', $station['number_of_points'], 2);
check('empty address line 2 is null', $station['address_line2'], null);
check('status date is UTC', $station['ocm_status_updated_at'], '2026-08-19 23:46:00');
check('one connector', count($station['connectors']), 1);
check('connector type', $station['connectors'][0]['connector_type'], 'CCS (Type 2)');
check('connector power', $station['connectors'][0]['power_kw'], 120.0);
check('connector current', $station['connectors'][0]['current_type'], 'DC');
check('connector id', $station['connectors'][0]['ocm_connection_id'], '865719');

// --- ocm_mapper: Johor detection ----------------------------------------
foreach (['Johor', 'Johor ', 'Johor, ', "JOHOR DARUL TA'ZIM"] as $state) {
    $result = jomcharge_map_ocm_station(poi(['AddressInfo' => ['StateOrProvince' => $state]]));
    check("state '{$state}' is Johor", $result['result'], 'ok');
    check("state '{$state}' normalized", $result['station']['state'] ?? null, 'Johor');
}
check(
    'other state is outside Johor',
    jomcharge_map_ocm_station(poi(['AddressInfo' => ['StateOrProvince' => 'Pahang']]))['result'],
    'outside_johor'
);
check(
    'missing state inside Johor bounds is kept',
    jomcharge_map_ocm_station(poi(['AddressInfo' => ['StateOrProvince' => null]]))['result'],
    'ok'
);
check(
    'missing state outside Johor bounds is skipped',
    jomcharge_map_ocm_station(poi(['AddressInfo' => [
        'StateOrProvince' => null, 'Latitude' => 3.139, 'Longitude' => 101.6869,
    ]]))['result'],
    'outside_johor'
);

// --- ocm_mapper: invalid records ----------------------------------------
check('non-array is invalid', jomcharge_map_ocm_station('x')['result'], 'invalid');
check('missing AddressInfo is invalid', jomcharge_map_ocm_station(['ID' => 1])['result'], 'invalid');
check('zero id is invalid', jomcharge_map_ocm_station(poi(['ID' => 0]))['result'], 'invalid');
check('negative id is invalid', jomcharge_map_ocm_station(poi(['ID' => -5]))['result'], 'invalid');
check('blank name is invalid', jomcharge_map_ocm_station(poi(['AddressInfo' => ['Title' => '  ']]))['result'], 'invalid');
check('text latitude is invalid', jomcharge_map_ocm_station(poi(['AddressInfo' => ['Latitude' => 'abc']]))['result'], 'invalid');
check('out of range latitude is invalid', jomcharge_map_ocm_station(poi(['AddressInfo' => ['Latitude' => 91]]))['result'], 'invalid');
check('null longitude is invalid', jomcharge_map_ocm_station(poi(['AddressInfo' => ['Longitude' => null]]))['result'], 'invalid');

// --- ocm_mapper: optional fields ----------------------------------------
$sparse = poi();
unset($sparse['StatusType'], $sparse['OperatorInfo'], $sparse['UsageCost'], $sparse['NumberOfPoints'], $sparse['DateLastStatusUpdate']);
$sparse['Connections'] = [['ConnectionType' => null, 'PowerKW' => 0, 'Quantity' => null], 'junk'];
$station = jomcharge_map_ocm_station($sparse)['station'];
check('missing status becomes Unknown', $station['status'], 'Unknown');
check('missing operator is null', $station['operator_name'], null);
check('missing cost is null', $station['usage_cost'], null);
check('missing points is null', $station['number_of_points'], null);
check('missing date is null', $station['ocm_status_updated_at'], null);
check('junk connector skipped', count($station['connectors']), 1);
check('unknown connector type', $station['connectors'][0]['connector_type'], 'Unknown');
check('zero power is null', $station['connectors'][0]['power_kw'], null);
check('bad date is null', jomcharge_parse_ocm_date('not a date'), null);
check('offset date converts to UTC', jomcharge_parse_ocm_date('2026-01-01T08:00:00+08:00'), '2026-01-01 00:00:00');
check('long text truncated', mb_strlen(jomcharge_clean_text(str_repeat('a', 300), 255)), 255);
check('whitespace collapsed', jomcharge_clean_text("  Jalan   Skudai \n ", 255), 'Jalan Skudai');

// --- station_presenter ---------------------------------------------------
$row = [
    'id' => 4, 'name' => 'THE SUMMIT', 'latitude' => 1.85, 'longitude' => 102.93,
    'status' => 'Operational', 'status_override' => 'Maintenance',
    'address_line1' => '', 'address_line2' => null, 'town' => 'Batu Pahat', 'state' => 'Johor',
    'postcode' => '83000', 'operator_name' => 'Gentari', 'usage_type' => null, 'usage_cost' => null,
    'number_of_points' => 3, 'ocm_status_updated_at' => '2026-08-19 23:46:00', 'last_synced_at' => null,
];
$connectors = [
    ['connector_type' => 'Type 2 (Socket Only)', 'current_type' => 'AC (Three-Phase)', 'power_kw' => '22.00', 'quantity' => 2, 'status' => null],
    ['connector_type' => 'CCS (Type 2)', 'current_type' => 'DC', 'power_kw' => '60.00', 'quantity' => 1, 'status' => 'Operational'],
    ['connector_type' => 'CHAdeMO', 'current_type' => 'DC', 'power_kw' => null, 'quantity' => null, 'status' => null],
];
$out = jomcharge_present_station($row, $connectors);
check('override wins', $out['status'], 'Maintenance');
check('id is int', $out['id'], 4);
check('latitude is float', $out['latitude'], 1.85);
check('empty string becomes null', $out['address_line1'], null);
check('operator key', $out['operator'], 'Gentari');
check('max power from connectors', $out['max_power_kw'], 60.0);
check('decimal string becomes float', $out['connectors'][0]['power_kw'], 22.0);
check('null power stays null', $out['connectors'][2]['power_kw'], null);
check('ISO date', $out['status_updated_at'], '2026-08-19T23:46:00Z');
check('null date', $out['last_synced_at'], null);

$plain = jomcharge_present_station(['id' => 9, 'name' => 'Manual', 'latitude' => 2, 'longitude' => 103, 'status' => '  ', 'status_override' => ''], []);
check('blank status becomes Unknown', $plain['status'], 'Unknown');
check('empty override ignored', jomcharge_present_station(['id' => 1, 'name' => 'A', 'latitude' => 1, 'longitude' => 1, 'status' => 'Operational', 'status_override' => ' '], [])['status'], 'Operational');
check('no connectors means null max power', $plain['max_power_kw'], null);
check('no connectors is empty list', $plain['connectors'], []);
check('int coordinates become floats', $plain['latitude'], 2.0);

echo "{$passes} passed, {$failures} failed\n";
exit($failures === 0 ? 0 : 1);
