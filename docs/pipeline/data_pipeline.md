# SatTrack Data Pipeline

1. **Data source:** Raw satellite and ground-station CSV files in `data/raw/`, plus controlled synthetic demonstration records.
2. **Quality and design:** Dataset card, UNF-to-3NF normalization, logical ERD and physical data dictionary.
3. **Database:** Oracle PDB `tue_29136_hekima_SatelliteTracking_db`, administrator account and SAT_DATA/SAT_INDEX/SAT_TEMP tablespaces.
4. **Cleaning and loading:** All-text staging tables, trimming/type validation/spelling cleanup/deduplication, then parent-to-child loading.
5. **Business logic:** Procedures, functions, package code, explicit cursor/Bulk Collect and window-function analyses.
6. **Rules and auditing:** Weekday/holiday triggers, least-privilege roles, autonomous audit log and SQL-injection protection.
7. **Innovation:** Streamlit reads Oracle views/tables and calls PL/SQL procedures for operational writes.
8. **Final results:** KPIs, reports, charts, pass scheduling, conjunction alerts, audit history and database health.

Future expansion: real-time video feeds from space, exact live object distances and real-time telemetry, shown on a realistic 3D Earth representation with public map views and automated collision forecasts.
