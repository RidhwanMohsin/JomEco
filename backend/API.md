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
    "last_synced_at": "2026-12-14T14:49:42Z"
  }
]
```
