-- Adds driver reports: "Charged fine" or "Not working" at a station.
-- One row per driver per station; a new report replaces the old one, so
-- one person cannot flood a station. Safe to run more than once. Apply
-- grants.sql again afterwards. Fresh installs use schema.sql instead.

USE jomcharge_db;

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
