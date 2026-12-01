# Phase V: PL/SQL Business Logic & Analytics

**Course:** INSY 8311 - Database Development with PL/SQL  
**Academic Year:** 2026-2027 (Semester I)  
**Student Name:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  
**Group:** Tuesday B  
**Project Title:** Satellite Observation & Orbital Debris Tracking System  
**Target PDB:** `tue_29136_hekima_SatelliteTracking_db`  

---

## 1. Execution Order & Directory Structure

Execute the scripts in the exact numbered order below so dependencies (functions called by procedures, standalone objects, and package definitions) compile cleanly:

1. `plsql/functions/01_fn_calculate_risk_score.sql`
2. `plsql/functions/02_fn_check_station_availability.sql`
3. `plsql/functions/03_fn_validate_satellite_status.sql`
4. `plsql/functions/04_fn_get_event_severity.sql`
5. `plsql/functions/05_fn_get_station_pass_count.sql`
6. `plsql/procedures/01_prc_register_satellite.sql`
7. `plsql/procedures/02_prc_ingest_conjunction_event.sql`
8. `plsql/procedures/03_prc_schedule_telemetry_pass.sql`
9. `plsql/procedures/04_prc_resolve_pass_conflict.sql`
10. `plsql/procedures/05_prc_bulk_reclassify_events.sql`
11. `plsql/packages/01_pkg_conjunction_ops_spec.sql`
12. `plsql/packages/02_pkg_conjunction_ops_body.sql`
13. `plsql/analytics/01_rank_high_risk_conjunctions.sql`
14. `plsql/analytics/02_lag_miss_distance_trend.sql`
15. `plsql/analytics/03_running_total_passes.sql`
16. `plsql/analytics/04_station_pass_turnaround.sql`

---

## 2. Answers to Phase V Design Questions

### Question 1: Which business problem does each of your procedures and functions solve, and why should that logic live in the database rather than in the application?

* **Functions:**
  * `fn_calculate_risk_score`: Computes a standardized collision probability ($P_c$) and severity score from `miss_distance_km` and orbital altitude. Keeping this inside Oracle ensures that every ingestion pipeline, batch re-evaluation, and analytical view applies the exact same mathematical risk formula without drift across external clients.
  * `fn_check_station_availability`: Verifies whether a ground station is `'ONLINE'` and checks `TRACKING_PASSES` for overlapping `[pass_start_utc, pass_end_utc)` windows. Enforcing overlap detection directly in the database eliminates race conditions when multiple analysts schedule passes concurrently.
  * `fn_validate_satellite_status`: Confirms that a tracked object exists in `SATELLITES`, is in an active tracking state (`'OPERATIONAL'` or `'ACTIVE'`), and falls within its `ORBIT_TYPES` altitude envelope (`min_altitude_km` to `max_altitude_km`).
  * `fn_get_event_severity`: Performs a fast, read-only lookup of a conjunction event's `risk_level` for SOC dashboard queries and automated branching.
  * `fn_get_station_pass_count`: Calculates the scheduled pass workload for a ground station over a specified UTC window so operators can compare antenna utilization before routing or overriding passes.
* **Procedures:**
  * `prc_register_satellite`: Validates NORAD catalog uniqueness, orbital altitude bounds, and operator/orbit foreign keys before onboarding a new satellite or debris object into `SATELLITES`.
  * `prc_ingest_conjunction_event`: Records close-approach telemetry into `CONJUNCTION_EVENTS`, computes `collision_probability` and `risk_level` via `fn_calculate_risk_score`, and automatically dispatches `PENDING` operator alerts into `CONJUNCTION_ALERTS` for `HIGH` and `CRITICAL` events within a single atomic unit.
  * `prc_schedule_telemetry_pass`: Validates satellite readiness and antenna availability, inserts a new pass into `TRACKING_PASSES`, and uses a `SAVEPOINT` so any validation or constraint failure leaves existing schedules untouched.
  * `prc_resolve_pass_conflict`: Implements the Ground Station Administrator's conflict-resolution workflow—either cancelling an overlapping lower-elevation/routine pass (`OVERRIDE`) or validating an alternate station (`REROUTE`) and committing the high-priority pass atomically.
  * `prc_bulk_reclassify_events`: Uses an explicit cursor with `BULK COLLECT` and `FORALL` to batch-recalculate risk levels across historical or updated conjunction records without row-by-row context-switching overhead.
