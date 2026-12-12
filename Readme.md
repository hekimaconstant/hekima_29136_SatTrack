# SatTrack - Satellite Observation and Orbital Debris Tracking

**Student:** HEKIMA TOGEZE Constant  
**Student ID:** 29136  
**Group:** Tuesday B  
**PDB:** `tue_29136_hekima_SatelliteTracking_db`

## Problem and objectives

Citizens do not need to remain unaware of the objects and activities surrounding Earth. Orbital congestion and close approaches can affect satellites, infrastructure and, when collision debris is created, people on Earth. SatTrack is an Oracle-based public-awareness and monitoring system for satellites, ground stations, tracking passes and conjunction events. It makes orbital activity understandable through a live interactive dashboard.

Main objective:

- Monitor tracked space objects and conjunction events so that citizens and operators can understand how close-orbit collisions may create risks for people and infrastructure.

Specific objectives:

- Store satellite and ground-network data in a normalized Oracle database.
- Clean, validate and load operational and staging data.
- Detect and classify close-approach events and generate risk alerts.
- Enforce orbital, scheduling and DML business rules with PL/SQL.
- Audit allowed and denied employee actions.
- Provide a live Streamlit interface for operational use and public understanding.

## Repository layout

- `data/` - raw files, dataset card and demonstration staging data.
- `docs/` - research, proposal, business-process models, design, pipeline and phase report.
- `database/` - PDB setup, tablespaces, DDL, DML and database tests.
- `plsql/` - procedures, functions, package, analytics and triggers.
- `queries/` - reporting queries.
- `tests/` - PL/SQL test scripts.
- `trace/` - SQL Trace and TKPROF evidence.
- `screenshots/` - phase and live demonstration evidence.
- `innovation/` - Streamlit application.

## Data source

- Raw files: [data/raw](./data/raw)
- Dataset card: [data/dataset_card.md](./data/dataset_card.md)

The repository contains two raw CSV files and synthetic staging records for a controlled in-class ETL demonstration.

## Database design

- Normalization and field mapping: [docs/design/normalization_field_mapping.md](./docs/design/normalization_field_mapping.md)
- ERD source: [docs/design/erd.drawio](./docs/design/erd.drawio)
- ERD image: [docs/design/erd.png](./docs/design/erd.png)
- Data dictionary: [docs/design/data_dictionary.md](./docs/design/data_dictionary.md)

## Run order

Run PDB/container setup scripts with a DBA account; run project scripts through `HEKIMA_ADMIN`.

1. `database/setup/01_create_pdb.sql`
2. `database/setup/02_create_user.sql`
3. `database/setup/03_tablespaces.sql`
4. `database/setup/04_archive_log.sql`
5. `database/setup/05_verify.sql`
6. `database/ddl/01_create_tables.sql`
7. `database/ddl/02_constraints.sql`
8. `database/ddl/03_indexes.sql`
9. `database/ddl/04_views.sql`
10. `database/dml/05_staging_load.sql`
11. `database/dml/06_clean.sql`
12. `database/dml/07_load_tables.sql`
13. `database/dml/10_validation.sql`
14. Run the Phase V procedure, function, package, analytics and trigger scripts in numeric order.
15. Run `tests/test_1_compilation_object_verification.sql` and the remaining test scripts.
16. Run `plsql/triggers/05_test_phase6_all_cases.sql` for Phase VI tests.

## PL/SQL and security

The project includes five standalone procedures, five standalone functions, package code, an explicit cursor/Bulk Collect procedure, four window-function analyses, simple and compound triggers, autonomous audit logging, named constraints, SQL-injection protection and least-privilege roles.

The mandatory employee DML rule is demonstrated with a non-administrator database user. `HEKIMA_ADMIN` is exempt as the demonstration administrator.

## Innovation

The Streamlit interface reads the connected PDB and calls the submitted PL/SQL procedures for writes.

```powershell
cd innovation
python -m pip install -r requirements.txt
Copy-Item .streamlit\secrets.toml.example .streamlit\secrets.toml
python -m streamlit run app.py
```

The application does not need an additional `.env` file; Streamlit secrets are the recommended local configuration.

## Data pipeline

Raw CSV/supplementary data -> normalization and ERD -> PDB and tablespaces -> staging tables -> cleaning and audit log -> parent-to-child loading -> constraints, procedures and triggers -> Streamlit results.

The pipeline diagram is stored in [docs/pipeline](./docs/pipeline).

## Challenges and future work

Main challenges included Oracle object reruns, SQL substitution characters, PDB/schema qualification and keeping the interface aligned with constraints.

Future improvements will add real-time video feeds from space, exact live distances and real-time orbital data for every tracked object on a realistic 3D Earth representation. The system will also expand real CSV and external-data ingestion, replace synthetic demonstration staging data, add public map and alert views, improve collision forecasts and automate end-to-end tests.