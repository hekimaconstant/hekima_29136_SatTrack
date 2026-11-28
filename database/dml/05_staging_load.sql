-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 05_staging_load.sql (All-Text Staging Tables & Raw Load)
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- ----------------------------------------------------------------------------
-- 1. CREATE ALL-TEXT STAGING TABLES (No constraints so raw rows never reject)
-- ----------------------------------------------------------------------------
CREATE TABLE stg_satellites_raw (
    raw_row_id          VARCHAR2(50),
    norad_cat_id        VARCHAR2(50),
    object_name         VARCHAR2(200),
    object_type         VARCHAR2(50),
    operator_name       VARCHAR2(200),
    country_code        VARCHAR2(50),
    contact_email       VARCHAR2(200),
    orbit_code          VARCHAR2(50),
    launch_date         VARCHAR2(50),
    inclination_deg     VARCHAR2(50),
    altitude_km         VARCHAR2(50),
    operational_status  VARCHAR2(50),
    load_batch_ts       VARCHAR2(50)
) TABLESPACE sat_data;

CREATE TABLE stg_passes_conjunctions_raw (
    raw_row_id              VARCHAR2(50),
    primary_norad_id        VARCHAR2(50),
    secondary_norad_id      VARCHAR2(50),
    station_code            VARCHAR2(50),
    station_name            VARCHAR2(200),
    latitude_deg            VARCHAR2(50),
    longitude_deg           VARCHAR2(50),
    elevation_m             VARCHAR2(50),
    pass_start_utc          VARCHAR2(50),
    pass_end_utc            VARCHAR2(50),
    max_elevation_deg       VARCHAR2(50),
    signal_quality_db       VARCHAR2(50),
    closest_approach_utc    VARCHAR2(50),
    miss_distance_km        VARCHAR2(50),
    collision_probability   VARCHAR2(50),
    risk_level              VARCHAR2(50)
) TABLESPACE sat_data;


-- SEED RAW DATA INTO STAGING (Includes messy spaces, spelling variants, and duplicates to demonstrate Task 8 cleaning; generates 250+ raw rows)
-- Note: If importing an external CSV via SQL Developer Import Data Wizard or
-- SQL*Loader into STG_SATELLITES_RAW, run this block or load your CSV first.

