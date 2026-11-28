-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 03_indexes.sql (Task 5 - Indexes in sat_index & Plan Comparison)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;



-- FOREIGN KEY INDEXES (All in sat_index)
-- Justification: Speeds up joins and avoids full child-table locks/scans when deleting operators.

CREATE INDEX idx_satellites_operator_id
    ON satellites (operator_id)
    TABLESPACE sat_index;


-- Justification: Accelerates filtering and joins by orbital regime lookup.
CREATE INDEX idx_satellites_orbit_type_id
    ON satellites (orbit_type_id)
    TABLESPACE sat_index;


-- Justification: Supports fast pass lookups and ON DELETE CASCADE cleanup per satellite.
CREATE INDEX idx_passes_satellite_id
    ON tracking_passes (satellite_id)
    TABLESPACE sat_index;


-- Justification: Speeds up pass queries grouped or filtered by ground station.
CREATE INDEX idx_passes_station_id
    ON tracking_passes (station_id)
    TABLESPACE sat_index;


-- Justification: Accelerates conjunction lookups for primary protected satellites.
CREATE INDEX idx_conj_primary_sat_id
    ON conjunction_events (primary_sat_id)
    TABLESPACE sat_index;


-- Justification: Accelerates conjunction lookups for secondary satellites and debris.
CREATE INDEX idx_conj_secondary_sat_id
    ON conjunction_events (secondary_sat_id)
    TABLESPACE sat_index;


-- Justification: Speeds up alert retrieval and ON DELETE CASCADE cleanup for conjunction events.
CREATE INDEX idx_alerts_conjunction_id
    ON conjunction_alerts (conjunction_id)
    TABLESPACE sat_index;


-- Justification: Speeds up operator-specific alert queues and ON DELETE SET NULL updates.
CREATE INDEX idx_alerts_operator_id
    ON conjunction_alerts (operator_id)
    TABLESPACE sat_index;



-- FREQUENTLY QUERIED, COMPOSITE & FUNCTION-BASED INDEXES (All in sat_index)
-- Justification: Frequently filters conjunctions by severity tier and approach timestamp.
CREATE INDEX idx_conj_risk_tca
    ON conjunction_events (risk_level, closest_approach_utc)
    TABLESPACE sat_index;


-- Composite Index Justification: Optimizes pass window lookups and ordering by satellite, station, and start time.
CREATE INDEX idx_passes_sat_station_start
    ON tracking_passes (satellite_id, station_id, pass_start_utc)
    TABLESPACE sat_index;


-- Function-Based Index Justification: Supports case-insensitive searches on object_name using UPPER(object_name).
CREATE INDEX idx_satellites_upper_name
    ON satellites (UPPER(object_name))
    TABLESPACE sat_index;



-- 3. EXECUTION PLAN COMPARISON (BEFORE vs. AFTER INDEX)
-- Step A: Check plan for filtering by risk_level BEFORE a dedicated single-column index on risk_level
EXPLAIN PLAN FOR
SELECT conjunction_id, primary_sat_id, secondary_sat_id, miss_distance_km
  FROM conjunction_events
 WHERE risk_level = 'CRITICAL';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Step B: Create index on risk_level in sat_index
CREATE INDEX idx_conj_risk_level
    ON conjunction_events (risk_level)
    TABLESPACE sat_index;


-- Gather optimizer statistics so the plan reflects the new index accurately
EXEC DBMS_STATS.GATHER_TABLE_STATS(ownname => USER, tabname => 'CONJUNCTION_EVENTS');

-- Step C: Check plan AFTER adding idx_conj_risk_level
EXPLAIN PLAN FOR
SELECT conjunction_id, primary_sat_id, secondary_sat_id, miss_distance_km
  FROM conjunction_events
 WHERE risk_level = 'CRITICAL';

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);


-- Verify all indexes created in sat_index
SELECT index_name,
       table_name,
       tablespace_name,
       index_type,
       uniqueness,
       status
  FROM user_indexes
 WHERE tablespace_name = 'SAT_INDEX'
 ORDER BY table_name, index_name;