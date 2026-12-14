-- Adds station details, connectors and upstream-removal tracking to an
-- existing jomcharge_db (one that already has ocm_id and status_override).
-- Safe to run more than once on MariaDB 10.4+ (uses IF NOT EXISTS).
-- Afterwards apply grants.sql so the API and sync accounts can use the new
-- columns. Fresh installs use schema.sql instead.

USE jomcharge_db;

ALTER TABLE stations
  ADD COLUMN IF NOT EXISTS address_line1 VARCHAR(255) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS address_line2 VARCHAR(255) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS town VARCHAR(100) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS state VARCHAR(100) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS postcode VARCHAR(20) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS operator_name VARCHAR(255) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS usage_type VARCHAR(100) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS usage_cost VARCHAR(255) NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS number_of_points SMALLINT UNSIGNED NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS ocm_status_updated_at DATETIME NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS last_synced_at DATETIME NULL DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS is_active TINYINT(1) NOT NULL DEFAULT 1;

CREATE TABLE IF NOT EXISTS station_connectors (
  id INT NOT NULL AUTO_INCREMENT,
  station_id INT NOT NULL,
  ocm_connection_id BIGINT UNSIGNED NULL DEFAULT NULL,
  connector_type VARCHAR(100) NOT NULL DEFAULT 'Unknown',
  current_type VARCHAR(20) NULL DEFAULT NULL,
  power_kw DECIMAL(7,2) NULL DEFAULT NULL,
  quantity SMALLINT UNSIGNED NULL DEFAULT NULL,
  status VARCHAR(50) NULL DEFAULT NULL,
  PRIMARY KEY (id),
  KEY ix_station_connectors_station (station_id),
  CONSTRAINT fk_station_connectors_station
    FOREIGN KEY (station_id) REFERENCES stations (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
