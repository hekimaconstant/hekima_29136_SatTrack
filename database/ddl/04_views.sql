-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 04_views.sql (Task 6 - Reporting, Summary & Protected Views)
-- ============================================================================


ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;


-- REPORTING VIEW (Multi-Table Join)
-- Purpose: Combines satellites, operators, orbit types, ground stations, and
-- tracking passes into a single readable operational pass report.
CREATE OR REPLACE VIEW vw_satellite_pass_report AS
SELECT tp.pass_id,
       s.norad_cat_id,
       s.object_name,
       s.object_type,
       ot.orbit_code,
       NVL(op.operator_name, 'UNASSIGNED / DEBRIS') AS operator_name,
       gs.station_code,
       gs.station_name,
       tp.pass_start_utc,
       tp.pass_end_utc,
       ROUND(
           (CAST(tp.pass_end_utc AS DATE) - CAST(tp.pass_start_utc AS DATE)) * 24 * 60,
           2
       ) AS duration_minutes,
       tp.max_elevation_deg,
       tp.signal_quality_db
  FROM tracking_passes tp
  JOIN satellites s
    ON tp.satellite_id = s.satellite_id
  JOIN orbit_types ot
    ON s.orbit_type_id = ot.orbit_type_id
  JOIN ground_stations gs
    ON tp.station_id = gs.station_id
  LEFT JOIN operators op
    ON s.operator_id = op.operator_id;

-- SUMMARY VIEW (GROUP BY Aggregation)
-- Purpose: Summarizes conjunction events and minimum/average miss distances
-- grouped by risk level and orbital regime of the primary satellite.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_conjunction_risk_summary AS
SELECT ot.orbit_code,
       ce.risk_level,
       COUNT(*) AS total_conjunctions,
       ROUND(MIN(ce.miss_distance_km), 4) AS min_miss_distance_km,
       ROUND(AVG(ce.miss_distance_km), 4) AS avg_miss_distance_km,
       ROUND(MAX(ce.collision_probability), 8) AS max_collision_prob
  FROM conjunction_events ce
  JOIN satellites s
    ON ce.primary_sat_id = s.satellite_id
  JOIN orbit_types ot
    ON s.orbit_type_id = ot.orbit_type_id
 GROUP BY ot.orbit_code, ce.risk_level;




-- PROTECTED VIEW (WITH CHECK OPTION)
-- Purpose: Exposes only 'CRITICAL' conjunction alerts for immediate action and
-- uses WITH CHECK OPTION so any insert/update through the view must keep
-- ack_status = 'PENDING'.
CREATE OR REPLACE VIEW vw_pending_critical_alerts AS
SELECT ca.alert_id,
       ca.conjunction_id,
       ca.operator_id,
       ca.alert_sent_utc,
       ca.ack_status,
       ce.risk_level,
       ce.miss_distance_km,
       ce.closest_approach_utc
  FROM conjunction_alerts ca
  JOIN conjunction_events ce
    ON ca.conjunction_id = ce.conjunction_id
 WHERE ce.risk_level = 'CRITICAL'
   AND ca.ack_status = 'PENDING'
  WITH CHECK OPTION;



-- QUERY EACH VIEW & VERIFY VIEW METADATA
SELECT view_name, read_only
  FROM user_views
 WHERE view_name IN (
       'VW_SATELLITE_PASS_REPORT',
       'VW_CONJUNCTION_RISK_SUMMARY',
       'VW_PENDING_CRITICAL_ALERT_CHECK'
     )
 ORDER BY view_name;

SELECT * FROM vw_satellite_pass_report FETCH FIRST 15 ROWS ONLY;
SELECT * FROM vw_conjunction_risk_summary ORDER BY orbit_code, risk_level;
SELECT * FROM vw_pending_critical_alerts ORDER BY closest_approach_utc;