# JomCharge API

## `GET /get_stations.php`

Returns every active charging station in Johor as a JSON array. Stations that
Open Charge Map no longer lists are hidden (`is_active = 0`); manually
entered stations are always shown.

- Methods: `GET`, `HEAD`. `OPTIONS` returns `204`. Anything else returns `405`.
- `Cache-Control: public, max-age=60` on success. The data changes once a day
  (sync) or when a status override is set.
- CORS: `Access-Control-Allow-Origin` is sent only when
  `JOMCHARGE_ALLOWED_ORIGIN` is set on the server.

### Station object

| Field | Type | Notes |
|---|---|---|
| `id` | integer | Local id. Stable across syncs. |
| `name` | string | Never empty. |
| `latitude`, `longitude` | number | WGS84 degrees. |
| `status` | string | `status_override` when set, otherwise the Open Charge Map status (for example `Operational`, `Not Operational`, `Planned For Future Date`). `Unknown` when blank. |
| `address_line1`, `address_line2` | string \| null | |
| `town`, `state`, `postcode` | string \| null | `state` is always `Johor` when known. |
| `operator` | string \| null | Network, for example `ChargeSini`, `Gentari`, `CHARGE+`. |
| `usage_type` | string \| null | For example `Public - Membership Required`. |
| `usage_cost` | string \| null | Free text from Open Charge Map, for example `RM1.35/kWh`. Not machine-readable. |
| `number_of_points` | integer \| null | Number of vehicles that can charge at once. |
| `max_power_kw` | number \| null | Highest connector power. |
| `connectors` | array | See below. Empty when unknown. Sorted by power, highest first. |
| `status_updated_at` | string \| null | ISO 8601 UTC, when Open Charge Map last updated the status. |
| `last_synced_at` | string \| null | ISO 8601 UTC, when the sync last saw the station. `null` for manual stations. |
| `driver_reports` | object | Drivers' reports from the last 30 days: `{working, not_working, last_outcome, last_reported_at}`. Counts are integers; `last_outcome` is `working`, `not_working` or `null`; `last_reported_at` is ISO 8601 UTC or `null`. Never says who reported. |

### Connector object

| Field | Type | Notes |
|---|---|---|
| `type` | string | For example `CCS (Type 2)`, `CHAdeMO`, `Type 2 (Socket Only)`, `Type 2 (Tethered Connector)`. `Unknown` when missing. |
| `current_type` | string \| null | `AC (Single-Phase)`, `AC (Three-Phase)` or `DC`. |
| `power_kw` | number \| null | |
| `quantity` | integer \| null | |
| `status` | string \| null | Per-connector status from Open Charge Map. |

### Errors

`500` with `{"error": "Could not load stations."}`. Details go to the PHP
error log, never to the client.

### Example

```json
[
  {
    "id": 4,
    "name": "THE SUMMIT BATU PAHAT (Shopping Mall)",
    "latitude": 1.857076,
    "longitude": 102.934471,
    "status": "Maintenance",
    "address_line1": "The Summit Batu Pahat",
    "address_line2": null,
    "town": "Batu Pahat",
    "state": "Johor",
    "postcode": "83000",
    "operator": "ChargeSini",
    "usage_type": "Public - Membership Required",
    "usage_cost": null,
    "number_of_points": null,
    "max_power_kw": 40.0,
    "connectors": [
      {"type": "CCS (Type 2)", "current_type": "DC", "power_kw": 40.0, "quantity": 1, "status": "Operational"}
    ],
    "status_updated_at": "2026-01-19T03:51:00Z",
    "last_synced_at": "2026-12-14T14:49:42Z",
    "driver_reports": {"working": 2, "not_working": 0, "last_outcome": "working", "last_reported_at": "2026-12-13T09:20:00Z"}
  }
]
```

## Accounts and wallet

All account endpoints send and receive JSON (request bodies up to 8 KB) and
answer with `Cache-Control: no-store`. Every error is
`{"error": "<message for the user>"}`; server faults give a generic `500`
and details go to the PHP error log.