* **Package (`pkg_conjunction_ops`):**
  * Consolidates the cohesive orbital conjunction and pass-scheduling subprograms into a single schema interface while encapsulating sensitive internal helpers (risk-tier mapping and internal alert insertion) in the package body so external callers cannot bypass risk rules to insert forged alerts.

---

### Question 2: How will your code keep working if the data type or size of a column changes later?

Every parameter, local variable, and cursor record field in all standalone subprograms and `pkg_conjunction_ops` is anchored directly to the physical database catalog using **`%TYPE`** and **`%ROWTYPE`** (for example, `satellites.norad_cat_id%TYPE`, `conjunction_events.miss_distance_km%TYPE`, `ground_stations.station_status%TYPE`, and `c_events%ROWTYPE`). If `object_name` expands from `VARCHAR2(150)` to `VARCHAR2(300)` or `miss_distance_km` changes precision from `NUMBER(10,4)` to `NUMBER(12,6)`, Oracle automatically invalidates and recompiles dependent PL/SQL units with the updated type definitions—requiring zero manual code edits.

---

### Question 3: Which values in your code might change in the future, and how will you avoid writing them directly into the code?

Operational thresholds and domain constants that evolve over time—such as critical/high/medium miss-distance cutoffs (`0.5000 km`, `2.0000 km`, `10.0000 km`), maximum allowed pass duration (`240 minutes`), default minimum elevation (`5.00 degrees`), and bulk-processing batch limits (`LIMIT 100`)—are defined once as named **`CONSTANT`** declarations in the `pkg_conjunction_ops` package specification (and mirrored as named constants at the top of standalone subprograms) rather than scattered as magic numbers inside SQL expressions. Reference bounds such as orbital regime altitudes (`min_altitude_km`, `max_altitude_km`) are queried dynamically from the `ORBIT_TYPES` lookup table rather than hardcoded.

---

### Question 4: Which Oracle errors can each subprogram raise, and how will you turn them into messages a user can understand?

* **Predefined Oracle Exceptions Handled:**
  * `NO_DATA_FOUND` (ORA-01403): Caught in lookup and validation subprograms when a `satellite_id`, `station_id`, `orbit_code`, or `conjunction_id` does not exist, translating into clear messages such as *"Satellite ID 99999 was not found in the orbital catalog."*
  * `TOO_MANY_ROWS` (ORA-01422): Caught in single-row lookups and reported as a data-integrity anomaly.
  * `DUP_VAL_ON_INDEX` (ORA-00001): Caught during satellite registration (`uq_satellites_norad`) or alert creation (`uq_alerts_conj_op`), returning *"NORAD Catalog ID is already registered in SATELLITES."*
  * `VALUE_ERROR` / `INVALID_NUMBER` (ORA-06502 / ORA-01722): Caught when numeric or date bounds overflow.
* **User-Defined Exceptions (`-20001` through `-20015` via `RAISE_APPLICATION_ERROR`):**
  * `-20001`: Invalid orbital parameters (e.g., negative miss distance or altitude outside `ORBIT_TYPES` bounds).
  * `-20002`: Self-conjunction rejected (`primary_sat_id = secondary_sat_id`).
  * `-20003`: Satellite is not in an active/operational tracking status (`RETIRED` or `DECAYING`).
  * `-20004`: Ground station is offline or under maintenance (`station_status <> 'ONLINE'`).
  * `-20005`: Ground station antenna time-slot conflict detected during requested `[pass_start_utc, pass_end_utc)` window.
  * `-20006`: Invalid pass time window (`pass_end_utc <= pass_start_utc` or elevation outside `0..90` degrees).
  * `-20007`: Invalid conflict-resolution mode (must be `'OVERRIDE'` or `'REROUTE'`).
  * `-20099`: Unexpected system fault wrapper capturing `SQLCODE` and `SQLERRM` safely after rolling back uncommitted changes.

---

### Question 5: Where should each COMMIT happen: inside the procedure or in the program that calls it? Why?

In this architecture, transaction control follows a **caller-managed commit strategy paired with internal `SAVEPOINT` protection**:
* Procedures that perform multi-table writes (`prc_ingest_conjunction_event`, `prc_schedule_telemetry_pass`, `prc_resolve_pass_conflict`) establish an internal `SAVEPOINT` at entry and issue `ROLLBACK TO <savepoint>` in their `EXCEPTION` handlers so partial failures leave the database clean.
* However, `COMMIT` is deliberately placed in the **calling program / orchestration block** (or controlled via an optional `p_auto_commit IN BOOLEAN DEFAULT FALSE` parameter kept `FALSE` by default) rather than forced unconditionally inside every subprogram. This allows a parent workflow (such as ingesting a conjunction event *and* scheduling an emergency pass together) to treat multiple procedure calls as one atomic transaction, and enables deterministic `ROLLBACK` testing in `tests/` without polluting production tables.

