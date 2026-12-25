<?php
declare(strict_types=1);

/*
 * Backend unit tests. No database or network access.
 * Run: C:\xampp\php\php.exe backend\tests\run_tests.php
 */

require __DIR__ . '/../src/ocm_mapper.php';
require __DIR__ . '/../src/station_presenter.php';
require __DIR__ . '/../src/accounts.php';
require __DIR__ . '/../src/stations.php';
require __DIR__ . '/../src/admin.php';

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

// --- accounts: validation, tokens and request parsing ------------------
/** The ApiError [$fn] throws, as "status: message", or 'no error'. */
function api_error(callable $fn): string
{
    try {
        $fn();
        return 'no error';
    } catch (ApiError $error) {
        return "{$error->status}: {$error->getMessage()}";
    }
}

check('name trimmed and spaces collapsed', jomcharge_clean_name("  Aina   Binti \t Ali "), 'Aina Binti Ali');
check('empty name refused', api_error(fn () => jomcharge_clean_name('   ')), '422: Enter your name.');
check('non-string name refused', api_error(fn () => jomcharge_clean_name(42)), '422: Enter your name.');
check('80-character name allowed', api_error(fn () => jomcharge_clean_name(str_repeat('a', 80))), 'no error');
check('81-character name refused', api_error(fn () => jomcharge_clean_name(str_repeat('a', 81))), '422: Name must be 80 characters or fewer.');
check('multibyte name counted by characters', api_error(fn () => jomcharge_clean_name(str_repeat('é', 80))), 'no error');

check('email lower-cased and trimmed', jomcharge_clean_email('  Aina@Example.COM '), 'aina@example.com');
check('bad email refused', api_error(fn () => jomcharge_clean_email('aina@')), '422: Enter a valid email address.');
check('array email refused', api_error(fn () => jomcharge_clean_email(['a@b.co'])), '422: Enter a valid email address.');

check('short password refused', api_error(fn () => jomcharge_check_new_password('1234567')), '422: Password must be at least 8 characters.');
check('8-character password allowed', jomcharge_check_new_password('12345678'), '12345678');
check('73-byte password refused', api_error(fn () => jomcharge_check_new_password(str_repeat('a', 73))), '422: Password must be 72 characters or fewer.');
check('spaces-only password refused', api_error(fn () => jomcharge_check_new_password('         ')), '422: Password cannot be only spaces.');
check('non-string password refused', api_error(fn () => jomcharge_check_new_password(12345678)), '422: Password must be at least 8 characters.');

check('RM20 top-up allowed', jomcharge_check_top_up_amount(2000), 2000);
check('odd top-up refused', api_error(fn () => jomcharge_check_top_up_amount(1234)), '422: Choose RM10, RM20, RM50 or RM100.');
check('string top-up refused', api_error(fn () => jomcharge_check_top_up_amount('2000')), '422: Choose RM10, RM20, RM50 or RM100.');
check('negative top-up refused', api_error(fn () => jomcharge_check_top_up_amount(-2000)), '422: Choose RM10, RM20, RM50 or RM100.');

check('RM format', jomcharge_format_rm(123450), 'RM1,234.50');
$tokenA = jomcharge_new_token();
check('token is 43 url-safe characters', (bool) preg_match('/^[A-Za-z0-9_-]{43}$/', $tokenA), true);
check('tokens differ', $tokenA === jomcharge_new_token(), false);
check('token hash is sha256 hex', strlen(jomcharge_token_hash($tokenA)), 64);
check('bearer parsed', jomcharge_bearer_token("Bearer {$tokenA}"), $tokenA);
check('bearer is case-sensitive scheme with spaces trimmed', jomcharge_bearer_token("  Bearer   {$tokenA} "), $tokenA);
check('missing header', jomcharge_bearer_token(null), null);
check('basic auth ignored', jomcharge_bearer_token('Basic dXNlcjpwYXNz'), null);
check('short token ignored', jomcharge_bearer_token('Bearer abc'), null);
check('token with bad characters ignored', jomcharge_bearer_token('Bearer ' . str_repeat('a', 30) . "'--"), null);

// --- http: CORS origin --------------------------------------------------
$origins = 'http://localhost:8686, http://192.168.0.20:8686/';
check('cors off when unset', jomcharge_cors_origin(null, 'http://localhost:8686'), null);
check('single origin always sent', jomcharge_cors_origin('http://localhost:8686', null), 'http://localhost:8686');
check('listed origin echoed', jomcharge_cors_origin($origins, 'http://192.168.0.20:8686'), 'http://192.168.0.20:8686');
check('first listed origin echoed', jomcharge_cors_origin($origins, 'http://localhost:8686'), 'http://localhost:8686');
check('unlisted origin refused', jomcharge_cors_origin($origins, 'http://evil.example'), null);
check('list without request origin sends none', jomcharge_cors_origin($origins, null), null);
check('blank setting sends none', jomcharge_cors_origin(' , ', 'http://localhost:8686'), null);

