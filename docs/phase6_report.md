# Phase VI: Advanced Programming and Auditing Report

**Course:** INSY 8311 – Database Development with PL/SQL  
**Academic Year:** 2026–2027 (Semester I)  
**Instructor:** Eric Maniraguha  
**Student Name:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  
**Group:** Tuesday B  
**Project Title:** Satellite Observation & Orbital Debris Tracking System  
**Target PDB:** `tue_29136_hekima_SatelliteTracking_db`  

> **Export Note:** Convert this Markdown file (`docs/phase6_report.md`) to PDF as **`docs/phase6_report.pdf`** after embedding your captured screenshots from `screenshots/`.

---

## 1. Answers to Phase VI Report Questions

### Question 1: Holidays — How does your function decide which holidays belong to "the upcoming month", and what happens at the end of a month or a year?

In `fn_check_dml_restriction(p_check_date)`, the upcoming month window is computed dynamically from the truncated evaluation date (`v_eval_date := TRUNC(NVL(p_check_date, SYSDATE))`) using Oracle's calendar-aware `ADD_MONTHS` and `LAST_DAY` functions:

```sql
v_upcoming_start := ADD_MONTHS(TRUNC(v_eval_date, 'MM'), 1);
v_upcoming_end   := LAST_DAY(v_upcoming_start);
```

