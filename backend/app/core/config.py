from typing import Any

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import URL

_WEAK_SECRET_KEYS = {
    "",
    "change-this-secret-key",
    "change-this-to-a-strong-random-secret-key-at-least-32-chars",
}


class Settings(BaseSettings):
    APP_NAME: str = "ShareBite API"
    APP_ENV: str = "development"
    DEBUG: bool = True

    # Local / generic MySQL configuration
    DATABASE_URL: str | None = None
    DB_HOST: str = "localhost"
    DB_PORT: int = 3306
    DB_USER: str = "root"
    DB_PASSWORD: str = ""
    DB_NAME: str = "foodresq_nexus"

    # TiDB Cloud Starter (MySQL-compatible) configuration
    TIDB_HOST: str | None = None
    TIDB_PORT: int = 4000
    TIDB_USER: str | None = None
    TIDB_PASSWORD: str | None = None
    TIDB_DATABASE: str | None = None
    DB_SSL_CA: str = "/etc/ssl/certs/ca-certificates.crt"
    DB_SSL_VERIFY_CERT: bool = True
    DB_SSL_VERIFY_IDENTITY: bool = True

    SECRET_KEY: str = "change-this-secret-key"
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7

    CORS_ORIGINS: str = ""
    UPLOAD_DIR: str = "uploads/org_documents"

    OTP_EXPIRE_MINUTES: int = 10
    OTP_MAX_ATTEMPTS: int = 5
    OTP_RESEND_COOLDOWN_SECONDS: int = 60
    MAX_LOGIN_ATTEMPTS: int = 5
    LOGIN_LOCKOUT_MINUTES: int = 15

    # Email Delivery Configuration (smtp | brevo)
    EMAIL_PROVIDER: str = "smtp"
    EMAIL_API_KEY: str = ""
    EMAIL_FROM: str = ""

    # SMTP Email Configuration
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_EMAIL: str = ""
    SMTP_USE_TLS: bool = True

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def is_production(self) -> bool:
        return self.APP_ENV.strip().lower() == "production"

    @property
    def is_tidb_configured(self) -> bool:
        return bool(self.TIDB_HOST and self.TIDB_HOST.strip())

    @property
    def cors_origins_list(self) -> list[str]:
        origins = [o.strip().rstrip("/") for o in self.CORS_ORIGINS.split(",") if o.strip()]
        if origins:
            return origins
        if not self.is_production:
            return [
                "http://localhost:3000",
                "http://localhost:8000",
                "http://127.0.0.1:8000",
                "http://127.0.0.1:8765",
            ]
        return []

    @model_validator(mode="after")
    def validate_production_settings(self) -> "Settings":
        provider = (self.EMAIL_PROVIDER or "smtp").strip().lower()
        if provider not in {"smtp", "brevo"}:
            raise ValueError("EMAIL_PROVIDER must be 'smtp' or 'brevo'")
        self.EMAIL_PROVIDER = provider

        if self.is_tidb_configured:
            if not (self.TIDB_USER and self.TIDB_USER.strip()):
                raise ValueError("TIDB_USER is required when TIDB_HOST is set")
            if not (self.TIDB_PASSWORD and self.TIDB_PASSWORD.strip()):
                raise ValueError("TIDB_PASSWORD is required when TIDB_HOST is set")
            if not (self.TIDB_DATABASE and self.TIDB_DATABASE.strip()):
                raise ValueError("TIDB_DATABASE is required when TIDB_HOST is set")
            if self.TIDB_PORT <= 0 or self.TIDB_PORT > 65535:
                raise ValueError("TIDB_PORT must be a valid TCP port (1-65535)")
            if self.DB_SSL_VERIFY_IDENTITY and not self.DB_SSL_VERIFY_CERT:
                raise ValueError(
                    "DB_SSL_VERIFY_CERT must be True when DB_SSL_VERIFY_IDENTITY is True"
                )

        if self.is_production:
            self.DEBUG = False
            key = (self.SECRET_KEY or "").strip()
            if key in _WEAK_SECRET_KEYS or len(key) < 32:
                raise ValueError(
                    "SECRET_KEY must be a strong random value (>= 32 chars) in production"
                )
            origins = self.cors_origins_list
            if not origins or "*" in origins:
                raise ValueError(
                    "CORS_ORIGINS must list explicit non-wildcard origins in production"
                )
            has_db_url = bool(self.DATABASE_URL and self.DATABASE_URL.strip())
            has_non_default_local = (
                self.DB_HOST.strip() not in ("", "localhost", "127.0.0.1")
                and bool(self.DB_PASSWORD)
            )
            if not (self.is_tidb_configured or has_db_url or has_non_default_local):
                raise ValueError(
                    "Production requires TIDB_HOST/TIDB_* credentials or DATABASE_URL"
                )
        return self

    @property
    def database_url_obj(self) -> URL | str:
        if self.is_tidb_configured:
            return URL.create(
                drivername="mysql+pymysql",
                username=self.TIDB_USER,
                password=self.TIDB_PASSWORD,
                host=self.TIDB_HOST.strip(),
                port=self.TIDB_PORT,
                database=self.TIDB_DATABASE,
            )
        if self.DATABASE_URL and self.DATABASE_URL.strip():
            url = self.DATABASE_URL.strip()
            if url.startswith("mysql://"):
                return "mysql+pymysql://" + url[len("mysql://") :]
            if url.startswith("mysql2://"):
                return "mysql+pymysql://" + url[len("mysql2://") :]
            return url
        return URL.create(
            drivername="mysql+pymysql",
            username=self.DB_USER,
            password=self.DB_PASSWORD,
            host=self.DB_HOST,
            port=self.DB_PORT,
            database=self.DB_NAME,
        )

    @property
    def database_url(self) -> str:
        url_obj = self.database_url_obj
        if isinstance(url_obj, URL):
            return url_obj.render_as_string(hide_password=False)
        return url_obj

    @property
    def database_connect_args(self) -> dict[str, Any]:
        if self.is_tidb_configured:
            return {
                "ssl_ca": self.DB_SSL_CA,
                "ssl_verify_cert": self.DB_SSL_VERIFY_CERT,
                "ssl_verify_identity": self.DB_SSL_VERIFY_IDENTITY,
            }
        return {}


settings = Settings()