---

### Question 6: What does each window-function result tell you about your business, and what decision could someone make from it?

1. **High-Risk Conjunction Ranking (`01_rank_high_risk_conjunctions.sql` — `DENSE_RANK` & `RANK`):** Ranks conjunction events within each orbital regime (`LEO`, `MEO`, `GEO`) by `collision_probability` descending and `miss_distance_km` ascending. *Decision:* Allows SOC analysts to immediately allocate emergency maneuver fuel and priority tracking passes to the top-ranked threats in congested LEO shells.
2. **Miss-Distance & Collision Probability Trend (`02_lag_miss_distance_trend.sql` — `LAG` & `LEAD`):** Compares consecutive conjunction assessments for the same primary satellite over time (`closest_approach_utc`), computing the delta in `miss_distance_km` and `collision_probability` from the prior observation. *Decision:* Helps analysts distinguish converging threats (shrinking miss distance across consecutive radar updates) from diverging ones so false alarms are dismissed early.
3. **Cumulative Ground Station Pass Workload (`03_running_total_passes.sql` — `SUM() OVER`):** Computes a running total of scheduled tracking passes and cumulative tracking minutes per ground station ordered chronologically. *Decision:* Identifies antenna saturation windows where ground station administrators should schedule maintenance or re-route routine passes to underutilized stations (e.g., shifting load from `SVALBARD-02` to `KGL-01`).
4. **Station Pass Ordering & Turnaround Gap (`04_station_pass_turnaround.sql` — `ROW_NUMBER` & `LAG` with `PARTITION BY`):** Numbers daily passes per ground station and calculates the idle gap (in minutes) between one pass's `pass_end_utc` and the next pass's `pass_start_utc`. *Decision:* Flags zero-minute or sub-5-minute antenna slew turnarounds where dish repositioning could fail, prompting schedule adjustments before acquisition of signal (AOS).

---

### Question 7: How will you prove that every object you created compiled without errors?

After running all scripts in `tue_29136_hekima_SatelliteTracking_db`, compilation health is proven by querying Oracle's data dictionary views (`USER_OBJECTS` and `USER_ERRORS`) and capturing screenshot evidence:

```sql
SELECT object_name,
       object_type,
       status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS compiled_at
  FROM user_objects
 WHERE object_type IN ('FUNCTION', 'PROCEDURE', 'PACKAGE', 'PACKAGE BODY')
 ORDER BY object_type, object_name;

SELECT name, type, line, position, text
  FROM user_errors
 ORDER BY name, sequence;
```

Every object in `USER_OBJECTS` must show `STATUS = 'VALID'`, and `USER_ERRORS` must return `0 rows`.

---

### Question 8: What naming convention will you use for procedures, functions, packages, cursors, exceptions, parameters and variables, and why does a convention matter?

| PL/SQL Construct | Prefix / Convention | Example |
| :--- | :--- | :--- |
| **Procedure** | `prc_<verb>_<entity>` | `prc_schedule_telemetry_pass` |
| **Function** | `fn_<verb>_<metric_or_entity>` | `fn_calculate_risk_score` |
| **Package** | `pkg_<domain>_ops` | `pkg_conjunction_ops` |
| **Explicit Cursor** | `c_<dataset_description>` | `c_stale_conjunctions` |
| **Collection / Record Type** | `t_<name>_tab` / `t_<name>_rec` | `t_conjunction_tab` |
| **User-Defined Exception** | `e_<condition_name>` | `e_station_conflict` |
| **Constant** | `c_<UPPER_SNAKE_CASE>` | `c_crit_miss_km` |
| **Parameter (`IN` / `OUT` / `IN OUT`)** | `p_<name>` (or `po_` / `pio_` where clarifying direction) | `p_station_id`, `po_pass_id`, `pio_status` |
| **Local Variable** | `v_<name>` | `v_risk_score`, `v_overlap_cnt` |

**Why it matters:** Strict prefixing prevents variable-column shadowing inside SQL `WHERE` clauses (a common Oracle bug where a local variable named `station_id` matches the column `station_id`, turning a filter into a tautology), makes parameter direction obvious at call sites, and ensures any team member or grader can identify scope and object type immediately.