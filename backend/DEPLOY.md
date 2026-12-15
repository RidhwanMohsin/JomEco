# Putting the JomCharge backend online

A checklist for moving the API from your laptop (XAMPP) to a hosted server,
so the app works on real phones anywhere. Wallet money stays sample money.

## 1. Choose a host

Any host with **PHP 8.2+** (extensions `mysqli` with mysqlnd, `curl`,
`mbstring`), **MySQL 8 or MariaDB 10.4+**, **HTTPS** and **cron** works:

- cPanel shared hosting (cheapest; Malaysian hosts are fine)
- a small VPS (more control; you manage updates)

You also need a domain or subdomain, for example `api.yourdomain.my`.

## 2. Upload

Upload the whole `backend` folder, then set the site's **document root to
`backend/public`**. Only `public/` may be reachable from the web; `src/`,
the SQL files, the scripts and `config.local.php` must not be.

Check: `https://api.yourdomain.my/get_stations.php` returns stations, and
`https://api.yourdomain.my/sync_stations.php` and
`https://api.yourdomain.my/config.local.php` both return 404.

## 3. Database

1. Create the database and two users in the host's panel: one for the API,
   one for the station sync. Use long random passwords.
2. Run `schema.sql` (fresh install) in phpMyAdmin.
3. Run `grants.sql`, after changing every `'…'@'127.0.0.1'` to the users
   and host your provider gave you. On cPanel, where you cannot run GRANT,
   give the API user these rights instead: SELECT and UPDATE on `stations`
   (it only ever changes `status_override`), SELECT on `station_connectors`;
   SELECT, INSERT, UPDATE, DELETE on `users`, `auth_tokens`, `wallets`,
   `wallet_transactions`, `login_attempts`, `favourite_stations` and
   `station_reports`. Give the sync user SELECT, INSERT, UPDATE, DELETE
   on `stations` and `station_connectors` only.
4. Never open MySQL to the internet.

Make your own account admin after signing up in the app (phpMyAdmin, SQL):

```sql
UPDATE users SET is_admin = 1 WHERE email = 'you@example.com';
```

Moving your local stations instead of re-syncing: export `stations` and
`station_connectors` only. Do not copy `users` or wallet tables from the
laptop.

## 4. Settings and secrets

Set these as environment variables in the host panel. If the host has no
such setting, copy `config.example.php` to `config.local.php` in the
`backend` folder (next to it, **not** in `public/`) and fill it in.

| Setting | Value |
|---|---|
| `JOMCHARGE_DB_HOST`, `JOMCHARGE_DB_NAME` | from the host |
| `JOMCHARGE_DB_USER`, `JOMCHARGE_DB_PASSWORD` | the API user |
| `JOMCHARGE_SYNC_DB_USER`, `JOMCHARGE_SYNC_DB_PASSWORD` | the sync user |
| `OPENCHARGEMAP_API_KEY` | your Open Charge Map key |
| `JOMCHARGE_ALLOWED_ORIGIN` | leave empty for the phone app |

Keep every secret on the server. None of them belong in the app.

## 5. Daily station sync

Add a cron job (host panel → Cron Jobs), once a day at night:

```
30 3 * * * /usr/local/bin/php /home/USER/backend/sync_stations.php >> /home/USER/station-sync.log 2>&1
```

Run it once by hand first and check the log. (On the laptop,
`register_sync_task.ps1` schedules the same thing in Task Scheduler.)

## 6. Build the app against the server

Release builds only accept an HTTPS address:

```powershell
flutter build appbundle --release --dart-define=API_ENDPOINT=https://api.yourdomain.my/get_stations.php
```

Every endpoint is found next to `get_stations.php`. Sign the bundle with
your own upload key before sending it to Google Play.

## 7. Before real users

- Test sign-up, top-up, charging fee, favourites, password change and
  account deletion against the live server.
- Write a short privacy notice (PDPA): what is stored (name, email, wallet
  history, favourites), why, and that users can delete their account in
  Wallet → Account.
- Back up the database daily (most panels have this).
- Forgot-password needs an email service; add it once the server is live.