Signed-in endpoints need `Authorization: Bearer <token>`. A token is 43
random characters, valid for 30 days; the database stores only its SHA-256
hash. A missing token gives `401 "Sign in to continue."`, an unknown or
expired one `401 "Your session has ended. Sign in again."`.

Wallet money is **sample money**: no real payment takes place.

| Endpoint | Body | Success |
|---|---|---|
| `POST /auth_register.php` | `{name, email, password}` | `201 {token, user}` |
| `POST /auth_login.php` | `{email, password}` | `200 {token, user}` |
| `POST /auth_logout.php` | (signed in) | `204`, ends this token only |
| `GET /me.php` | (signed in) | `200 {user}` |
| `GET /wallet.php` | (signed in) | `200 {balance_sen}` |
| `POST /wallet_top_up.php` | `{amount_sen}` (signed in) | `200 {balance_sen}` |
| `POST /charging_start.php` | (signed in) | `200 {balance_sen, charged_sen}` |
| `GET /wallet_history.php` | (signed in) | `200 {transactions}`, newest first, up to 30 |
| `GET /favourites.php` | (signed in) | `200 {stations}`, newest favourite first |
| `POST /favourites.php` | `{station_id, favourite}` (signed in) | `200 {stations}` |
| `POST /account_password.php` | `{current_password, new_password}` (signed in) | `204`, signs out other devices |
| `POST /station_report.php` | `{station_id, outcome}` (signed in) | `200 {driver_reports}` |
| `POST /account_delete.php` | `{password}` (signed in) | `204`, deletes everything for the account |

`user` is `{id, name, email, is_admin}`. Amounts are integers in sen (RM1.00 = 100).
### Admin

Admin endpoints answer `403 "Only JomCharge admins can do this."` to anyone
whose account is not marked `is_admin` (set by hand in the database; the
API can read the flag but never change it).

| Endpoint | Body | Success |
|---|---|---|
| `GET /admin_overview.php` | | `200 {totals, reports, overrides}` |
| `POST /admin_station_status.php` | `{station_id, status}` | `200 {station_id, status}` |
| `POST /admin_report_delete.php` | `{station_id, user_id}` | `204` |

- `totals` is `{users, stations, reports_30_days, problem_reports_30_days}`.
- `reports` lists the newest 50 driver reports:
  `{station_id, station_name, user_id, reporter_name, outcome, reported_at}`.
- `overrides` lists stations with a hand-set status:
  `{station_id, station_name, status, source_status}`.
- `status` is `Operational`, `Under Maintenance` or `Not Operational`
  (exact spelling), or `null` to show Open Charge Map's status again. It is
  stored in `stations.status_override` and shown to every driver. The answer
  is the status the app now shows.

A transaction is `{id, kind, amount_sen, balance_after_sen, created_at}`:
`kind` is `top_up` or `charge`, `amount_sen` is negative for money out, and
`created_at` is UTC, for example `2026-12-15T06:05:00Z`.

Rules:

- Name: 1 to 80 characters after trimming. Email: valid, up to 190
  characters, stored lower-case. Password: 8 to 72 bytes, not only spaces.
  Breaking a rule gives `422` with the reason.
- Registering an email already in use gives `409`. A new wallet starts at 0.
- Wrong email or password gives `401 "Email or password is incorrect."` for
  both cases. Five failures for one email within 15 minutes give `429`
  until the window passes.
- Top-up amounts are 1000, 2000, 5000 or 10000 sen; other amounts, or a
  balance above RM10,000, give `422`.
- `charging_start.php` charges the RM5.00 unlock fee on the server. Too low a
  balance gives `402`. Each change is recorded in `wallet_transactions`.
- Favourites take an active station id; an unknown one gives `404`.
  Saving twice or removing one that is not saved is not an error.
- Changing the password needs the current one (`403` when wrong) and a new,
  different one that follows the password rules. Other sessions end.
- A station report's `outcome` is `working` or `not_working`. Each driver
  has one report per station; a new one replaces it. Unknown station: `404`.
- Deleting the account needs the password (`403` when wrong) and removes the
  account's tokens, wallet, history and favourites. It cannot be undone.
