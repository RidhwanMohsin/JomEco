<?php
declare(strict_types=1);

require_once __DIR__ . '/http.php';

/*
 * App accounts, login tokens and the per-user wallet.
 * Wallet money is sample money for the prototype: no real payment is taken.
 */

const JOMCHARGE_TOKEN_DAYS = 30;
const JOMCHARGE_MAX_FAILED_LOGINS = 5;
const JOMCHARGE_LOGIN_WINDOW_MINUTES = 15;
/** Fee to unlock a connector, in sen. Must match the app's charging offer. */
const JOMCHARGE_UNLOCK_FEE_SEN = 500;
/** Top-up amounts the app offers, in sen. */
const JOMCHARGE_TOP_UP_AMOUNTS_SEN = [1000, 2000, 5000, 10000];
/** Highest balance a wallet may hold: RM10,000.00. */
const JOMCHARGE_MAX_BALANCE_SEN = 1000000;

// --- Validation (pure, unit tested) ------------------------------------

function jomcharge_clean_name(mixed $name): string
{
    if (!is_string($name)) {
        throw new ApiError(422, 'Enter your name.');
    }
    $name = trim(preg_replace('/\s+/u', ' ', $name) ?? '');
    if ($name === '') {
        throw new ApiError(422, 'Enter your name.');
    }
    if (mb_strlen($name) > 80) {
        throw new ApiError(422, 'Name must be 80 characters or fewer.');
    }
    return $name;
}

function jomcharge_clean_email(mixed $email): string
{
    if (!is_string($email)) {
        throw new ApiError(422, 'Enter a valid email address.');
    }
    $email = strtolower(trim($email));
    if (strlen($email) > 190 || filter_var($email, FILTER_VALIDATE_EMAIL) === false) {
        throw new ApiError(422, 'Enter a valid email address.');
    }
    return $email;
}

function jomcharge_check_new_password(mixed $password): string
{
    if (!is_string($password) || strlen($password) < 8) {
        throw new ApiError(422, 'Password must be at least 8 characters.');
    }
    // bcrypt only uses the first 72 bytes.
    if (strlen($password) > 72) {
        throw new ApiError(422, 'Password must be 72 characters or fewer.');
    }
    if (trim($password) === '') {
        throw new ApiError(422, 'Password cannot be only spaces.');
    }
    return $password;
}

function jomcharge_check_top_up_amount(mixed $amountSen): int
{
    if (!is_int($amountSen) || !in_array($amountSen, JOMCHARGE_TOP_UP_AMOUNTS_SEN, true)) {
        throw new ApiError(422, 'Choose RM10, RM20, RM50 or RM100.');
    }
    return $amountSen;
}

function jomcharge_format_rm(int $sen): string
{
    return 'RM' . number_format($sen / 100, 2);
}

/** A new random token (base64url, 43 characters). */
function jomcharge_new_token(): string
{
    return rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
}

function jomcharge_token_hash(string $token): string
{
    return hash('sha256', $token);
}

/** @param array{id:int|string,name:string,email:string,is_admin?:int|string|bool} $row */
function jomcharge_public_user(array $row): array
{
    return [
        'id' => (int) $row['id'],
        'name' => $row['name'],
        'email' => $row['email'],
        'is_admin' => (bool) ($row['is_admin'] ?? false),
    ];
}

// --- Database ----------------------------------------------------------

/** @return array{id:int,name:string,email:string} */
function jomcharge_register(mysqli $db, string $name, string $email, string $password): array
{
    $hash = password_hash($password, PASSWORD_DEFAULT);
    $db->begin_transaction();
    try {
        $insert = $db->prepare('INSERT INTO users (name, email, password_hash) VALUES (?, ?, ?)');
        $insert->bind_param('sss', $name, $email, $hash);
        $insert->execute();
        $userId = (int) $db->insert_id;

        $wallet = $db->prepare('INSERT INTO wallets (user_id, balance_sen) VALUES (?, 0)');
        $wallet->bind_param('i', $userId);
        $wallet->execute();
        $db->commit();
    } catch (mysqli_sql_exception $error) {
        $db->rollback();
        if ($error->getCode() === 1062) {
            throw new ApiError(409, 'An account with this email already exists. Sign in instead.');
        }
        throw $error;
    }
    return jomcharge_public_user(['id' => $userId, 'name' => $name, 'email' => $email]);
}

/**
 * Checks an email and password. Too many failures for one email in the
 * window are refused before the password is checked.
 *
 * @return array{id:int,name:string,email:string}
 */
