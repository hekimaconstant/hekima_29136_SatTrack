-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 07_load_tables.sql (Task 9 - Parent-to-Child Data Load)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- Reload safely in parent/child reverse order.
-- TRUNCATE resets identity columns and removes the previous demonstration data.
TRUNCATE TABLE conjunction_alerts;
TRUNCATE TABLE tracking_passes;
TRUNCATE TABLE conjunction_events;
TRUNCATE TABLE satellites;
TRUNCATE TABLE ground_stations;
TRUNCATE TABLE operators;
TRUNCATE TABLE orbit_types;

INSERT INTO operators (operator_name, country_code, contact_email, status)
SELECT DISTINCT
        operator_name,
        country_code,
        contact_email,
        'ACTIVE'
    FROM stg_satellites_raw
    WHERE operator_name IS NOT NULL
    AND country_code IS NOT NULL
    AND contact_email IS NOT NULL;

INSERT INTO orbit_types (orbit_code, orbit_name, min_altitude_km, max_altitude_km)
SELECT DISTINCT
    orbit_code,
    CASE orbit_code
        WHEN 'LEO' THEN 'Low Earth Orbit'
        WHEN 'MEO' THEN 'Medium Earth Orbit'
        WHEN 'GEO' THEN 'Geostationary Orbit'
        WHEN 'SSO' THEN 'Sun-Synchronous Orbit'
        ELSE orbit_code || ' Orbit'
    END,
    CASE orbit_code
        WHEN 'LEO' THEN 100
        WHEN 'SSO' THEN 100
        WHEN 'MEO' THEN 2001
        WHEN 'GEO' THEN 35786
        ELSE 100
    END,
    CASE orbit_code
        WHEN 'LEO' THEN 2000
        WHEN 'SSO' THEN 2000
        WHEN 'MEO' THEN 35785
        WHEN 'GEO' THEN 36000
        ELSE 40000
    END
FROM stg_satellites_raw
WHERE orbit_code IS NOT NULL;

INSERT INTO ground_stations (station_code, station_name, latitude_deg, longitude_deg, elevation_m, station_status)
SELECT DISTINCT
    station_code,
    station_name,
    TO_NUMBER(latitude_deg),
    TO_NUMBER(longitude_deg),
    TO_NUMBER(elevation_m),
    'ONLINE'
FROM stg_passes_conjunctions_raw
WHERE station_code IS NOT NULL;

COMMIT;

-- LOAD SATELLITES
INSERT INTO satellites (
    norad_cat_id,
    object_name,
    object_type,
    operator_id,
    orbit_type_id,
    launch_date,
    inclination_deg,
    altitude_km,
    operational_status
)
SELECT DISTINCT
       TO_NUMBER(stg.norad_cat_id),
       stg.object_name,
       stg.object_type,
       op.operator_id,
       ot.orbit_type_id,
       CASE WHEN stg.launch_date IS NOT NULL THEN TO_DATE(stg.launch_date, 'YYYY-MM-DD') END,
       TO_NUMBER(stg.inclination_deg),
       TO_NUMBER(stg.altitude_km),
       stg.operational_status
  FROM stg_satellites_raw stg
  JOIN orbit_types ot
    ON ot.orbit_code = stg.orbit_code
  LEFT JOIN operators op
    ON op.operator_name = stg.operator_name;

COMMIT;

-- LOAD CHILD TABLES
INSERT INTO tracking_passes (
    satellite_id,
    station_id,
    pass_start_utc,
    pass_end_utc,
    max_elevation_deg,
    signal_quality_db
)
SELECT DISTINCT
       s.satellite_id,
       gs.station_id,
       TO_TIMESTAMP(stg.pass_start_utc, 'YYYY-MM-DD HH24:MI:SS'),
       TO_TIMESTAMP(stg.pass_end_utc, 'YYYY-MM-DD HH24:MI:SS'),
       TO_NUMBER(stg.max_elevation_deg),
       TO_NUMBER(stg.signal_quality_db)
  FROM stg_passes_conjunctions_raw stg
  JOIN satellites s
    ON s.norad_cat_id = TO_NUMBER(stg.primary_norad_id)
  JOIN ground_stations gs
    ON gs.station_code = stg.station_code;

INSERT INTO conjunction_events (
    primary_sat_id,
    secondary_sat_id,
    closest_approach_utc,
    miss_distance_km,
    collision_probability,
    risk_level
)
SELECT DISTINCT
       s1.satellite_id,
       s2.satellite_id,
       TO_TIMESTAMP(stg.closest_approach_utc, 'YYYY-MM-DD HH24:MI:SS'),
       TO_NUMBER(stg.miss_distance_km),
       TO_NUMBER(stg.collision_probability),
       stg.risk_level
  FROM stg_passes_conjunctions_raw stg
  JOIN satellites s1
    ON s1.norad_cat_id = TO_NUMBER(stg.primary_norad_id)
  JOIN satellites s2
    ON s2.norad_cat_id = TO_NUMBER(stg.secondary_norad_id)
 WHERE s1.satellite_id <> s2.satellite_id;

INSERT INTO conjunction_alerts (
    conjunction_id,
    operator_id,
    ack_status
)
SELECT DISTINCT
       ce.conjunction_id,
       s.operator_id,
       'PENDING'
  FROM conjunction_events ce
  JOIN satellites s
    ON ce.primary_sat_id = s.satellite_id
 WHERE ce.risk_level IN ('HIGH', 'CRITICAL')
   AND NOT EXISTS (
       SELECT 1
         FROM conjunction_alerts ca
        WHERE ca.conjunction_id = ce.conjunction_id
          AND NVL(ca.operator_id, -1) = NVL(s.operator_id, -1)
   );

COMMIT;

-- Row count check across main tables
SELECT 'OPERATORS' AS table_name, COUNT(*) AS row_count FROM operators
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
