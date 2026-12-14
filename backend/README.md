# Station data sync

`sync_stations.php` imports Open Charge Map stations listed in Johor into the
local `jomcharge_db.stations` table. It queries Malaysia, keeps stations whose
state is Johor (including Johor's alternate name), and uses Johor coordinate
bounds for records whose state field is missing. Repeated runs update matching
records by Open Charge Map ID and leave manually entered rows intact.

For a fresh setup, run `schema.sql` once as an administrative user (for
example in phpMyAdmin). It creates `jomcharge_db` and the full `stations`
table, including `ocm_id` and `status_override`. Then run
`configure_database_users.ps1`.

Older installs created the table by hand and need a nullable, unique `ocm_id`
column:

```sql
ALTER TABLE stations
  ADD COLUMN ocm_id BIGINT UNSIGNED NULL,
  ADD UNIQUE KEY uq_stations_ocm_id (ocm_id),
  MODIFY name VARCHAR(255) NOT NULL;
```

To preserve statuses you set manually while still syncing Open Charge Map
statuses, run `add_status_override.sql` once in phpMyAdmin. Keep the upstream
status in `status`; set `status_override` to a local value such as `Maintenance`.
Clear the override by setting it to `NULL`. For example:

```sql
UPDATE stations
SET status_override = 'Maintenance'
WHERE id = 1;

UPDATE stations
SET status_override = NULL
WHERE id = 1;
```

The API should return `status_override` when it is non-empty, otherwise `status`.
The public endpoint at `public/get_stations.php` implements this while keeping
the existing response shape. Keep sync and setup scripts outside the public web
root.

For local development, start the PHP API from the project root:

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

After confirming it works, schedule that command daily in Windows Task
Scheduler. Flutter reads the resulting rows through `public/get_stations.php`.

## Native mobile deployment

Host `public/get_stations.php` on a PHP 8.2+ server with MySQL/MariaDB and the
`mysqli`, `curl`, and `mbstring` extensions. Use HTTPS and do not expose MySQL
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
