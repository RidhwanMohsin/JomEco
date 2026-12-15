-- Adds an admin flag to accounts. Admins can set a station's status by
-- hand (stations.status_override) and remove driver reports.
-- Safe to run more than once (MariaDB 10.4+: ADD COLUMN IF NOT EXISTS; on
-- MySQL 8 remove IF NOT EXISTS and run it once). Apply grants.sql again
-- afterwards. Make an account admin by hand, as root:
--   UPDATE users SET is_admin = 1 WHERE email = '<their email>';

USE jomcharge_db;

ALTER TABLE users ADD COLUMN IF NOT EXISTS is_admin TINYINT(1) NOT NULL DEFAULT 0;