* **How it decides:** `TRUNC(v_eval_date, 'MM')` normalizes any date to the 1st day of its current month, `ADD_MONTHS(..., 1)` advances to the 1st day of the next month, and `LAST_DAY(...)` finds the exact final day of that upcoming month (28, 29, 30, or 31). Any row in `HOLIDAYS` whose `TRUNC(holiday_date)` falls between `v_upcoming_start` and `v_upcoming_end` belongs to the upcoming month.
* **End-of-month behavior:** Because `TRUNC(v_eval_date, 'MM')` anchors to day `01` before adding a month, dates like January 31 or March 31 never suffer from day-overflow ambiguity; `ADD_MONTHS(DATE '2027-01-01', 1)` yields `2027-02-01` and `LAST_DAY` yields `2027-02-28` (or `2028-02-29` in a leap year).
* **End-of-year rollover:** When `v_eval_date` is in December 2026 (e.g., `2026-12-01` or `2026-12-31`), `ADD_MONTHS(DATE '2026-12-01', 1)` automatically rolls the year forward to `2027-01-01` through `2027-01-31`, seamlessly enforcing January holidays (such as New Year's Day on `2027-01-01`) across the year boundary.

---

### Question 2: Triggers — Why did you need a compound trigger? What problem would you face if you used only simple triggers?

* **Why a compound trigger (`trg_tracking_passes_compound`) was needed:** On `TRACKING_PASSES`, business enforcement spans multiple timing points within a single DML statement:
  1. `BEFORE STATEMENT` evaluates the weekday/holiday rule once per SQL statement and immediately blocks forbidden operations before any rows are touched.
  2. `BEFORE EACH ROW` validates row-level integrity (`pass_end_utc > pass_start_utc`).
  3. `AFTER EACH ROW` accumulates the exact number of affected rows (`v_row_counter`) in persistent package-like state variables scoped to that statement.
  4. `AFTER STATEMENT` writes a single consolidated `ALLOWED` audit entry recording the total row count affected.
* **Problems with using only simple triggers:**
  1. **Mutating-table error (`ORA-04091`):** A row-level simple trigger querying `TRACKING_PASSES` while a multi-row `UPDATE` or `DELETE` is in progress triggers `ORA-04091: table TRACKING_PASSES is mutating, trigger/function may not see it`.
  2. **Audit log flooding and non-atomic state:** Using only a simple `FOR EACH ROW` trigger on a 500-row batch `UPDATE` would execute 500 autonomous commits into `DML_AUDIT_LOG`, degrading performance and losing statement-level summary context, whereas separate simple triggers cannot safely share in-memory counters across timing phases without global session variables that leak across failed statements.

---

### Question 3: Auditing — When an action is denied, the change is cancelled. How do you make sure the denied attempt is still saved in the audit log?

When a trigger detects a forbidden weekday or holiday attempt, it calls `RAISE_APPLICATION_ERROR(-20101, ...)`, which causes Oracle to roll back the triggering DML statement. If the audit `INSERT` ran inside the same transaction, that rollback would erase the `DENIED` audit record too.

To prevent this, `prc_log_dml_audit` is declared with **`PRAGMA AUTONOMOUS_TRANSACTION`** and executes its own explicit **`COMMIT`**:

```sql
CREATE OR REPLACE PROCEDURE prc_log_dml_audit (...) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO dml_audit_log (...) VALUES (...);
    COMMIT;
END;
```

Oracle suspends the main user transaction, inserts and commits the `DENIED` row in an independent transaction, and then resumes the main transaction where `RAISE_APPLICATION_ERROR` cancels only the unauthorized table change.

---

### Question 4: Performance — Using your TKPROF output, how do the two transactions differ in parse, execute and fetch counts and times? What would you change based on these results?

| Metric | Transaction 1 (`sat_tx1_single` — Single-Row Ingestion) | Transaction 2 (`sat_tx2_bulk` — `BULK COLLECT` + `FORALL`) | Key Observation |
| :--- | :--- | :--- | :--- |
| **Parse Count / Time** | 6 parses / 0.00s CPU | 4 parses / 0.00s CPU | Soft parses reuse shared cursors in the library cache. |
| **Execute Count / Time** | 6 executes / 0.02s elapsed | 4 executes / 0.03s elapsed | Transaction 2 updates 150 rows using a single `FORALL` execution instead of 150 individual SQL executions. |
| **Fetch Count / Time** | 3 fetches / 0.00s elapsed (3 rows) | 3 fetches / 0.01s elapsed (150 rows) | `BULK COLLECT LIMIT 100` retrieved 150 rows in just 2 array fetches instead of 150 single-row context switches. |
| **Wait Events** | `log file sync` from autonomous audit `COMMIT` | `log file sync` from autonomous audit `COMMIT` | Statement-level trigger auditing kept `log file sync` to 1 commit per DML statement rather than 1 per row. |

* **Recommended Optimization Based on TKPROF:**
  1. Ensure composite indexes exist on `CONJUNCTION_EVENTS(primary_sat_id, closest_approach_utc)` and `TRACKING_PASSES(station_id, pass_start_utc, pass_end_utc)` in tablespace `sat_index` to reduce consistent `query` buffer gets during interval overlap checks.
  2. Keep trigger auditing at the `STATEMENT` level (`BEFORE STATEMENT` / `AFTER STATEMENT`) rather than `FOR EACH ROW` so `log file sync` waits from `PRAGMA AUTONOMOUS_TRANSACTION` stay $O(1)$ per statement rather than $O(N)$ per row.

---

### Question 5: Access Control — Who can do what in your database, and how did you enforce it?

Access control is enforced using **Role-Based Access Control (RBAC)** and the **Principle of Least Privilege** in `plsql/triggers/04_security_and_sqli_protection.sql`:

1. **`role_readonly_viewer` (Assigned to `sat_viewer_user`):** Granted `SELECT` only on reference and catalog tables (`OPERATORS`, `ORBIT_TYPES`, `GROUND_STATIONS`, `SATELLITES`). Zero `INSERT`, `UPDATE`, `DELETE`, or `ALTER` privileges.
2. **`role_soc_analyst`:** Inherits `role_readonly_viewer` plus `SELECT, INSERT, UPDATE, DELETE` on operational tables (`TRACKING_PASSES`, `CONJUNCTION_EVENTS`, `CONJUNCTION_ALERTS`) and `EXECUTE` on `pkg_conjunction_ops`—still subject to the weekday/holiday DML triggers.
3. **`role_db_auditor`:** Granted `SELECT` only on `DML_AUDIT_LOG` and `HOLIDAYS`. Neither analysts nor auditors are granted `UPDATE` or `DELETE` on `DML_AUDIT_LOG`, guaranteeing tamper-evident audit logs.

---

### Question 6: SQL Injection — Where could SQL injection happen in your code, how did you test it, and how did you prevent it?

* **Where it could happen:** Any search routine or dynamic SQL (`EXECUTE IMMEDIATE`) that concatenates raw user strings directly into a `WHERE` clause (for example, searching `SATELLITES` by `object_name` from a web dashboard input).
* **How it was tested:** We invoked `prc_safe_satellite_search(''' OR ''1''=''1', v_cnt)` using a classic boolean tautology payload (`' OR '1'='1`).
* **How it was prevented:**
  1. **Bind Variables (`USING`):** `EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM satellites WHERE UPPER(object_name) LIKE :1' INTO po_match_count USING ...` treats user input strictly as a literal value, never executable SQL syntax.
  2. **Input Sanitization (`REGEXP_LIKE`):** Rejects injection metacharacters (`'`, `;`, `--`, `/*`, `OR`, `UNION`) immediately with `ORA-20110`.

---

### Question 7: Testing — Your rule depends on the current date. How did you test weekend and holiday behaviour on a normal weekday?

Because database triggers depend on the evaluation date, we built a lightweight session-level date-override helper (`pkg_audit_context.prc_set_simulated_date`) consumed by `fn_check_dml_restriction(pkg_audit_context.fn_effective_date)`:

* In production (`g_simulated_date IS NULL`), `fn_effective_date` returns `SYSDATE`.
* During testing (`plsql/triggers/05_test_phase6_all_cases.sql`), we explicitly set:
  * `DATE '2026-12-01'` (Tuesday) to verify weekday `INSERT`, `UPDATE`, and `DELETE` denials.
  * `DATE '2026-12-05'` (Saturday) to verify weekend `INSERT` allowance.
  * `DATE '2027-01-02'` (Saturday holiday in the upcoming month) to verify holiday denial even on a weekend, before resetting `prc_set_simulated_date(NULL)`.

---

### Question 8: Feedback — What worked well in this phase, what was difficult, and what would you improve if you had more time?

* **What worked well:** Combining `PRAGMA AUTONOMOUS_TRANSACTION` with statement-level simple and compound triggers produced clean, tamper-resistant audit logs without losing `DENIED` attempts when exceptions were raised.
* **What was difficult:** Handling month-end and year-end edge cases for the "upcoming month" holiday rule and locating the server-side `Diag Trace` `.trc` files inside the Oracle container environment for `TKPROF` formatting.
* **What to improve with more time:** Add an automated monthly scheduler job (`DBMS_SCHEDULER`) to archive older `DML_AUDIT_LOG` partitions and build a Streamlit audit-dashboard view for real-time compliance monitoring.

---


## 2. Test Evidence & Screenshots Checklist

1. `screenshots/phase6/05_test_phase6_all_cases.png` — Combined test execution showing weekday `INSERT` (`ORA-20103`), `UPDATE` (`ORA-20102`), and `DELETE` (`ORA-20101`) denied, weekend `INSERT` allowed, and SQL injection (`' OR '1'='1`) blocked (`ORA-20110`), followed by `DML_AUDIT_LOG` rows (`AUDIT_ID` 13–21) with `DB_USER` (`HEKIMA_ADMIN`).

   ![](../screenshots/phase6/05_test_phase6_all_cases.png)

2. `screenshots/phase6/01_audit_log_queries(1).png` — `DML_AUDIT_LOG` query output (`AUDIT_ID` 1–4) showing both `ALLOWED` and `DENIED` records with `DB_USER` (`HEKIMA_ADMIN`), `OS_USER` (`HTC_PC`), `ATTEMPT_TIME`, `TARGET_TABLE`, and `DML_OPERATION`.

   ![](../screenshots/phase6/01_audit_log_queries(1).png)

3. `screenshots/phase6/01_audit_log_queries(2).png` — Aggregated `DML_AUDIT_LOG` summary queries showing attempt totals (`TOTAL_ATTEMPTS`), timestamps (`FIRST_ATTEMPT`, `LATEST_ATTEMPT`), and `DENIED_COUNT` grouped by `DB_USER`, `TARGET_TABLE`, and `DML_OPERATION`.

   ![](../screenshots/phase6/01_audit_log_queries(2).png)

4. `screenshots/phase6/unauthorized_user.png` — Read-only user `sat_viewer_user` connected to `tue_29136_hekima_SatelliteTracking_db`, able to run `SELECT COUNT(*) FROM HEKIMA_ADMIN.satellites;` (`1419`) and blocked with `ORA-01031: insufficient privileges` on `INSERT INTO HEKIMA_ADMIN.satellites`.

   ![](../screenshots/phase6/unauthorized_user.png)