-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 01_prc_register_satellite.sql
-- Purpose: Validates orbital bounds, operator reference, and NORAD uniqueness,
--          then registers a new object in SATELLITES. Demonstrates IN, OUT,
--          and IN OUT parameters.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE OR REPLACE PROCEDURE prc_register_satellite (
    p_norad_cat_id    IN     satellites.norad_cat_id%TYPE,
    p_object_name     IN     satellites.object_name%TYPE,
    p_object_type     IN     satellites.object_type%TYPE,
    p_operator_id     IN     satellites.operator_id%TYPE,
    p_orbit_code      IN     orbit_types.orbit_code%TYPE,
    p_launch_date     IN     satellites.launch_date%TYPE,
    p_inclination_deg IN     satellites.inclination_deg%TYPE,
    p_altitude_km     IN     satellites.altitude_km%TYPE,
    pio_status        IN OUT satellites.operational_status%TYPE,
    po_satellite_id   OUT    satellites.satellite_id%TYPE
)
IS
    v_orbit_type_id orbit_types.orbit_type_id%TYPE;
    v_min_alt_km    orbit_types.min_altitude_km%TYPE;
    v_max_alt_km    orbit_types.max_altitude_km%TYPE;
    v_op_active     operators.status%TYPE;
    v_clean_type    satellites.object_type%TYPE;

    e_invalid_param EXCEPTION;
    e_alt_mismatch  EXCEPTION;
    e_inactive_op   EXCEPTION;
BEGIN
    SAVEPOINT sp_register_satellite;

    v_clean_type := UPPER(TRIM(p_object_type));
    pio_status   := NVL(UPPER(TRIM(pio_status)), 'OPERATIONAL');

    -- Validate basic domain rules
    IF p_norad_cat_id IS NULL OR p_norad_cat_id <= 0
        OR TRIM(p_object_name) IS NULL
        OR v_clean_type NOT IN ('PAYLOAD', 'ROCKET BODY', 'DEBRIS')
        OR p_inclination_deg < 0 OR p_inclination_deg > 180
        OR p_altitude_km <= 0
        OR pio_status NOT IN ('OPERATIONAL', 'ACTIVE', 'RETIRED', 'DECAYING') THEN
            RAISE e_invalid_param;
    END IF;

    -- Resolve orbital regime and altitude envelope from ORBIT_TYPES
    BEGIN
        SELECT orbit_type_id, min_altitude_km, max_altitude_km
          INTO v_orbit_type_id, v_min_alt_km, v_max_alt_km
          FROM orbit_types
         WHERE orbit_code = UPPER(TRIM(p_orbit_code));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20001,
                'Unknown orbit code "' || p_orbit_code || '". Expected LEO, SSO, MEO, or GEO.'
            );
    END;

    IF p_altitude_km < v_min_alt_km OR p_altitude_km > v_max_alt_km THEN
        RAISE e_alt_mismatch;
    END IF;

    -- Validate operator when provided (NULL allowed for unattributed debris)
    IF p_operator_id IS NOT NULL THEN
        BEGIN
            SELECT status
              INTO v_op_active
              FROM operators
             WHERE operator_id = p_operator_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20001,
                    'Operator ID ' || p_operator_id || ' does not exist in OPERATORS.'
                );
        END;

        IF v_op_active <> 'ACTIVE' THEN
            RAISE e_inactive_op;
        END IF;
    END IF;

    -- Insert new satellite record and return generated primary key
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
    ) VALUES (
        p_norad_cat_id,
        UPPER(TRIM(p_object_name)),
        v_clean_type,
        p_operator_id,
        v_orbit_type_id,
        p_launch_date,
        p_inclination_deg,
        p_altitude_km,
        pio_status
    )
    RETURNING satellite_id INTO po_satellite_id;

EXCEPTION
    WHEN e_invalid_param THEN
        ROLLBACK TO sp_register_satellite;
        RAISE_APPLICATION_ERROR(
            -20001,
            'Invalid satellite parameters: verify NORAD ID, object_type, inclination (0-180), and status.'
        );
    WHEN e_alt_mismatch THEN
        ROLLBACK TO sp_register_satellite;
        RAISE_APPLICATION_ERROR(
            -20001,
            'Altitude ' || p_altitude_km || ' km is outside ' || UPPER(TRIM(p_orbit_code)) ||
            ' bounds (' || v_min_alt_km || ' - ' || v_max_alt_km || ' km).'
        );
    WHEN e_inactive_op THEN
        ROLLBACK TO sp_register_satellite;
        RAISE_APPLICATION_ERROR(
            -20001,
            'Cannot assign new spacecraft to INACTIVE operator ID ' || p_operator_id || '.'
        );
    WHEN DUP_VAL_ON_INDEX THEN
        ROLLBACK TO sp_register_satellite;
        RAISE_APPLICATION_ERROR(
            -20001,
            'NORAD Catalog ID ' || p_norad_cat_id || ' is already registered.'
        );
    WHEN OTHERS THEN
        ROLLBACK TO sp_register_satellite;
        RAISE_APPLICATION_ERROR(
            -20099,
            'Unexpected error in prc_register_satellite: ' || SQLERRM
        );
END prc_register_satellite;
/

SHOW ERRORS PROCEDURE prc_register_satellite;