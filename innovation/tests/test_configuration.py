from database import DatabaseConfigError, read_oracle_config
from repository import build_queries


def test_reads_oracle_config_from_mapping():
    config = read_oracle_config(
        {
            "oracle": {
                "user": "APP_USER",
                "password": "test-password",
                "dsn": "localhost:1521/examplepdb",
                "schema": "APP_USER",
            }
        }
    )
    assert config.user == "APP_USER"
    assert config.dsn == "localhost:1521/examplepdb"
    assert config.schema == "APP_USER"


def test_rejects_invalid_schema_identifier():
    try:
        read_oracle_config(
            {
                "oracle": {
                    "user": "APP_USER",
                    "password": "test-password",
                    "dsn": "localhost:1521/examplepdb",
                    "schema": "APP_USER; DROP TABLE SATELLITES",
                }
            }
        )
    except DatabaseConfigError:
        pass
    else:
        raise AssertionError("An invalid schema identifier should be rejected")


def test_queries_are_schema_qualified_and_templates_expanded():
    queries = build_queries("HEKIMA_ADMIN")
    assert "HEKIMA_ADMIN.SATELLITES" in queries["SATELLITES"]
    assert "HEKIMA_ADMIN.CONJUNCTION_EVENTS" in queries["CONJUNCTIONS"]
    assert "{schema}" not in queries["DASHBOARD_COUNTS"]
    assert "ORDER BY 1" in queries["ETL_COUNTS"]
    assert "ORDER BY STAGE_NAME" not in queries["ETL_COUNTS"]
    assert set(queries["ANALYTICS"]) == {
        "risk_ranking", "miss_trend", "running_total", "turnaround"
    }
    for sql in queries.values():
        if isinstance(sql, str):
            assert "{schema}" not in sql
        elif isinstance(sql, dict):
            for _, _, statement in sql.values():
                assert "{schema}" not in statement
