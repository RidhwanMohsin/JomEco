-- JomCharge database schema for a fresh setup (MySQL 8 / MariaDB 10.4+).
--
-- Run once as an administrative user (for example root in phpMyAdmin), before
-- configure_database_users.ps1 and the first station sync. Existing installs
-- that already applied the README ALTERs and add_status_override.sql do not
-- need this file.

CREATE DATABASE IF NOT EXISTS jomcharge_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_general_ci;

USE jomcharge_db;

CREATE TABLE IF NOT EXISTS stations (
  -- Local row id, returned by get_stations.php.
  id INT NOT NULL AUTO_INCREMENT,
  -- Station title; sync_stations.php truncates to 255 characters.
  name VARCHAR(255) NOT NULL,
  latitude DOUBLE NOT NULL,
  longitude DOUBLE NOT NULL,
  -- Upstream Open Charge Map status; sync truncates to 50 characters.
  status VARCHAR(50) NULL DEFAULT 'Available',
  -- Local status set by hand; takes precedence over status when non-empty.
  status_override VARCHAR(50) NULL DEFAULT NULL,
  -- Open Charge Map POI id. NULL for manually entered rows. The unique key
  -- lets the sync upsert with ON DUPLICATE KEY UPDATE.
  ocm_id BIGINT UNSIGNED NULL DEFAULT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_stations_ocm_id (ocm_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
