-- Name: HEKIMA TOGEZE Constant
-- Student ID:29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System


-- EXPLANATION (CDB vs. PDB Scope):
-- Archive logging cannot be enabled for a single PDB because redo logs and archived
-- redo logs are shared physical infrastructure managed at the Container Database (CDB)
-- level. All PDBs inside a CDB write their transaction redo entries to the same shared
-- online redo log stream. Therefore, switching to ARCHIVELOG mode affects the entire
-- CDB instance and requires SYSDBA privileges plus a full CDB mount-state restart.

ALTER SESSION SET CONTAINER = CDB$ROOT;

-- Check current archive log mode
ARCHIVE LOG LIST;
SELECT name, log_mode FROM v$database;

-- Local Installation Steps to Enable ARCHIVELOG Mode (Run in SQL*Plus as SYSDBA):
-- SHUTDOWN IMMEDIATE;
-- STARTUP MOUNT;
-- ALTER DATABASE ARCHIVELOG;
-- ALTER DATABASE OPEN;
-- ARCHIVE LOG LIST;