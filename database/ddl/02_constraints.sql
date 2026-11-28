-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 02_constraints.sql (Task 3 & 4 - Named Constraints & Verification)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

-- 1. PRIMARY KEYS
ALTER TABLE operators
    ADD CONSTRAINT pk_operators PRIMARY KEY (operator_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE orbit_types
    ADD CONSTRAINT pk_orbit_types PRIMARY KEY (orbit_type_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE ground_stations
    ADD CONSTRAINT pk_ground_stations PRIMARY KEY (station_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE satellites
    ADD CONSTRAINT pk_satellites PRIMARY KEY (satellite_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE tracking_passes
    ADD CONSTRAINT pk_tracking_passes PRIMARY KEY (pass_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE conjunction_events
    ADD CONSTRAINT pk_conjunction_events PRIMARY KEY (conjunction_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE conjunction_alerts
    ADD CONSTRAINT pk_conjunction_alerts PRIMARY KEY (alert_id)
    USING INDEX TABLESPACE sat_index;

-- 2. UNIQUE CONSTRAINTS
ALTER TABLE operators
    ADD CONSTRAINT uq_operators_name UNIQUE (operator_name)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE operators
    ADD CONSTRAINT uq_operators_email UNIQUE (contact_email)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE orbit_types
    ADD CONSTRAINT uq_orbit_types_code UNIQUE (orbit_code)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE ground_stations
    ADD CONSTRAINT uq_ground_stations_code UNIQUE (station_code)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE satellites
    ADD CONSTRAINT uq_satellites_norad UNIQUE (norad_cat_id)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE tracking_passes
    ADD CONSTRAINT uq_passes_window UNIQUE (satellite_id, station_id, pass_start_utc)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE conjunction_events
    ADD CONSTRAINT uq_conj_pair_tca UNIQUE (primary_sat_id, secondary_sat_id, closest_approach_utc)
    USING INDEX TABLESPACE sat_index;

ALTER TABLE conjunction_alerts
    ADD CONSTRAINT uq_alerts_conj_op UNIQUE (conjunction_id, operator_id)
    USING INDEX TABLESPACE sat_index;

-- 3. CHECK CONSTRAINTS
ALTER TABLE operators
    ADD CONSTRAINT ck_operators_country CHECK (LENGTH(TRIM(country_code)) = 3);

ALTER TABLE operators
    ADD CONSTRAINT ck_operators_status CHECK (status IN ('ACTIVE', 'SUSPENDED', 'INACTIVE'));

ALTER TABLE orbit_types
    ADD CONSTRAINT ck_orbit_types_min_alt CHECK (min_altitude_km >= 0);

ALTER TABLE orbit_types
    ADD CONSTRAINT ck_orbit_types_max_alt CHECK (max_altitude_km > min_altitude_km);

ALTER TABLE ground_stations
    ADD CONSTRAINT ck_ground_stations_lat CHECK (latitude_deg BETWEEN -90 AND 90);

ALTER TABLE ground_stations
    ADD CONSTRAINT ck_ground_stations_lon CHECK (longitude_deg BETWEEN -180 AND 180);

ALTER TABLE ground_stations
    ADD CONSTRAINT ck_ground_stations_elev CHECK (elevation_m >= -500);

ALTER TABLE ground_stations
    ADD CONSTRAINT ck_ground_stations_status CHECK (station_status IN ('ONLINE', 'MAINTENANCE', 'OFFLINE'));

ALTER TABLE satellites
    ADD CONSTRAINT ck_satellites_obj_type CHECK (object_type IN ('PAYLOAD', 'ROCKET_BODY', 'DEBRIS', 'UNKNOWN'));

ALTER TABLE satellites
    ADD CONSTRAINT ck_satellites_launch_date CHECK (launch_date >= DATE '1957-10-04');

ALTER TABLE satellites
    ADD CONSTRAINT ck_satellites_inclination CHECK (inclination_deg BETWEEN 0 AND 180);

ALTER TABLE satellites
    ADD CONSTRAINT ck_satellites_altitude CHECK (altitude_km >= 100);

ALTER TABLE satellites
    ADD CONSTRAINT ck_satellites_status CHECK (operational_status IN ('OPERATIONAL', 'DECAYING', 'RETIRED', 'DEORBITED'));

ALTER TABLE tracking_passes
    ADD CONSTRAINT ck_passes_time_order CHECK (pass_end_utc > pass_start_utc);

ALTER TABLE tracking_passes
    ADD CONSTRAINT ck_passes_elevation CHECK (max_elevation_deg BETWEEN 0 AND 90);

ALTER TABLE tracking_passes
    ADD CONSTRAINT ck_passes_snr CHECK (signal_quality_db BETWEEN -50 AND 100);

ALTER TABLE conjunction_events
    ADD CONSTRAINT ck_conj_distinct_sats CHECK (primary_sat_id <> secondary_sat_id);

ALTER TABLE conjunction_events
    ADD CONSTRAINT ck_conj_miss_dist CHECK (miss_distance_km >= 0);

ALTER TABLE conjunction_events
    ADD CONSTRAINT ck_conj_prob CHECK (collision_probability BETWEEN 0 AND 1);

ALTER TABLE conjunction_events
    ADD CONSTRAINT ck_conj_risk_level CHECK (risk_level IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL'));

ALTER TABLE conjunction_alerts
    ADD CONSTRAINT ck_alerts_ack_status CHECK (ack_status IN ('PENDING', 'ACKNOWLEDGED', 'RESOLVED'));

-- 4. FOREIGN KEY CONSTRAINTS (With Task 4 Referential Actions)
ALTER TABLE satellites
    ADD CONSTRAINT fk_satellites_operators FOREIGN KEY (operator_id)
    REFERENCES operators (operator_id) ON DELETE SET NULL;

ALTER TABLE satellites
    ADD CONSTRAINT fk_satellites_orbit_types FOREIGN KEY (orbit_type_id)
    REFERENCES orbit_types (orbit_type_id);

ALTER TABLE tracking_passes
    ADD CONSTRAINT fk_passes_satellites FOREIGN KEY (satellite_id)
    REFERENCES satellites (satellite_id) ON DELETE CASCADE;

ALTER TABLE tracking_passes
    ADD CONSTRAINT fk_passes_stations FOREIGN KEY (station_id)
    REFERENCES ground_stations (station_id);

ALTER TABLE conjunction_events
    ADD CONSTRAINT fk_conj_primary_sat FOREIGN KEY (primary_sat_id)
    REFERENCES satellites (satellite_id);

ALTER TABLE conjunction_events
    ADD CONSTRAINT fk_conj_secondary_sat FOREIGN KEY (secondary_sat_id)
    REFERENCES satellites (satellite_id);

ALTER TABLE conjunction_alerts
    ADD CONSTRAINT fk_alerts_conjunction FOREIGN KEY (conjunction_id)
    REFERENCES conjunction_events (conjunction_id) ON DELETE CASCADE;

ALTER TABLE conjunction_alerts
    ADD CONSTRAINT fk_alerts_operator FOREIGN KEY (operator_id)
    REFERENCES operators (operator_id) ON DELETE SET NULL;

-- 5. VERIFY ALL CONSTRAINTS ARE ENABLED AND VALIDATED
SHOW CON_NAME;

SELECT constraint_name,
       constraint_type,
       table_name,
       status,
       validated
  FROM user_constraints
 WHERE table_name IN (
       'OPERATORS', 'ORBIT_TYPES', 'GROUND_STATIONS',
       'SATELLITES', 'TRACKING_PASSES', 'CONJUNCTION_EVENTS', 'CONJUNCTION_ALERTS'
 )
 ORDER BY table_name, constraint_type, constraint_name;