function jomcharge_sign_in(mysqli $db, string $email, string $password): array
{
    $window = JOMCHARGE_LOGIN_WINDOW_MINUTES;
    $count = $db->prepare(
        "SELECT COUNT(*) AS failures FROM login_attempts
         WHERE email = ? AND attempted_at > NOW() - INTERVAL {$window} MINUTE"
    );
    $count->bind_param('s', $email);
    $count->execute();
    $failures = (int) $count->get_result()->fetch_assoc()['failures'];
    if ($failures >= JOMCHARGE_MAX_FAILED_LOGINS) {
        throw new ApiError(429, "Too many attempts. Try again in {$window} minutes.");
    }

    $find = $db->prepare('SELECT id, name, email, is_admin, password_hash FROM users WHERE email = ?');
    $find->bind_param('s', $email);
    $find->execute();
    $user = $find->get_result()->fetch_assoc();

    // Verify against a dummy hash for unknown emails, so the response time
    // does not reveal whether an account exists.
    $hash = $user['password_hash'] ?? password_hash('not-a-real-password', PASSWORD_DEFAULT);
    if (!password_verify($password, $hash) || $user === null) {
        $record = $db->prepare('INSERT INTO login_attempts (email) VALUES (?)');
        $record->bind_param('s', $email);
        $record->execute();
        throw new ApiError(401, 'Email or password is incorrect.');
    }

    $clear = $db->prepare('DELETE FROM login_attempts WHERE email = ?');
    $clear->bind_param('s', $email);
    $clear->execute();
    return jomcharge_public_user($user);
}

/** Stores a new token for [$userId] and returns it. Shown to the app once. */
function jomcharge_issue_token(mysqli $db, int $userId): string
{
    $token = jomcharge_new_token();
    $hash = jomcharge_token_hash($token);
    $days = JOMCHARGE_TOKEN_DAYS;
    $insert = $db->prepare(
        "INSERT INTO auth_tokens (user_id, token_hash, created_at, expires_at)
         VALUES (?, ?, UTC_TIMESTAMP(), UTC_TIMESTAMP() + INTERVAL {$days} DAY)"
    );
    $insert->bind_param('is', $userId, $hash);
    $insert->execute();
    return $token;
}

/**
 * The signed-in user for the request's bearer token.
 *
 * @return array{id:int,name:string,email:string}
 */
function jomcharge_require_user(mysqli $db, ?string $authorizationHeader): array
{
    $token = jomcharge_bearer_token($authorizationHeader);
    if ($token === null) {
        throw new ApiError(401, 'Sign in to continue.');
    }
    $hash = jomcharge_token_hash($token);
    $find = $db->prepare(
        'SELECT u.id, u.name, u.email, u.is_admin FROM auth_tokens t
         JOIN users u ON u.id = t.user_id
         WHERE t.token_hash = ? AND t.expires_at > UTC_TIMESTAMP()'
    );
    $find->bind_param('s', $hash);
    $find->execute();
    $user = $find->get_result()->fetch_assoc();
    if ($user === null) {
        throw new ApiError(401, 'Your session has ended. Sign in again.');
    }
    return jomcharge_public_user($user);
}

function jomcharge_revoke_token(mysqli $db, ?string $authorizationHeader): void
{
    $token = jomcharge_bearer_token($authorizationHeader);
    if ($token === null) {
        return;
    }
    $hash = jomcharge_token_hash($token);
    $delete = $db->prepare('DELETE FROM auth_tokens WHERE token_hash = ?');
    $delete->bind_param('s', $hash);
    $delete->execute();
}

function jomcharge_wallet_balance(mysqli $db, int $userId): int
{
    $find = $db->prepare('SELECT balance_sen FROM wallets WHERE user_id = ?');
    $find->bind_param('i', $userId);
    $find->execute();
    $row = $find->get_result()->fetch_assoc();
    if ($row === null) {
        throw new RuntimeException("User {$userId} has no wallet.");
    }
    return (int) $row['balance_sen'];
}

/**
 * Adds [$deltaSen] (negative to deduct) inside one transaction, locking the
 * wallet row so two requests cannot both spend the same money. Records the
 * change and returns the new balance.
 */
