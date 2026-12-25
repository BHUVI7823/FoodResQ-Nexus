import pytest
from pydantic import ValidationError

from app.core.config import Settings


def test_database_url_normalization_and_local_fallback():
    local = Settings(
        _env_file=None,
        DB_USER="u",
        DB_PASSWORD="p",
        DB_HOST="127.0.0.1",
        DB_PORT=3306,
        DB_NAME="foodresq_nexus",
    )
    assert local.database_url == "mysql+pymysql://u:p@127.0.0.1:3306/foodresq_nexus"

    railway = Settings(
        _env_file=None,
        DATABASE_URL="mysql://user:pass@mysql.railway.internal:3306/railway",
    )
    assert (
        railway.database_url
        == "mysql+pymysql://user:pass@mysql.railway.internal:3306/railway"
    )


def test_production_rejects_weak_secret_and_wildcard_cors():
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="change-this-secret-key",
            CORS_ORIGINS="https://sharebite.example.com",
        )

    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="a" * 40,
            CORS_ORIGINS="*",
        )

    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="a" * 40,
            CORS_ORIGINS="",
        )


def test_production_disables_debug_and_parses_origins_and_upload_dir():
    prod = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=True,
        SECRET_KEY="x" * 48,
        CORS_ORIGINS="https://sharebite.app/, https://admin.sharebite.app",
        UPLOAD_DIR="/app/uploads/org_documents",
    )
    assert prod.is_production is True
    assert prod.DEBUG is False
    assert prod.cors_origins_list == [
        "https://sharebite.app",
        "https://admin.sharebite.app",
    ]
    assert prod.UPLOAD_DIR == "/app/uploads/org_documents"
