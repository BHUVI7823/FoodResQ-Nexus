from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

_WEAK_SECRET_KEYS = {
    "",
    "change-this-secret-key",
    "change-this-to-a-strong-random-secret-key-at-least-32-chars",
}


class Settings(BaseSettings):
    APP_NAME: str = "ShareBite API"
    APP_ENV: str = "development"
    DEBUG: bool = True

    DATABASE_URL: str | None = None
    DB_HOST: str = "localhost"
    DB_PORT: int = 3306
    DB_USER: str = "root"
    DB_PASSWORD: str = ""
    DB_NAME: str = "foodresq_nexus"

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
        return self

    @property
    def database_url(self) -> str:
        if self.DATABASE_URL and self.DATABASE_URL.strip():
            url = self.DATABASE_URL.strip()
            if url.startswith("mysql://"):
                return "mysql+pymysql://" + url[len("mysql://") :]
            if url.startswith("mysql2://"):
                return "mysql+pymysql://" + url[len("mysql2://") :]
            return url
        return (
            f"mysql+pymysql://{self.DB_USER}:{self.DB_PASSWORD}"
            f"@{self.DB_HOST}:{self.DB_PORT}/{self.DB_NAME}"
        )


settings = Settings()
