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