BEGIN
    -- Insert realistic dirty/variant records plus 250 bulk catalog records
    INSERT INTO stg_satellites_raw VALUES ('1', ' 25544 ', '  iss (zarya)  ', 'payload', ' NASA ', 'usa', 'OPS@NASA.GOV ', 'leo', '1998-11-20', '51.640', '408.50', 'active', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('2', '25544', 'ISS (ZARYA)', 'PAYLOAD', 'NASA', 'USA', 'ops@nasa.gov', 'LEO', '1998-11-20', '51.640', '408.50', 'OPERATIONAL', '2026-11-25 18:00:00'); -- Duplicate
    INSERT INTO stg_satellites_raw VALUES ('3', ' 43013 ', ' noaa 20 ', 'sat', ' NOAA ', 'usa', ' satops@noaa.gov ', 'sso', '2017-11-18', '98.700', '824.00', 'operational', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('4', ' 48274 ', ' tiangong ', 'Payload', ' CNSA ', 'chn', ' control@cnsa.cn ', 'LEO', '2021-04-29', '41.470', '389.00', 'OPERATIONAL', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('5', ' 39084 ', ' landsat 8 ', 'PAYLOAD', ' USGS ', 'usa', ' landsat@usgs.gov ', 'SSO', '2013-02-11', '98.200', '705.00', 'operational', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('6', ' 54216 ', ' rwasat-1 ', 'PAYLOAD', ' Rwanda Space Agency ', 'rwa', ' ops@space.gov.rw ', 'LEO', '2019-09-25', '51.600', '402.00', 'ACTIVE', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('7', ' 33591 ', ' noaa 19 ', 'PAYLOAD', 'NOAA', 'USA', 'satops@noaa.gov', 'SSO', '2009-02-06', '99.100', '870.00', 'retired', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('8', ' 22675 ', ' cosmos 2251 deb ', 'space debris', NULL, NULL, NULL, 'LEO', NULL, '74.030', '790.00', 'decaying', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('9', ' 25730 ', ' fengyun 1c deb ', 'debris', NULL, NULL, NULL, 'SSO', NULL, '98.800', '850.00', 'DECAYING', '2026-11-25 18:00:00');
    INSERT INTO stg_satellites_raw VALUES ('10', ' 40115 ', ' iridium 33 deb ', 'debris', NULL, NULL, NULL, 'LEO', NULL, '86.400', '780.00', 'DECAYING', '2026-11-25 18:00:00');

    -- Generate 250 additional satellite & debris rows (IDs 11..260) for 100-500+ target row volume
    FOR i IN 11..260 LOOP
        INSERT INTO stg_satellites_raw (
            raw_row_id, norad_cat_id, object_name, object_type,
            operator_name, country_code, contact_email, orbit_code,
            launch_date, inclination_deg, altitude_km, operational_status, load_batch_ts
        ) VALUES (
            TO_CHAR(i),
            ' ' || TO_CHAR(60000 + i) || ' ',
            CASE WHEN MOD(i, 4) = 0 THEN '  debris-frag-' || i || ' '
                WHEN MOD(i, 5) = 0 THEN '  rbody-stage-' || i || ' '
                ELSE '  starlink-sat-' || i || ' '
            END,
            CASE WHEN MOD(i, 4) = 0 THEN 'space debris'
                WHEN MOD(i, 5) = 0 THEN 'rocket body'
                ELSE 'payload'
            END,
            CASE WHEN MOD(i, 4) IN (0, 1) AND MOD(i, 5) = 0 THEN NULL
                WHEN MOD(i, 3) = 0 THEN ' SpaceX '
                WHEN MOD(i, 3) = 1 THEN ' ESA '
                ELSE ' Rwanda Space Agency '
            END,
            CASE WHEN MOD(i, 3) = 0 THEN 'usa'
                WHEN MOD(i, 3) = 1 THEN 'fra'
                ELSE 'rwa'
            END,
            CASE WHEN MOD(i, 3) = 0 THEN 'conjunctions@spacex.com'
                WHEN MOD(i, 3) = 1 THEN 'sdo@esa.int'
                ELSE 'ops@space.gov.rw'
            END,
            CASE WHEN MOD(i, 5) = 0 THEN 'SSO'
                WHEN MOD(i, 7) = 0 THEN 'MEO'
                WHEN MOD(i, 11) = 0 THEN 'GEO'
                ELSE 'LEO'
            END,
            TO_CHAR(DATE '2015-01-01' + MOD(i * 13, 3500), 'YYYY-MM-DD'),
            TO_CHAR(ROUND(28 + MOD(i * 7, 70) + 0.125, 3)),
            CASE WHEN MOD(i, 11) = 0 THEN '35786.00'
                WHEN MOD(i, 7) = 0 THEN '20200.00'
                ELSE TO_CHAR(420 + MOD(i * 9, 450))
            END,
            CASE WHEN MOD(i, 6) = 0 THEN 'decaying'
                WHEN MOD(i, 9) = 0 THEN 'retired'
                ELSE 'active'
            END,
            '2026-11-25 18:00:00'
        );
    END LOOP;

    -- Seed 260 raw tracking pass & conjunction rows
    FOR j IN 1..260 LOOP
        INSERT INTO stg_passes_conjunctions_raw (
            raw_row_id, primary_norad_id, secondary_norad_id,
            station_code, station_name, latitude_deg, longitude_deg, elevation_m,
            pass_start_utc, pass_end_utc, max_elevation_deg, signal_quality_db,
            closest_approach_utc, miss_distance_km, collision_probability, risk_level
        ) VALUES (
            TO_CHAR(j),
            TO_CHAR(60011 + MOD(j, 240)),
            TO_CHAR(60012 + MOD(j + 15, 240)),
            CASE MOD(j, 4)
                WHEN 0 THEN ' kgl-01 '
                WHEN 1 THEN ' svalbard-02 '
                WHEN 2 THEN ' goldstone-03 '
                ELSE ' kourou-04 '
            END,
            CASE MOD(j, 4)
                WHEN 0 THEN 'Kigali Ground Control'
                WHEN 1 THEN 'Svalbard Satellite Station'
                WHEN 2 THEN 'Goldstone Deep Space Complex'
                ELSE 'Kourou Tracking Station'
            END,
            CASE MOD(j, 4)
                WHEN 0 THEN '-1.944100'
                WHEN 1 THEN '78.229700'
                WHEN 2 THEN '35.426600'
                ELSE '5.236000'
            END,
            CASE MOD(j, 4)
                WHEN 0 THEN '30.061900'
                WHEN 1 THEN '15.407700'
                WHEN 2 THEN '-116.890000'
                ELSE '-52.768000'
            END,
            CASE MOD(j, 4)
                WHEN 0 THEN '1495.00'
                WHEN 1 THEN '458.00'
                WHEN 2 THEN '1001.00'
                ELSE '14.00'
            END,
            TO_CHAR(TIMESTAMP '2026-11-20 00:00:00' + NUMTODSINTERVAL(j * 15, 'MINUTE'), 'YYYY-MM-DD HH24:MI:SS'),
            TO_CHAR(TIMESTAMP '2026-11-20 00:11:00' + NUMTODSINTERVAL(j * 15, 'MINUTE'), 'YYYY-MM-DD HH24:MI:SS'),
            TO_CHAR(ROUND(12 + MOD(j * 3, 75) + 0.5, 2)),
            TO_CHAR(ROUND(8 + MOD(j * 2, 28) + 0.25, 2)),
            TO_CHAR(TIMESTAMP '2026-11-22 00:00:00' + NUMTODSINTERVAL(j * 20, 'MINUTE'), 'YYYY-MM-DD HH24:MI:SS'),
            TO_CHAR(ROUND(0.15 + MOD(j * 17, 50) / 10, 4)),
            CASE WHEN MOD(j, 15) = 0 THEN '0.00125000'
                 WHEN MOD(j, 7) = 0 THEN '0.00035000'
                 ELSE '0.00001200'
            END,
            CASE WHEN MOD(j, 15) = 0 THEN 'critical'
                 WHEN MOD(j, 7) = 0 THEN 'high'
                 WHEN MOD(j, 3) = 0 THEN 'med'
                 ELSE 'low'
            END
        );
    END LOOP;

    COMMIT;
END;
/

SELECT COUNT(*) AS raw_satellites_loaded FROM stg_satellites_raw;
SELECT COUNT(*) AS raw_passes_conj_loaded FROM stg_passes_conjunctions_raw;