function jomcharge_change_balance(mysqli $db, int $userId, int $deltaSen, string $kind): int
{
    $db->begin_transaction();
    try {
        $lock = $db->prepare('SELECT balance_sen FROM wallets WHERE user_id = ? FOR UPDATE');
        $lock->bind_param('i', $userId);
        $lock->execute();
        $row = $lock->get_result()->fetch_assoc();
        if ($row === null) {
            throw new RuntimeException("User {$userId} has no wallet.");
        }
        $balance = (int) $row['balance_sen'];
        $newBalance = $balance + $deltaSen;

        if ($newBalance < 0) {
            $short = jomcharge_format_rm(-$newBalance);
            throw new ApiError(402, "Your balance is too low. Top up at least {$short} to start charging.");
        }
        if ($newBalance > JOMCHARGE_MAX_BALANCE_SEN) {
            $max = jomcharge_format_rm(JOMCHARGE_MAX_BALANCE_SEN);
            throw new ApiError(422, "A wallet can hold up to {$max}.");
        }

        $update = $db->prepare('UPDATE wallets SET balance_sen = ? WHERE user_id = ?');
        $update->bind_param('ii', $newBalance, $userId);
        $update->execute();

        $history = $db->prepare(
            'INSERT INTO wallet_transactions (user_id, kind, amount_sen, balance_after_sen)
             VALUES (?, ?, ?, ?)'
        );
        $history->bind_param('isii', $userId, $kind, $deltaSen, $newBalance);
        $history->execute();
        $db->commit();
        return $newBalance;
    } catch (Throwable $error) {
        $db->rollback();
        throw $error;
    }
}

/** Wallet history entries the app may receive, newest first. */
const JOMCHARGE_HISTORY_LIMIT = 30;

/**
 * Shapes one wallet_transactions row for the app.
 *
 * @param array{id:int|string,kind:string,amount_sen:int|string,balance_after_sen:int|string,created_unix:int|string|null} $row
 */
function jomcharge_public_transaction(array $row): array
{
    $unix = $row['created_unix'] ?? null;
    return [
        'id' => (int) $row['id'],
        'kind' => $row['kind'],
        'amount_sen' => (int) $row['amount_sen'],
        'balance_after_sen' => (int) $row['balance_after_sen'],
        'created_at' => $unix === null ? null : gmdate('Y-m-d\TH:i:s\Z', (int) $unix),
    ];
}

/** The newest wallet changes for [$userId]. Times are UTC. */
function jomcharge_wallet_history(mysqli $db, int $userId): array
{
    $limit = JOMCHARGE_HISTORY_LIMIT;
    $find = $db->prepare(
        "SELECT id, kind, amount_sen, balance_after_sen,
                UNIX_TIMESTAMP(created_at) AS created_unix
         FROM wallet_transactions WHERE user_id = ?
         ORDER BY created_at DESC, id DESC LIMIT {$limit}"
    );
    $find->bind_param('i', $userId);
    $find->execute();
    $rows = $find->get_result()->fetch_all(MYSQLI_ASSOC);
    return array_map('jomcharge_public_transaction', $rows);
}

/** Checks [$password] against [$userId]'s hash; 403 when it is wrong. */
function jomcharge_confirm_password(mysqli $db, int $userId, mixed $password): void
{
    $find = $db->prepare('SELECT password_hash FROM users WHERE id = ?');
    $find->bind_param('i', $userId);
    $find->execute();
    $row = $find->get_result()->fetch_assoc();
    if (!is_string($password) || $row === null || !password_verify($password, $row['password_hash'])) {
        throw new ApiError(403, 'Your current password is incorrect.');
    }
}

/**
 * Sets a new password after checking the current one, and signs out every
 * other device. The token in [$keepTokenHash] stays valid.
 */
function jomcharge_change_password(
    mysqli $db,
    int $userId,
    mixed $currentPassword,
    mixed $newPassword,
    string $keepTokenHash
): void {
    $new = jomcharge_check_new_password($newPassword);
    jomcharge_confirm_password($db, $userId, $currentPassword);
    if ($new === $currentPassword) {
        throw new ApiError(422, 'Choose a password different from your current one.');
    }

    $hash = password_hash($new, PASSWORD_DEFAULT);
    $db->begin_transaction();
    try {
        $update = $db->prepare('UPDATE users SET password_hash = ? WHERE id = ?');
        $update->bind_param('si', $hash, $userId);
        $update->execute();
        $others = $db->prepare('DELETE FROM auth_tokens WHERE user_id = ? AND token_hash <> ?');
        $others->bind_param('is', $userId, $keepTokenHash);
        $others->execute();
        $db->commit();
    } catch (Throwable $error) {
        $db->rollback();
        throw $error;
    }
}

/**
 * Deletes the account after checking the password. The database removes
 * its tokens, wallet, history and favourites (ON DELETE CASCADE).
 */
function jomcharge_delete_account(mysqli $db, int $userId, mixed $password): void
{
    jomcharge_confirm_password($db, $userId, $password);
    $delete = $db->prepare('DELETE FROM users WHERE id = ?');
    $delete->bind_param('i', $userId);
    $delete->execute();
}
