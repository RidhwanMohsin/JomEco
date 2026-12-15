-- Adds favourite stations per account.
-- Safe to run more than once (uses IF NOT EXISTS). Afterwards apply
-- grants.sql again: it also lets the API change a password and delete an
-- account when the user asks. Fresh installs use schema.sql instead.

USE jomcharge_db;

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
