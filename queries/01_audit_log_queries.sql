-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Course: INSY 8311 - Database Development with PL/SQL

-- Project: Satellite Observation & Orbital Debris Tracking System
-- Target PDB: tue_29136_hekima_SatelliteTracking_db
-- Script: 01_audit_log_queries.sql
-- Purpose: Operational audit log queries inspecting ALLOWED vs. DENIED DML
--          attempts, user activity summaries, and holiday/weekday blocks.
-- ============================================================================

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;
SET LINESIZE 180;
SET PAGESIZE 100;
SHOW CON_NAME;


-- Full chronological audit trail, most recent first
COLUMN db_user        FORMAT A20;
COLUMN os_user        FORMAT A18;
COLUMN attempt_time   FORMAT A22;
COLUMN target_table   FORMAT A20;
COLUMN dml_operation  FORMAT A10;
COLUMN action_result  FORMAT A10;
COLUMN reason_message FORMAT A65;

SELECT audit_id,
      db_user,
      os_user,
      TO_CHAR(attempt_ts, 'YYYY-MM-DD HH24:MI:SS.FF3') AS attempt_time,
      target_table,
      dml_operation,
      action_result,
      reason_message
  FROM dml_audit_log
  ORDER BY audit_id DESC;


-- Summary breakdown by Table, Operation, and Result (ALLOWED vs DENIED)
SELECT target_table,
      dml_operation,
      action_result,
      COUNT(*) AS total_attempts,
      MIN(TO_CHAR(attempt_ts, 'YYYY-MM-DD HH24:MI:SS')) AS first_attempt,
      MAX(TO_CHAR(attempt_ts, 'YYYY-MM-DD HH24:MI:SS')) AS latest_attempt
  FROM dml_audit_log
  GROUP BY target_table, dml_operation, action_result
  ORDER BY target_table, dml_operation, action_result;


-- Security alert query: All DENIED attempts grouped by user
SELECT db_user,
      target_table,
      dml_operation,
      COUNT(*) AS denied_count,
      MAX(reason_message) AS sample_denial_reason
  FROM dml_audit_log
  WHERE action_result = 'DENIED'
  GROUP BY db_user, target_table, dml_operation
  ORDER BY denied_count DESC;