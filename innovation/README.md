# SatTrack — Streamlit interface

A local Streamlit interface for the **Satellite Observation & Orbital Debris Tracking System**. It connects to the Oracle PDB and uses the submitted PL/SQL procedures and functions for operational actions. It does not use a mock database. Each application screen is stored in its own module under `screens/`; the existing interface design and page behaviour are retained.

## Public problem statement

Citizens should have access to understandable information about what surrounds Earth. Satellites and debris share orbital space, and a collision can create additional debris that threatens satellites, communications, navigation and eventually people and infrastructure on the ground. SatTrack provides a live view of tracked objects, ground stations, passes and close approaches so risk information can be monitored and explained.

## Included screens

- Operations overview: catalogue totals, conjunction counts, high/critical events, pending alerts, online stations and pass counts.
- ETL & data quality: staging/final-table row counts and cleaning-step audit history.
- Satellite catalog: filtered search, the `PRC_SAFE_SATELLITE_SEARCH` routine and registration through `PRC_REGISTER_SATELLITE`.
- Conjunction events: event history and event ingestion through `PRC_INGEST_CONJUNCTION_EVENT`.
- Pass scheduling: pass history, `FN_CHECK_STATION_AVAILABILITY`, `FN_GET_STATION_PASS_COUNT`, `PRC_SCHEDULE_TELEMETRY_PASS` and `PRC_RESOLVE_PASS_CONFLICT`.
- Ground stations: station status and workload.
- Alerts: pending critical alerts and alert history.
- Analytics: the four submitted window-function reports and `PRC_BULK_RECLASSIFY_EVENTS`.
- Audit & security: DML rule status, `DML_AUDIT_LOG`, `HOLIDAYS` and safe search.
- Database health: Oracle PDB identity, object status and compilation errors.

All user-entered values are bound as SQL parameters. The only database writes exposed by the UI are calls to the existing PL/SQL procedures. The app commits a successful procedure call and rolls back when it raises an exception. Oracle triggers continue to enforce the submitted restrictions.

## Requirements

- Python 3.10 or newer
- Oracle Database 21c (or compatible) with the project PDB running
- Network access from the computer running Streamlit to the Oracle listener
- A database account with the privileges described below

`python-oracledb` uses Thin mode by default, so Oracle Instant Client is not required for a normal TCP connection to Oracle Database 21c.

## Install on Windows

Open PowerShell in this folder. Since Python is already installed on your PC, you do **not** need to create a `.venv` to run this application. Install the required packages into the Python installation you normally use:

```powershell
python -m pip install -r requirements.txt
Copy-Item .streamlit\secrets.toml.example .streamlit\secrets.toml
notepad .streamlit\secrets.toml
```

Set the actual Oracle username and password in `.streamlit/secrets.toml`. The DSN should point to your PDB service. The submitted screenshots show this service name:

```toml
dsn = "localhost:1521/tue_29136_hekima_SatelliteTracking_db"
```

Start the application with the same Python interpreter:

```powershell
python -m streamlit run app.py
```

A `.venv` is optional. It creates an isolated Python environment so this project's package versions do not affect other Python projects. Use one only when you need that separation:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```


Optional source checks (install `pytest` first):

```powershell
python -m pip install pytest
python -m pytest -q
```

Streamlit will print a local address, normally `http://localhost:8501`.

## Alternative: environment variables

Instead of Streamlit secrets, set:

```powershell
$env:ORACLE_USER = "HEKIMA_ADMIN"
$env:ORACLE_PASSWORD = "YOUR_ORACLE_PASSWORD"
$env:ORACLE_DSN = "localhost:1521/tue_29136_hekima_SatelliteTracking_db"
$env:ORACLE_SCHEMA = "HEKIMA_ADMIN"
python -m streamlit run app.py
```

## Database privileges

The connected account needs:

- `SELECT` on `OPERATORS`, `ORBIT_TYPES`, `GROUND_STATIONS`, `SATELLITES`, `TRACKING_PASSES`, `CONJUNCTION_EVENTS`, `CONJUNCTION_ALERTS`, `HOLIDAYS`, `DML_AUDIT_LOG`, `STG_SATELLITES_RAW`, `STG_PASSES_CONJUNCTIONS_RAW`, `ETL_CLEANING_LOG` and the three reporting views.
- `EXECUTE` on `PRC_REGISTER_SATELLITE`, `PRC_INGEST_CONJUNCTION_EVENT`, `PRC_SCHEDULE_TELEMETRY_PASS`, `PRC_RESOLVE_PASS_CONFLICT`, `PRC_BULK_RECLASSIFY_EVENTS`, `PRC_SAFE_SATELLITE_SEARCH`, `FN_CALCULATE_RISK_SCORE`, `FN_CHECK_STATION_AVAILABILITY`, `FN_VALIDATE_SATELLITE_STATUS`, `FN_GET_EVENT_SEVERITY`, `FN_GET_STATION_PASS_COUNT` and `FN_CHECK_DML_RESTRICTION`.

The optional `sql/streamlit_app_grants.sql` file shows the grants to apply to the existing `ROLE_SOC_ANALYST`. Run it as the object owner or a DBA after reviewing the grants. Do not connect the app as `SYS`. The sample read-only account in the project cannot perform the write operations in this app.

## Important project-specific notes

1. The interface uses the standalone PL/SQL procedures. It does not call `PKG_CONJUNCTION_OPS`, because the supplied archive contains a file named `01_pkg_conjunction_ops_spec.sql` that actually creates a package body, while the package specification file is missing. The submitted Phase V screenshot also shows the package body as `INVALID`.
2. The satellite registration form offers only `PAYLOAD` and `DEBRIS`, and statuses that satisfy both the registration procedure and the table constraint. The project currently has inconsistent accepted values for `ROCKET_BODY`, `UNKNOWN`, `ACTIVE` and `DEORBITED`; correct the underlying SQL before exposing those options.
3. The current DML policy is read from `FN_CHECK_DML_RESTRICTION`. The app does not simulate dates or bypass triggers. The submitted function has a holiday comparison defect described in the review notes supplied with the project feedback.
4. The app displays UTC labels for the project columns ending in `_UTC`. It does not convert local times to UTC automatically.
5. Alert acknowledgement is read-only because the submitted project does not include a dedicated PL/SQL acknowledgement procedure. The UI deliberately avoids direct `UPDATE` statements that could bypass the project's business logic.

## Run notes

- Start the Oracle listener and open the PDB before starting Streamlit.
- Confirm the PDB service name and schema owner in the connection file.
- If a page reports `ORA-00942`, the connected user is missing a table or view grant, or the schema name is incorrect.
- If a page reports `PLS-00201` or `ORA-06550`, check that the relevant procedure/function compiled and the user has `EXECUTE` privileges.
- A successful database connection does not prove that all PL/SQL objects are valid. Use **Database health** to inspect object status and compilation errors.

## File structure

```text
SatTrack_Streamlit_App/
├── app.py                    # App startup and page routing
├── screens/                  # One file for each screen
│   ├── overview.py
│   ├── etl.py
│   ├── satellites.py
│   ├── conjunctions.py
│   ├── passes.py
│   ├── stations.py
│   ├── alerts.py
│   ├── analytics.py
│   ├── audit.py
│   └── database_health.py
├── styles.py                 # Existing interface styling
├── ui_helpers.py             # Shared widgets and helper functions
├── database.py               # Stable imports for database functions
├── database_config.py        # Oracle connection configuration
├── oracle_store.py           # Oracle queries and PL/SQL calls
├── repository.py             # Builds the SQL mapping
├── queries/                  # SQL templates grouped by purpose
│   ├── operational.py
│   └── analytics.py
├── requirements.txt
├── README.md
├── .gitignore
├── .streamlit/
│   ├── config.toml
│   └── secrets.toml.example
├── sql/
│   └── streamlit_app_grants.sql
└── tests/
    └── test_configuration.py
```

Each screen receives the SQL mapping from `app.py`. Shared interface helpers live in `ui_helpers.py`, and the screen files do not depend on one another. The folder is named `screens/` so Streamlit does not treat these modules as its automatic multipage navigation. This keeps the existing custom sidebar unchanged.

## Future improvements

The next version will add real-time video feeds from space, exact live distances and real-time orbital data for every tracked object on a realistic 3D Earth representation. It will also support public map views, automated conjunction forecasts, richer collision-risk alerts and direct streaming ingestion rather than only demonstration staging data.
