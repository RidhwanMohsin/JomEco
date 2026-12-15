-- JomCharge database schema for a fresh setup (MySQL 8 / MariaDB 10.4+).
--
-- Run once as an administrative user (for example root in phpMyAdmin), then
-- run configure_database_users.ps1 and the first station sync. Existing
-- installs should apply the files in migrations/ instead.

CREATE DATABASE IF NOT EXISTS jomcharge_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_general_ci;

USE jomcharge_db;

CREATE TABLE IF NOT EXISTS stations (
  -- Local row id, returned by get_stations.php.
  id INT NOT NULL AUTO_INCREMENT,
  -- Station title; the sync truncates to 255 characters.
  name VARCHAR(255) NOT NULL,
  latitude DOUBLE NOT NULL,
  longitude DOUBLE NOT NULL,
  -- Upstream Open Charge Map status; the sync truncates to 50 characters.
  status VARCHAR(50) NULL DEFAULT 'Available',
  -- Local status set by hand; takes precedence over status when non-empty.
  status_override VARCHAR(50) NULL DEFAULT NULL,
  -- Open Charge Map POI id. NULL for manually entered rows. The unique key
  -- lets the sync upsert with ON DUPLICATE KEY UPDATE.
  ocm_id BIGINT UNSIGNED NULL DEFAULT NULL,
  address_line1 VARCHAR(255) NULL DEFAULT NULL,
  address_line2 VARCHAR(255) NULL DEFAULT NULL,
  town VARCHAR(100) NULL DEFAULT NULL,
  state VARCHAR(100) NULL DEFAULT NULL,
  postcode VARCHAR(20) NULL DEFAULT NULL,
  operator_name VARCHAR(255) NULL DEFAULT NULL,
  -- For example "Public - Membership Required".
  usage_type VARCHAR(100) NULL DEFAULT NULL,
  -- Free text from Open Charge Map, for example "RM1.35/kWh".
  usage_cost VARCHAR(255) NULL DEFAULT NULL,
  number_of_points SMALLINT UNSIGNED NULL DEFAULT NULL,
  -- UTC. When Open Charge Map last updated the status.
  ocm_status_updated_at DATETIME NULL DEFAULT NULL,
  -- UTC. When the sync last saw this station upstream.
  last_synced_at DATETIME NULL DEFAULT NULL,
  -- 0 when Open Charge Map no longer lists the station. Hidden by the API.
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  PRIMARY KEY (id),
  UNIQUE KEY uq_stations_ocm_id (ocm_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- One row per connector type at a station. The sync replaces a station's
-- connectors on every run.
CREATE TABLE IF NOT EXISTS station_connectors (
  id INT NOT NULL AUTO_INCREMENT,
  station_id INT NOT NULL,
  ocm_connection_id BIGINT UNSIGNED NULL DEFAULT NULL,
  -- For example "CCS (Type 2)", "CHAdeMO", "Type 2 (Socket Only)".
  connector_type VARCHAR(100) NOT NULL DEFAULT 'Unknown',
  -- "AC (Single-Phase)", "AC (Three-Phase)" or "DC".
  current_type VARCHAR(20) NULL DEFAULT NULL,
  power_kw DECIMAL(7,2) NULL DEFAULT NULL,
  quantity SMALLINT UNSIGNED NULL DEFAULT NULL,
  status VARCHAR(50) NULL DEFAULT NULL,
  PRIMARY KEY (id),
  KEY ix_station_connectors_station (station_id),
  CONSTRAINT fk_station_connectors_station
    FOREIGN KEY (station_id) REFERENCES stations (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- App accounts, login tokens and a server-side wallet (sample money).
CREATE TABLE IF NOT EXISTS users (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(80) NOT NULL,
  -- Stored lower-case and trimmed, so lookups are exact.
  email VARCHAR(190) NOT NULL,
  -- password_hash() output. The plain password is never stored.
  password_hash VARCHAR(255) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  -- Set by hand (migration 005). Admins can override station status.
  is_admin TINYINT(1) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- One row per signed-in device. Only a SHA-256 hash of the token is kept,
-- so a database leak does not reveal usable tokens.
CREATE TABLE IF NOT EXISTS auth_tokens (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NOT NULL,
  token_hash CHAR(64) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  expires_at DATETIME NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_auth_tokens_hash (token_hash),
  KEY ix_auth_tokens_user (user_id),
  CONSTRAINT fk_auth_tokens_user
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Balance in sen (RM1.00 = 100). The server is the only place it changes.
CREATE TABLE IF NOT EXISTS wallets (
  user_id INT UNSIGNED NOT NULL,
  balance_sen INT UNSIGNED NOT NULL DEFAULT 0,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id),
  CONSTRAINT fk_wallets_user
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Every balance change, for history and checking. Positive = top-up.
CREATE TABLE IF NOT EXISTS wallet_transactions (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id INT UNSIGNED NOT NULL,
  kind VARCHAR(20) NOT NULL,
  amount_sen INT NOT NULL,
  balance_after_sen INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_wallet_transactions_user (user_id, created_at),
  CONSTRAINT fk_wallet_transactions_user
    FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Failed sign-ins, for rate limiting. Cleared for an email on success.
CREATE TABLE IF NOT EXISTS login_attempts (
  id INT UNSIGNED NOT NULL AUTO_INCREMENT,
  email VARCHAR(190) NOT NULL,
  attempted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY ix_login_attempts_email (email, attempted_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- Favourite stations per account (migration 003).
CREATE TABLE IF NOT EXISTS favourite_stations (
  user_id INT UNSIGNED NOT NULL,
  station_id INT NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, station_id),
  KEY ix_favourite_stations_station (station_id),
  CONSTRAINT fk_favourite_stations_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_favourite_stations_station FOREIGN KEY (station_id)
    REFERENCES stations (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Driver reports per station (migration 004).
CREATE TABLE IF NOT EXISTS station_reports (
  user_id INT UNSIGNED NOT NULL,
  station_id INT NOT NULL,
  outcome ENUM('working', 'not_working') NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, station_id),
  KEY ix_station_reports_recent (station_id, created_at),
  CONSTRAINT fk_station_reports_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT fk_station_reports_station FOREIGN KEY (station_id)
    REFERENCES stations (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
