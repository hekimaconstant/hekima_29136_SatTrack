-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 09_cascade_tests.sql (Task 4 - Referential Delete Rule Proofs)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- Insert into parent and child rows for referential action tests
INSERT INTO operators (operator_id, operator_name, country_code, contact_email, status)
VALUES (9901, 'Cascade Test Operator', 'RWA', 'cascade_test@satops.rw', 'ACTIVE');

INSERT INTO orbit_types (orbit_type_id, orbit_code, orbit_name, min_altitude_km, max_altitude_km)
VALUES (9901, 'TLEO', 'Test LEO', 160, 2000);

INSERT INTO ground_stations (station_id, station_code, station_name, latitude_deg, longitude_deg, elevation_m, station_status)
VALUES (9901, 'TST-GS-01', 'Test Ground Station', -1.9441, 30.0619, 1495, 'ONLINE');

INSERT INTO satellites (satellite_id, norad_cat_id, object_name, object_type, operator_id, orbit_type_id, launch_date, inclination_deg, altitude_km, operational_status)
VALUES (9901, 990001, 'SAT-CASCADE-1', 'PAYLOAD', 9901, 9901, DATE '2024-05-01', 51.6, 520, 'OPERATIONAL');

INSERT INTO satellites (satellite_id, norad_cat_id, object_name, object_type, operator_id, orbit_type_id, launch_date, inclination_deg, altitude_km, operational_status)
VALUES (9902, 990002, 'DEBRIS-CASCADE-2', 'DEBRIS', NULL, 9901, DATE '2018-03-10', 51.6, 535, 'DECAYING');

INSERT INTO tracking_passes (pass_id, satellite_id, station_id, pass_start_utc, pass_end_utc, max_elevation_deg, signal_quality_db)
VALUES (9901, 9901, 9901, TIMESTAMP '2026-11-25 10:00:00', TIMESTAMP '2026-11-25 10:12:00', 64.5, 22.4);

INSERT INTO conjunction_events (conjunction_id, primary_sat_id, secondary_sat_id, closest_approach_utc, miss_distance_km, collision_probability, risk_level)
VALUES (9901, 9901, 9902, TIMESTAMP '2026-11-26 04:30:00', 0.4500, 0.00025000, 'HIGH');

INSERT INTO conjunction_alerts (alert_id, conjunction_id, operator_id, ack_status)
VALUES (9901, 9901, 9901, 'PENDING');

COMMIT;

-- ----------------------------------------------------------------------------
-- TEST A: NO ACTION (Expected: ORA-02292 child record found)
-- Deleting ORBIT_TYPES 9901 is blocked because SATELLITES 9901 & 9902 reference it
-- ----------------------------------------------------------------------------
DELETE FROM orbit_types WHERE orbit_type_id = 9901;

-- ----------------------------------------------------------------------------
-- TEST B: ON DELETE SET NULL
-- Deleting OPERATORS 9901 sets SATELLITES.operator_id and CONJUNCTION_ALERTS.operator_id to NULL
-- ----------------------------------------------------------------------------
SELECT satellite_id, object_name, operator_id
  FROM satellites
 WHERE satellite_id = 9901;

DELETE FROM operators WHERE operator_id = 9901;

SELECT satellite_id, object_name, operator_id
  FROM satellites
 WHERE satellite_id = 9901;

SELECT alert_id, conjunction_id, operator_id
  FROM conjunction_alerts
 WHERE alert_id = 9901;

-- ----------------------------------------------------------------------------
-- TEST C: ON DELETE CASCADE
-- Deleting SATELLITES 9901 automatically deletes child TRACKING_PASSES 9901
-- ----------------------------------------------------------------------------
SELECT COUNT(*) AS passes_before_delete
  FROM tracking_passes
 WHERE satellite_id = 9901;

DELETE FROM satellites WHERE satellite_id = 9901;

SELECT COUNT(*) AS passes_after_delete
  FROM tracking_passes
 WHERE satellite_id = 9901;

-- Clean up remaining test rows
DELETE FROM conjunction_events WHERE conjunction_id = 9901;
DELETE FROM satellites WHERE satellite_id = 9902;
DELETE FROM ground_stations WHERE station_id = 9901;
DELETE FROM orbit_types WHERE orbit_type_id = 9901;
COMMIT;