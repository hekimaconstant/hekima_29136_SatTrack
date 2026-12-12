-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL
-- Project: Satellite Observation & Orbital Debris Tracking System

-- Target PDB: tue_29136_hekima_SatelliteTracking_db
-- Script: 02_fn_check_dml_restriction.sql
-- Purpose: Checks whether a date (default SYSDATE) falls on a weekday
--          (Monday-Friday) OR matches a public holiday in the upcoming month
--          (ADD_MONTHS(TRUNC(p_check_date, 'MM'), 1) .. LAST_DAY(...)).
--          Returns 'ALLOWED' or 'DENIED: <clear explanation>'.
-- ============================================================================



ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SHOW CON_NAME;

CREATE OR REPLACE FUNCTION fn_check_dml_restriction (
    p_check_date IN DATE DEFAULT SYSDATE
) RETURN VARCHAR2
IS
    v_eval_date         DATE := TRUNC(NVL(p_check_date, SYSDATE));
    v_day_name          VARCHAR2(15);
    v_upcoming_start    DATE;
    v_upcoming_end      DATE;
    v_holiday_name      holidays.holiday_name%TYPE;
    v_holiday_date      holidays.holiday_date%TYPE;
BEGIN


    -- Administrator exemption
    IF UPPER(SYS_CONTEXT('USERENV', 'SESSION_USER')) = 'HEKIMA_ADMIN' THEN
        RETURN 'ALLOWED: Administrator account.';
    END IF;


    -- Check weekday rule
    v_day_name := TRIM(TO_CHAR(v_eval_date, 'DAY', 'NLS_DATE_LANGUAGE=ENGLISH'));

    IF v_day_name IN ('MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY') THEN
        RETURN 'DENIED: Employee DML is blocked on weekdays (' ||
                INITCAP(v_day_name) || ', ' || TO_CHAR(v_eval_date, 'YYYY-MM-DD') ||
                '). Operations are only permitted on weekends.';
    END IF;


    -- Determine exact calendar boundaries of the UPCOMING month
    -- ADD_MONTHS handles month-end clipping and year rollover cleanly.
    v_upcoming_start := ADD_MONTHS(TRUNC(v_eval_date, 'MM'), 1);
    v_upcoming_end   := LAST_DAY(v_upcoming_start);


    -- Check if date matches a public holiday
    BEGIN
        SELECT holiday_date, holiday_name
            INTO v_holiday_date, v_holiday_name
            FROM holidays
        WHERE TRUNC(holiday_date) = v_eval_date
            AND TRUNC(holiday_date) BETWEEN v_upcoming_start AND v_upcoming_end
            AND ROWNUM = 1;

        RETURN 'DENIED: Employee DML is blocked on public holiday "' ||
            v_holiday_name || '" (' || TO_CHAR(v_holiday_date, 'YYYY-MM-DD') ||
            ') in the upcoming month.';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    RETURN 'ALLOWED: Weekend operational window (' ||
        INITCAP(v_day_name) || ', ' || TO_CHAR(v_eval_date, 'YYYY-MM-DD') || ').';
END fn_check_dml_restriction;
/

SHOW ERRORS FUNCTION fn_check_dml_restriction;