# JomEco backend

The API response is documented in [API.md](API.md).

## Layout

| Path | Purpose |
|---|---|
| `public/` | The only web-reachable folder (document root): `get_stations.php` plus the account and wallet endpoints. |
| `src/` | Shared code: database connection, Open Charge Map mapping, JSON shaping, HTTP helpers, accounts and wallet. |
| `sync_stations.php` | Command-line Open Charge Map import. Not web-reachable. |
| `schema.sql` | Full schema for a fresh database. |
| `migrations/` | Changes for existing databases, applied in order. |
| `grants.sql` | Least-privilege grants for the API and sync accounts. |
| `tests/run_tests.php` | Unit tests for the mapping and JSON shaping. |

## Station data sync

`sync_stations.php` imports Open Charge Map stations in Johor into
`jomcharge_db`. It queries Malaysia, keeps stations whose state is Johor
(including spellings like `JOHOR DARUL TA'ZIM`), and uses Johor's bounding
box for records with no state. For each station it stores the address,
operator, usage type, price text, number of points and status date, and
replaces its rows in `station_connectors` (type, AC/DC, kW, quantity).

Repeated runs update stations by Open Charge Map ID and leave manually entered
rows (no `ocm_id`) alone. A synced station that Open Charge Map no longer lists
is marked `is_active = 0`, which hides it from the API without deleting it. As
a safeguard, a run that sees fewer than half of the active synced stations
skips that step and logs a warning.

## Database setup

Fresh setup, as an administrative user (for example root in phpMyAdmin):

1. Run `schema.sql`.
2. Run `.\backend\configure_database_users.ps1`. It creates the accounts,
   applies `grants.sql` and stores new passwords in your Windows user
   environment.

Existing database: run the files in `migrations/` that you have not applied
yet, in order, then apply `grants.sql` as root. Applying `grants.sql` alone
does not change passwords; re-running `configure_database_users.ps1` does.

- `000_add_status_override.sql`: adds `status_override`.
- `001_station_details.sql`: adds address, operator, price, connectors and
  `is_active`. Uses `ADD COLUMN IF NOT EXISTS`, which MariaDB supports and
  MySQL 8 does not; on MySQL 8, remove `IF NOT EXISTS` and run it once.
- `002_users_wallets.sql`: adds `users`, `auth_tokens`, `wallets`,
  `wallet_transactions` and `login_attempts` for sign-in and the sample
  wallet. Apply `grants.sql` again afterwards so the API account can use them.
- `003_favourites_account.sql`: adds `favourite_stations`. Apply `grants.sql`
  again afterwards; it also lets the API change passwords and delete an
  account at the user's request.
- `004_station_reports.sql`: adds `station_reports` for drivers' "Charged
  fine" / "Not working" reports. Apply `grants.sql` again afterwards. Until
  then stations load without reports.
- `005_admin.sql`: adds `users.is_admin`. Apply `grants.sql` again
  afterwards, then make an account admin by hand as root:
  `UPDATE users SET is_admin = 1 WHERE email = '<email>';`. Admins get Admin
  tools in Wallet and can set a station's status from its sheet.

Very old installs created `stations` by hand and also need:

```sql
ALTER TABLE stations
  ADD COLUMN ocm_id BIGINT UNSIGNED NULL,
  ADD UNIQUE KEY uq_stations_ocm_id (ocm_id),
  MODIFY name VARCHAR(255) NOT NULL;
```

## Status overrides

Keep the upstream status in `status` and set `status_override` to a local value
such as `Maintenance`. The API returns the override when it is non-empty. The
sync account cannot change it. Clear it with `NULL`:

```sql
UPDATE stations SET status_override = 'Maintenance' WHERE id = 1;
UPDATE stations SET status_override = NULL WHERE id = 1;
```

## Tests

```powershell
C:\xampp\php\php.exe .\backend\tests\run_tests.php
```

## Local development

Start the PHP API from the project root:

```powershell
.\backend\configure_database_users.ps1
.\backend\run_api_server.ps1
```

Run the database setup once. It creates a read-only API account and a separate
sync account with only the required station-column permissions, then stores
their generated passwords in Windows user environment variables. The API
account cannot modify station rows. The sync account can read and update only
the upstream-synced columns; it cannot change the local status override. The
setup script uses the local XAMPP `root` account to provision these accounts;
the API and sync scripts do not use `root`.

The API server serves only the `public` folder on `localhost:8080`, keeping
sync and setup scripts private. Keep its terminal open while using the Android
emulator. The app reaches the host through
`http://10.0.2.2:8080/get_stations.php`.

If the account API cannot be reached at launch, choose **Browse map as guest**
to open the map without removing the saved sign-in. Guest mode does not enable
wallet or account actions, and station data still requires the API; start the
local server above and use **Retry** to load it.

The API sends no CORS header by default; the Android and iOS apps do not
need one. To call it from a browser (for example a Flutter web build), set
`JOMCHARGE_ALLOWED_ORIGIN` to that exact origin, such as
`http://localhost:5000`, as a Windows user environment variable or in the
host's server environment.

Set `OPENCHARGEMAP_API_KEY` as a Windows user environment variable. Do not put
the key in Flutter or commit it to source control. The API and sync scripts
read their separate database credentials from Windows user environment
variables.

Run a one-time sync with:

```powershell
.\backend\run_station_sync.ps1
```

After confirming it works, schedule it daily with
`.\backend\register_sync_task.ps1` (Windows Task Scheduler, 03:30). Flutter reads the resulting rows through `public/get_stations.php`.

## Native mobile deployment

Step-by-step checklist: [DEPLOY.md](DEPLOY.md). Hosts without environment
variables can use `config.local.php` (copy `config.example.php`).

Upload the `backend` folder to a PHP 8.2+ server with MySQL/MariaDB and the
`mysqli` (mysqlnd), `curl`, and `mbstring` extensions. Point the document
root at `backend/public` so `src/`, the scripts and the SQL files stay private. Use HTTPS and do not expose MySQL
to the public internet. The local XAMPP server is not a public mobile backend.

Create separate database users through the hosting provider: the API user needs
only `SELECT` on the columns used by the endpoint; the sync user needs the
upstream station columns for `SELECT`, `INSERT`, and `UPDATE`. Configure
`JOMCHARGE_DB_HOST`, `JOMCHARGE_DB_NAME`, `JOMCHARGE_DB_USER`,
`JOMCHARGE_DB_PASSWORD`, `JOMCHARGE_SYNC_DB_USER`,
`JOMCHARGE_SYNC_DB_PASSWORD`, and `OPENCHARGEMAP_API_KEY` in the provider's
server-side environment settings. Keep the Open Charge Map key on the server;
never include it in the mobile app.

Debug builds fall back to the emulator URL above. Profile and release
builds have no fallback: the app refuses to load stations without an HTTPS
`API_ENDPOINT`, and Android release builds fail at build time without one.
Build the mobile app with the final HTTPS API URL:

```powershell
flutter build appbundle --release --dart-define=API_ENDPOINT=https://your-domain.example/api/get_stations.php
```

Keep `sync_stations.php` outside the public document root and schedule it using
the host's cron or scheduled-job feature. For iOS, use `flutter build ipa` with
the same `--dart-define`; building and signing it requires macOS and Xcode or a
cloud macOS build service. The production build cannot be finalized until you
choose a hosting provider and HTTPS domain.
