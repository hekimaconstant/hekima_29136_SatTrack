-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 10_validation.sql (Post-Load Data Integrity, Constraint & Index Checks)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ROW COUNTS ACROSS STAGING AND CORE TABLES
SELECT 'STG_SATELLITES_RAW' AS table_name, COUNT(*) AS row_count FROM stg_satellites_raw
UNION ALL
SELECT 'STG_PASSES_CONJUNCTIONS_RAW', COUNT(*) FROM stg_passes_conjunctions_raw
UNION ALL
SELECT 'OPERATORS', COUNT(*) FROM operators
UNION ALL
SELECT 'ORBIT_TYPES', COUNT(*) FROM orbit_types
UNION ALL
SELECT 'GROUND_STATIONS', COUNT(*) FROM ground_stations
UNION ALL
SELECT 'SATELLITES', COUNT(*) FROM satellites
UNION ALL
SELECT 'TRACKING_PASSES', COUNT(*) FROM tracking_passes
UNION ALL
SELECT 'CONJUNCTION_EVENTS', COUNT(*) FROM conjunction_events
UNION ALL
SELECT 'CONJUNCTION_ALERTS', COUNT(*) FROM conjunction_alerts;



-- CONSTRAINT & OBJECT VALIDATION CHECKS
SELECT constraint_name,
       table_name,
       constraint_type,
       status,
       validated
FROM user_constraints
ORDER BY table_name, constraint_type, constraint_name;

SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE status <> 'VALID'
ORDER BY object_type, object_name;

-- TABLESPACE PLACEMENT CHECK (sat_data vs sat_index vs sat_temp)
SELECT segment_name,
       segment_type,
       tablespace_name,
       ROUND(bytes / 1024 / 1024, 2) AS size_mb
FROM user_segments
WHERE tablespace_name IN ('SAT_DATA', 'SAT_INDEX', 'SAT_TEMP')
ORDER BY tablespace_name, segment_type, segment_name;



-- ORPHAN RECORD & DOMAIN CHECKS
SELECT COUNT(*) AS orphan_satellites_operator
FROM satellites s
WHERE s.operator_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM operators o WHERE o.operator_id = s.operator_id);

SELECT COUNT(*) AS orphan_satellites_orbit
FROM satellites s
WHERE s.orbit_type_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM orbit_types ot WHERE ot.orbit_type_id = s.orbit_type_id);

SELECT COUNT(*) AS orphan_passes_satellite
FROM tracking_passes tp
WHERE NOT EXISTS (SELECT 1 FROM satellites s WHERE s.satellite_id = tp.satellite_id);

SELECT COUNT(*) AS orphan_passes_station
FROM tracking_passes tp
WHERE NOT EXISTS (SELECT 1 FROM ground_stations gs WHERE gs.station_id = tp.station_id);

SELECT COUNT(*) AS orphan_conj_primary
FROM conjunction_events ce
WHERE NOT EXISTS (SELECT 1 FROM satellites s WHERE s.satellite_id = ce.primary_sat_id);

SELECT COUNT(*) AS orphan_conj_secondary
FROM conjunction_events ce
WHERE NOT EXISTS (SELECT 1 FROM satellites s WHERE s.satellite_id = ce.secondary_sat_id);

SELECT COUNT(*) AS orphan_alerts_conjunction
FROM conjunction_alerts ca
WHERE NOT EXISTS (SELECT 1 FROM conjunction_events ce WHERE ce.conjunction_id = ca.conjunction_id);

SELECT COUNT(*) AS orphan_alerts_operator
FROM conjunction_alerts ca
WHERE ca.operator_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM operators o WHERE o.operator_id = ca.operator_id);

SELECT COUNT(*) AS invalid_altitude_cnt
FROM satellites
WHERE altitude_km IS NOT NULL AND altitude_km < 0;

SELECT COUNT(*) AS invalid_prob_cnt
FROM conjunction_events
WHERE collision_probability < 0 OR collision_probability > 1;

-- DUPLICATE NATURAL KEY CHECK ON SATELLITES
SELECT norad_cat_id, COUNT(*) AS dup_cnt
FROM satellites
GROUP BY norad_cat_id
HAVING COUNT(*) > 1;