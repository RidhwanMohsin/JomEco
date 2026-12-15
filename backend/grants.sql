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

-- API account: app accounts and wallets. It can create users and tokens,
-- read and change balances, and add wallet history rows. It cannot change
-- a user's name or email after sign-up (password changes and account
-- deletion are granted further down, for migration 003).
GRANT SELECT (id, name, email, password_hash, created_at), INSERT (name, email, password_hash)
  ON jomcharge_db.users TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT, INSERT, DELETE ON jomcharge_db.auth_tokens TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT, INSERT, UPDATE (balance_sen) ON jomcharge_db.wallets TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT, INSERT ON jomcharge_db.wallet_transactions TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT, INSERT, DELETE ON jomcharge_db.login_attempts TO 'jomcharge_api'@'127.0.0.1';

-- Migration 003. The API may change a password hash (the user must give
-- the current password) and delete an account (the user must confirm with
-- the password); the database removes that user's tokens, wallet, history
-- and favourites with it.
GRANT UPDATE (password_hash), DELETE ON jomcharge_db.users TO 'jomcharge_api'@'127.0.0.1';
GRANT SELECT, INSERT, DELETE ON jomcharge_db.favourite_stations TO 'jomcharge_api'@'127.0.0.1';

-- Migration 004. Drivers' "Charged fine" / "Not working" reports. Reading
-- them is public through get_stations.php (counts only, never who).
GRANT SELECT, INSERT, UPDATE (outcome, created_at)
  ON jomcharge_db.station_reports TO 'jomcharge_api'@'127.0.0.1';

-- Migration 005. The API reads the admin flag (it can never set it: that is
-- done by hand as root), and admins can set a station's status override
-- and remove driver reports.
GRANT SELECT (is_admin) ON jomcharge_db.users TO 'jomcharge_api'@'127.0.0.1';
GRANT UPDATE (status_override) ON jomcharge_db.stations TO 'jomcharge_api'@'127.0.0.1';
GRANT DELETE ON jomcharge_db.station_reports TO 'jomcharge_api'@'127.0.0.1';