check('JSON body parsed', jomcharge_json_body('{"email":"a@b.co"}'), ['email' => 'a@b.co']);
check('empty body is empty', jomcharge_json_body(''), []);
check('bad JSON refused', api_error(fn () => jomcharge_json_body('{nope')), '400: Request body must be JSON.');
check('JSON list refused', api_error(fn () => jomcharge_json_body('[1,2]')), '400: Request body must be a JSON object.');
check('JSON string refused', api_error(fn () => jomcharge_json_body('"hi"')), '400: Request body must be a JSON object.');
check('huge body refused', api_error(fn () => jomcharge_json_body(str_repeat(' ', 8193))), '413: Request is too large.');
check('public user has no password hash', jomcharge_public_user(['id' => '3', 'name' => 'A', 'email' => 'a@b.co', 'password_hash' => 'x']), ['id' => 3, 'name' => 'A', 'email' => 'a@b.co', 'is_admin' => false]);

check('transaction shaped with UTC time', jomcharge_public_transaction(['id' => '7', 'kind' => 'charge', 'amount_sen' => '-500', 'balance_after_sen' => '1500', 'created_unix' => '1797328800', 'user_id' => '9']), ['id' => 7, 'kind' => 'charge', 'amount_sen' => -500, 'balance_after_sen' => 1500, 'created_at' => '2026-12-15T10:00:00Z']);
check('transaction without time', jomcharge_public_transaction(['id' => 1, 'kind' => 'top_up', 'amount_sen' => 1000, 'balance_after_sen' => 1000, 'created_unix' => null])['created_at'], null);

check('station id accepted', jomcharge_check_station_id(12), 12);
check('station id as string refused', api_error(fn () => jomcharge_check_station_id('12')), '422: Choose a station.');
check('zero station id refused', api_error(fn () => jomcharge_check_station_id(0)), '422: Choose a station.');

$configFile = tempnam(sys_get_temp_dir(), 'jc') . '.php';
file_put_contents($configFile, "<?php return ['A' => 'from-file', 'BLANK' => '  '];");
check('local config read', jomcharge_local_config($configFile)['A'], 'from-file');
check('missing local config is empty', jomcharge_local_config($configFile . '.missing'), []);
unlink($configFile);
putenv('JOMCHARGE_TEST_SETTING=  keep spaces ');
check('environment wins and keeps the exact value', jomcharge_env('JOMCHARGE_TEST_SETTING'), '  keep spaces ');
putenv('JOMCHARGE_TEST_SETTING= ');
check('blank setting is unset', jomcharge_env('JOMCHARGE_TEST_SETTING'), null);
putenv('JOMCHARGE_TEST_SETTING');


check('no reports summarise to nothing', jomcharge_summarise_reports([]), []);
check('reports are counted per station, newest sets last', jomcharge_summarise_reports([
    ['station_id' => 7, 'outcome' => 'working', 'reported_unix' => 1765000000],
    ['station_id' => 9, 'outcome' => 'working', 'reported_unix' => 1765000100],
    ['station_id' => 7, 'outcome' => 'not_working', 'reported_unix' => 1765778700],
]), [
    7 => ['working' => 1, 'not_working' => 1, 'last_outcome' => 'not_working', 'last_reported_at' => '2025-12-15T06:05:00Z'],
    9 => ['working' => 1, 'not_working' => 0, 'last_outcome' => 'working', 'last_reported_at' => '2025-12-06T05:48:20Z'],
]);
check('unknown outcomes are ignored', jomcharge_summarise_reports([
    ['station_id' => 7, 'outcome' => 'broken', 'reported_unix' => 1765000000],
]), []);
check('outcome accepted', jomcharge_check_outcome('not_working'), 'not_working');
check('other outcome refused', api_error(fn () => jomcharge_check_outcome('maybe')), '422: Say whether charging worked.');


check('public user carries the admin flag', jomcharge_public_user(['id' => '3', 'name' => 'A', 'email' => 'a@b.c', 'is_admin' => 1])['is_admin'], true);
check('public user without the flag is not admin', jomcharge_public_user(['id' => 3, 'name' => 'A', 'email' => 'a@b.c'])['is_admin'], false);
check('admin status accepted', jomcharge_check_admin_status('Under Maintenance'), 'Under Maintenance');
check('null admin status clears', jomcharge_check_admin_status(null), null);
check('other admin status refused', api_error(fn () => jomcharge_check_admin_status('Broken')), '422: Choose Operational, Under Maintenance or Not Operational.');
check('admin status is case-sensitive', api_error(fn () => jomcharge_check_admin_status('operational')), '422: Choose Operational, Under Maintenance or Not Operational.');
check('admin report row shaped', jomcharge_admin_report([
    'station_id' => '2', 'station_name' => 'Mersing', 'user_id' => '5',
    'reporter_name' => 'Aina', 'outcome' => 'working', 'reported_unix' => 1765778700,
]), [
    'station_id' => 2, 'station_name' => 'Mersing', 'user_id' => 5,
    'reporter_name' => 'Aina', 'outcome' => 'working', 'reported_at' => '2025-12-15T06:05:00Z',
]);


echo "{$passes} passed, {$failures} failed\n";
exit($failures === 0 ? 0 : 1);
