-- Least-privilege grants for the JomCharge database accounts.
-- Applied by configure_database_users.ps1 after it creates the accounts.
-- Re-run it alone as root after a migration; it does not change passwords.

USE jomcharge_db;

-- API account: read-only, only the columns get_stations.php returns or filters on.
GRANT SELECT (
    id, name, latitude, longitude, status, status_override,
    address_line1, address_line2, town, state, postcode,
    operator_name, usage_type, usage_cost, number_of_points,
    ocm_status_updated_at, last_synced_at, is_active
  ) ON jomcharge_db.stations TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT (station_id, connector_type, current_type, power_kw, quantity, status)
  ON jomcharge_db.station_connectors TO 'jomcharge_api'@'127.0.0.1';

-- Sync account: writes only upstream columns. It cannot touch status_override.
GRANT SELECT (
    id, ocm_id, name, latitude, longitude, status,
    address_line1, address_line2, town, state, postcode,
    operator_name, usage_type, usage_cost, number_of_points,
    ocm_status_updated_at, last_synced_at, is_active
  ),
  INSERT (
    ocm_id, name, latitude, longitude, status,
    address_line1, address_line2, town, state, postcode,
    operator_name, usage_type, usage_cost, number_of_points,
    ocm_status_updated_at
  ),
  UPDATE (
    name, latitude, longitude, status,
    address_line1, address_line2, town, state, postcode,
    operator_name, usage_type, usage_cost, number_of_points,
    ocm_status_updated_at, last_synced_at, is_active
  ) ON jomcharge_db.stations TO 'jomcharge_sync'@'127.0.0.1';
GRANT SELECT, INSERT, DELETE
  ON jomcharge_db.station_connectors TO 'jomcharge_sync'@'127.0.0.1';
