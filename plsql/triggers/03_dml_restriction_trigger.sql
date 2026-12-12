-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System
-- Script: 03_dml_restriction_triggers.sql

-- Purpose: Implements:
--          1) Simple BEFORE STATEMENT triggers on every operational table,
--             enforcing weekday/holiday rules and logging
--             every ALLOWED/DENIED attempt via prc_log_dml_audit.
--          2) One COMPOUND TRIGGER on TRACKING_PASSES coordinating statement-
--             level date validation, row-level batch tracking, and post-
--             statement summary auditing without mutating-table errors.
-- ============================================================================



ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

-- Optional session-level date override package for testing of all days scenarios on a calendar day.
CREATE OR REPLACE PACKAGE pkg_audit_context AS
    g_simulated_date DATE := NULL;
    PROCEDURE prc_set_simulated_date(p_date IN DATE);
    FUNCTION  fn_effective_date RETURN DATE;
END pkg_audit_context;
/

CREATE OR REPLACE PACKAGE BODY pkg_audit_context AS
    PROCEDURE prc_set_simulated_date(p_date IN DATE) IS
    BEGIN
        g_simulated_date := TRUNC(p_date);
    END prc_set_simulated_date;

    FUNCTION fn_effective_date RETURN DATE IS
    BEGIN
        RETURN NVL(g_simulated_date, SYSDATE);
    END fn_effective_date;
END pkg_audit_context;
/


-- SIMPLE TRIGGER A: SATELLITES (Statement-level BEFORE INSERT/UPDATE/DELETE)
CREATE OR REPLACE TRIGGER trg_satellites_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON satellites
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE
                WHEN INSERTING THEN 'INSERT'
                WHEN UPDATING  THEN 'UPDATE'
                WHEN DELETING  THEN 'DELETE'
            END;

    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);

    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('SATELLITES', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20101, v_verdict);
    ELSE
        prc_log_dml_audit('SATELLITES', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_satellites_dml_guard;
/

SHOW ERRORS TRIGGER trg_satellites_dml_guard;



-- SIMPLE TRIGGER B: CONJUNCTION_EVENTS (Statement-level BEFORE DML)
CREATE OR REPLACE TRIGGER trg_conjunction_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON conjunction_events
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE
                WHEN INSERTING THEN 'INSERT'
                WHEN UPDATING  THEN 'UPDATE'
                WHEN DELETING  THEN 'DELETE'
            END;

    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);

    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('CONJUNCTION_EVENTS', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20102, v_verdict);
    ELSE
        prc_log_dml_audit('CONJUNCTION_EVENTS', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_conjunction_dml_guard;
/

SHOW ERRORS TRIGGER trg_conjunction_dml_guard;



-- COMPOUND TRIGGER: TRACKING_PASSES (All 4 timing points)
-- Prevents mutating-table issues during multi-row DML and logs affected row count in a single AFTER STATEMENT audit entry.
CREATE OR REPLACE TRIGGER trg_tracking_passes_compound
FOR INSERT OR UPDATE OR DELETE ON tracking_passes
COMPOUND TRIGGER

    v_op          VARCHAR2(10);
    v_verdict     VARCHAR2(400);
    v_row_counter PLS_INTEGER := 0;

    BEFORE STATEMENT IS
    BEGIN
        v_row_counter := 0;
        v_op := CASE
                    WHEN INSERTING THEN 'INSERT'
                    WHEN UPDATING  THEN 'UPDATE'
                    WHEN DELETING  THEN 'DELETE'
                END;

        v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);

        IF v_verdict LIKE 'DENIED%' THEN
            prc_log_dml_audit('TRACKING_PASSES', v_op, 'DENIED', v_verdict);
            RAISE_APPLICATION_ERROR(-20103, v_verdict);
        END IF;
    END BEFORE STATEMENT;

    BEFORE EACH ROW IS
    BEGIN
        
        -- Validate pass window integrity on INSERT/UPDATE without querying table
        IF INSERTING OR UPDATING THEN
            IF :NEW.pass_end_utc <= :NEW.pass_start_utc THEN
                RAISE_APPLICATION_ERROR(-20104, 'DENIED: pass_end_utc must be after pass_start_utc.');
            END IF;
        END IF;
    END BEFORE EACH ROW;

    AFTER EACH ROW IS
    BEGIN
        v_row_counter := v_row_counter + 1;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
    BEGIN
        prc_log_dml_audit(
            'TRACKING_PASSES',
            v_op,
            'ALLOWED',
            v_verdict || ' | Rows affected: ' || v_row_counter
        );
    END AFTER STATEMENT;

END trg_tracking_passes_compound;
/

SHOW ERRORS TRIGGER trg_tracking_passes_compound;


-- SIMPLE TRIGGER C: OPERATORS
CREATE OR REPLACE TRIGGER trg_operators_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON operators
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);
    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('OPERATORS', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20105, v_verdict);
    ELSE
        prc_log_dml_audit('OPERATORS', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_operators_dml_guard;
/

SHOW ERRORS TRIGGER trg_operators_dml_guard;


-- SIMPLE TRIGGER D: ORBIT_TYPES
CREATE OR REPLACE TRIGGER trg_orbit_types_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON orbit_types
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);
    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('ORBIT_TYPES', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20106, v_verdict);
    ELSE
        prc_log_dml_audit('ORBIT_TYPES', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_orbit_types_dml_guard;
/

SHOW ERRORS TRIGGER trg_orbit_types_dml_guard;


-- SIMPLE TRIGGER E: GROUND_STATIONS
CREATE OR REPLACE TRIGGER trg_ground_stations_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON ground_stations
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);
    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('GROUND_STATIONS', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20107, v_verdict);
    ELSE
        prc_log_dml_audit('GROUND_STATIONS', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_ground_stations_dml_guard;
/

SHOW ERRORS TRIGGER trg_ground_stations_dml_guard;


-- SIMPLE TRIGGER F: CONJUNCTION_ALERTS
CREATE OR REPLACE TRIGGER trg_conjunction_alerts_dml_guard
BEFORE INSERT OR UPDATE OR DELETE ON conjunction_alerts
DECLARE
    v_op      VARCHAR2(10);
    v_verdict VARCHAR2(400);
BEGIN
    v_op := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_verdict := fn_check_dml_restriction(pkg_audit_context.fn_effective_date);
    IF v_verdict LIKE 'DENIED%' THEN
        prc_log_dml_audit('CONJUNCTION_ALERTS', v_op, 'DENIED', v_verdict);
        RAISE_APPLICATION_ERROR(-20108, v_verdict);
    ELSE
        prc_log_dml_audit('CONJUNCTION_ALERTS', v_op, 'ALLOWED', v_verdict);
    END IF;
END trg_conjunction_alerts_dml_guard;
/

SHOW ERRORS TRIGGER trg_conjunction_alerts_dml_guard;