-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 08_constraint_tests.sql
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- Seed temporary parent rows for testing
INSERT INTO operators (operator_id, operator_name, country_code, contact_email)
VALUES (9991, 'Test Space Agency', 'RWA', 'ops@testspace.rw');

INSERT INTO orbit_types (orbit_type_id, orbit_code, orbit_name, min_altitude_km, max_altitude_km)
VALUES (9991, 'TESTLEO', 'Test Low Earth Orbit', 160, 2000);

COMMIT;

-- 1. PRIMARY KEY VIOLATION
INSERT INTO operators (operator_id, operator_name, country_code, contact_email)
VALUES (9991, 'Duplicate PK Agency', 'USA', 'dup_pk@testspace.org');

-- 2. UNIQUE CONSTRAINT VIOLATION
INSERT INTO operators (operator_id, operator_name, country_code, contact_email)
VALUES (9992, 'Another Agency', 'FRA', 'ops@testspace.rw');

-- 3. NOT NULL VIOLATION
INSERT INTO operators (operator_id, operator_name, country_code, contact_email)
VALUES (9993, NULL, 'KEN', 'nullname@testspace.ke');

-- 4. CHECK CONSTRAINT VIOLATION
INSERT INTO satellites (satellite_id, norad_cat_id, object_name, object_type, operator_id, orbit_type_id, inclination_deg, altitude_km)
VALUES (9991, 999991, 'Sub-Orbital FailSat', 'PAYLOAD', 9991, 9991, 51.6, 45);

-- 5. FOREIGN KEY VIOLATION
INSERT INTO satellites (satellite_id, norad_cat_id, object_name, object_type, operator_id, orbit_type_id, inclination_deg, altitude_km)
VALUES (9992, 999992, 'Orphan OrbitSat', 'PAYLOAD', 9991, 88888, 51.6, 550);


-- Clean up temporary test rows
DELETE FROM orbit_types WHERE orbit_type_id = 9991;
DELETE FROM operators WHERE operator_id = 9991;
COMMIT;