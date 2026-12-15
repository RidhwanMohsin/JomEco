<?php
declare(strict_types=1);

require_once __DIR__ . '/config.php';

/**
 * Shared request and response handling for the JSON endpoints.
 */

final class ApiError extends RuntimeException
{
    public function __construct(public readonly int $status, string $message)
    {
        parent::__construct($message);
    }
}

/**
 * Sends CORS headers when configured, answers OPTIONS, and rejects methods
 * not in [$allowed]. Every response from here on is JSON and never cached.
 *
 * @param list<string> $allowed
 */
function jomcharge_start_request(array $allowed): string
{
    $allowedOrigin = jomcharge_env('JOMCHARGE_ALLOWED_ORIGIN');
    if ($allowedOrigin !== null) {
        header('Access-Control-Allow-Origin: ' . trim($allowedOrigin));
        header('Access-Control-Allow-Methods: ' . implode(', ', [...$allowed, 'OPTIONS']));
        header('Access-Control-Allow-Headers: Authorization, Content-Type');
        header('Vary: Origin');
    }

    $method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
    if ($method === 'OPTIONS') {
        http_response_code(204);
        exit;
    }
    header('Content-Type: application/json; charset=UTF-8');
    header('Cache-Control: no-store');
    if (!in_array($method, $allowed, true)) {
        header('Allow: ' . implode(', ', [...$allowed, 'OPTIONS']));
        jomcharge_send(405, ['error' => 'Method not allowed.']);
    }
    return $method;
}

/** Writes a JSON response and stops. */
function jomcharge_send(int $status, ?array $body = null): never
{
    http_response_code($status);
    if ($body !== null) {
        echo json_encode($body, JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    }
    exit;
}

/**
 * Decodes a JSON object request body (at most 8 KB).
 *
 * @return array<string, mixed>
 */
function jomcharge_json_body(?string $raw = null): array
{
    $raw ??= (string) file_get_contents('php://input', length: 8193);
    if (strlen($raw) > 8192) {
        throw new ApiError(413, 'Request is too large.');
    }
    if (trim($raw) === '') {
        return [];
    }
    try {
        $data = json_decode($raw, true, 8, JSON_THROW_ON_ERROR);
    } catch (JsonException) {
        throw new ApiError(400, 'Request body must be JSON.');
    }
    if (!is_array($data) || array_is_list($data) && $data !== []) {
        throw new ApiError(400, 'Request body must be a JSON object.');
    }
    return $data;
}

/** The bearer token from an Authorization header value, or null. */
function jomcharge_bearer_token(?string $header): ?string
{
    if ($header === null || !preg_match('/^\s*Bearer\s+([A-Za-z0-9_-]{20,200})\s*$/', $header, $match)) {
        return null;
    }
    return $match[1];
}

/** The Authorization header of the current request, if any. */
function jomcharge_authorization_header(): ?string
{
    $value = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? null;
    if ($value === null && function_exists('getallheaders')) {
        foreach (getallheaders() as $name => $headerValue) {
            if (strcasecmp($name, 'Authorization') === 0) {
                $value = $headerValue;
            }
        }
    }
    return is_string($value) ? $value : null;
}

/**
 * Runs [$handler] and turns errors into JSON. Unexpected errors are logged
 * and shown only as a generic message. The handler ends by calling
 * jomcharge_send(); PHP closes the database connection when the script ends.
 */
function jomcharge_handle(string $label, callable $handler): never
{
    try {
        $handler();
        jomcharge_send(500, ['error' => 'No response.']);
    } catch (ApiError $error) {
        jomcharge_send($error->status, ['error' => $error->getMessage()]);
    } catch (Throwable $error) {
        error_log("{$label} failed: " . $error->getMessage());
        jomcharge_send(500, ['error' => 'Something went wrong. Try again.']);
    }
}
