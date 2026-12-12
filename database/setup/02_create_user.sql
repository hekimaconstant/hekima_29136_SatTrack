-- Name: HEKIMA TOGEZE Constant
-- Student ID: 29136
-- Group: Tuesday B
-- Project: Satellite Observation & Orbital Debris Tracking System

ALTER SESSION SET CONTAINER = tue_29136_hekima_SatelliteTracking_db;

CREATE USER hekima_admin IDENTIFIED BY "<replace-with-local-password>";

GRANT DBA TO hekima_admin;
GRANT CREATE SESSION TO hekima_admin;