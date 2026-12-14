<?php
declare(strict_types=1);

/**
 * Opens a mysqli connection using credentials from environment variables.
 *
 * @param string $userVariable     Environment variable holding the user name.
 * @param string $passwordVariable Environment variable holding the password.
 */
function jomcharge_connect(string $userVariable, string $passwordVariable): mysqli
{
    $host = getenv('JOMCHARGE_DB_HOST') ?: '127.0.0.1';
    $database = getenv('JOMCHARGE_DB_NAME') ?: 'jomcharge_db';
    $username = getenv($userVariable);
    $password = getenv($passwordVariable);

    if ($username === false || $username === '' || $password === false || $password === '') {
        throw new RuntimeException(
            "Set {$userVariable} and {$passwordVariable} before connecting to the database."
        );
    }

    mysqli_report(MYSQLI_REPORT_ERROR | MYSQLI_REPORT_STRICT);
    $connection = mysqli_init();
    // Return INT and DOUBLE columns as PHP numbers instead of strings.
    $connection->options(MYSQLI_OPT_INT_AND_FLOAT_NATIVE, true);
    $connection->real_connect($host, $username, $password, $database);
    $connection->set_charset('utf8mb4');
    return $connection;
}
