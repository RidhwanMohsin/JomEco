<?php
declare(strict_types=1);

/*
 * Settings come from environment variables. Hosts that cannot set them
 * (common on cPanel shared hosting) can instead copy config.example.php to
 * config.local.php next to it, outside the public folder. config.local.php
 * holds secrets: it is git-ignored and must never be committed or served.
 */

/** The setting [$name], or null when it is unset or blank. */
function jomcharge_env(string $name): ?string
{
    $value = getenv($name);
    if (is_string($value) && trim($value) !== '') {
        return $value;
    }
    $file = jomcharge_local_config();
    $value = $file[$name] ?? null;
    return is_string($value) && trim($value) !== '' ? $value : null;
}

/** @return array<string, mixed> */
function jomcharge_local_config(?string $path = null): array
{
    static $cache = [];
    $path ??= dirname(__DIR__) . '/config.local.php';
    if (!array_key_exists($path, $cache)) {
        $loaded = is_file($path) ? require $path : [];
        $cache[$path] = is_array($loaded) ? $loaded : [];
    }
    return $cache[$path];
}
