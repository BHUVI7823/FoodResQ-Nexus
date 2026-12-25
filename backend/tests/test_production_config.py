import pytest
from pydantic import ValidationError
from sqlalchemy.engine import URL

from app.core.config import Settings
from app.db.database import engine


def test_database_url_normalization_and_local_fallback():
    local = Settings(
        _env_file=None,
        DB_USER="u",
        DB_PASSWORD="p",
        DB_HOST="127.0.0.1",
        DB_PORT=3306,
        DB_NAME="foodresq_nexus",
    )
    assert isinstance(local.database_url_obj, URL)
    assert local.database_url == "mysql+pymysql://u:p@127.0.0.1:3306/foodresq_nexus"
    assert local.database_connect_args == {}

    railway = Settings(
        _env_file=None,
        DATABASE_URL="mysql://user:pass@mysql.railway.internal:3306/railway",
    )
    assert (
        railway.database_url
        == "mysql+pymysql://user:pass@mysql.railway.internal:3306/railway"
    )
    assert railway.database_connect_args == {}


def test_tidb_connection_url_and_tls_verification_settings():
    tidb = Settings(
        _env_file=None,
        APP_ENV="production",
        SECRET_KEY="x" * 48,
        CORS_ORIGINS="https://sharebite.app",
        TIDB_HOST="gateway01.ap-southeast-1.prod.aws.tidbcloud.com",
        TIDB_PORT=4000,
        TIDB_USER="2abc.root",
        TIDB_PASSWORD="p@ss:word/123",
        TIDB_DATABASE="sharebite",
        DB_SSL_VERIFY_CERT=True,
        DB_SSL_VERIFY_IDENTITY=True,
    )
    url_obj = tidb.database_url_obj
    assert isinstance(url_obj, URL)
    assert url_obj.drivername == "mysql+pymysql"
    assert url_obj.host == "gateway01.ap-southeast-1.prod.aws.tidbcloud.com"
    assert url_obj.port == 4000
    assert url_obj.username == "2abc.root"
    assert url_obj.password == "p@ss:word/123"
    assert url_obj.database == "sharebite"

    assert tidb.database_connect_args == {
        "ssl_ca": "/etc/ssl/certs/ca-certificates.crt",
        "ssl_verify_cert": True,
        "ssl_verify_identity": True,
    }
    assert engine.pool._pre_ping is True
    assert engine.pool._recycle == 300


def test_missing_or_invalid_tidb_and_production_configuration():
    # Missing TIDB_USER when TIDB_HOST is set
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            TIDB_HOST="gateway01.tidbcloud.com",
            TIDB_PASSWORD="secret",
            TIDB_DATABASE="sharebite",
        )

    # Missing TIDB_PASSWORD when TIDB_HOST is set
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            TIDB_HOST="gateway01.tidbcloud.com",
            TIDB_USER="2abc.root",
            TIDB_DATABASE="sharebite",
        )

    # Missing TIDB_DATABASE when TIDB_HOST is set
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            TIDB_HOST="gateway01.tidbcloud.com",
            TIDB_USER="2abc.root",
            TIDB_PASSWORD="secret",
        )

    # Invalid TIDB_PORT
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            TIDB_HOST="gateway01.tidbcloud.com",
            TIDB_PORT=0,
            TIDB_USER="2abc.root",
            TIDB_PASSWORD="secret",
            TIDB_DATABASE="sharebite",
        )

    # Identity verification enabled without cert verification
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            TIDB_HOST="gateway01.tidbcloud.com",
            TIDB_USER="2abc.root",
            TIDB_PASSWORD="secret",
            TIDB_DATABASE="sharebite",
            DB_SSL_VERIFY_CERT=False,
            DB_SSL_VERIFY_IDENTITY=True,
        )

    # Production without TiDB or DATABASE_URL
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="a" * 40,
            CORS_ORIGINS="https://sharebite.app",
        )

    # Weak SECRET_KEY in production
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="change-this-secret-key",
            CORS_ORIGINS="https://sharebite.example.com",
            DATABASE_URL="mysql://u:p@db.internal:3306/sharebite",
        )

    # Wildcard or empty CORS_ORIGINS in production
    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="a" * 40,
            CORS_ORIGINS="*",
            DATABASE_URL="mysql://u:p@db.internal:3306/sharebite",
        )

    with pytest.raises(ValidationError):
        Settings(
            _env_file=None,
            APP_ENV="production",
            SECRET_KEY="a" * 40,
            CORS_ORIGINS="",
            DATABASE_URL="mysql://u:p@db.internal:3306/sharebite",
        )


def test_production_disables_debug_and_parses_origins_and_upload_dir():
    prod = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=True,
        SECRET_KEY="x" * 48,
        CORS_ORIGINS="https://sharebite.app/, https://admin.sharebite.app",
        UPLOAD_DIR="/app/uploads/org_documents",
        DATABASE_URL="mysql://u:p@db.internal:3306/sharebite",
    )
    assert prod.is_production is True
    assert prod.DEBUG is False
    assert prod.cors_origins_list == [
        "https://sharebite.app",
        "https://admin.sharebite.app",
    ]
    assert prod.UPLOAD_DIR == "/app/uploads/org_documents"
