from __future__ import annotations

from queries import analytics, operational


def bind_schema(sql_template: str, schema: str) -> str:
    """Apply the already-validated schema name to a SQL template."""
    return sql_template.format(schema=schema)


def build_queries(schema: str) -> dict:
    """Return the app's complete SQL mapping with the selected schema applied."""
    template_names = [
        "DASHBOARD_COUNTS", "SATELLITES", "SAFE_SATELLITE_SEARCH_RESULTS", "SATELLITE_OPTIONS",
        "OPERATOR_OPTIONS", "ORBIT_OPTIONS", "STATION_OPTIONS",
        "CONJUNCTIONS", "RECENT_CONJUNCTIONS", "ORBIT_DISTRIBUTION",
        "TRACKING_PASSES", "GROUND_STATIONS", "ALERTS",
        "PENDING_CRITICAL", "AUDIT_LOG", "AUDIT_SUMMARY", "HOLIDAYS",
        "DML_RULE", "SESSION_INFO", "OBJECT_STATUS", "OBJECT_ERRORS",
        "ETL_COUNTS", "ETL_CLEANING_LOG",
    ]
    templates = {name: getattr(operational, name + "_SQL" if name == "DASHBOARD_COUNTS" else name + "_SQL_TEMPLATE")
                 for name in template_names}
    expanded = {name: bind_schema(template, schema) for name, template in templates.items()}
    expanded["ANALYTICS"] = {
        key: (title, description, bind_schema(query, schema))
        for key, (title, description, query) in analytics.ANALYTICS_QUERIES.items()
    }
    return expanded
