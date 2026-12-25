import hashlib
import hmac
import secrets
from datetime import datetime, timedelta, timezone
from typing import Any

from jose import JWTError, jwt
from passlib.context import CryptContext

from app.core.config import settings

pwd_context = CryptContext(schemes=["argon2"], deprecated="auto")


def hash_password(password: str) -> str:
    """Hash a plain-text password using Argon2."""
    return pwd_context.hash(password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plain-text password against an Argon2 hash."""
    return pwd_context.verify(plain_password, hashed_password)


def generate_otp(length: int = 6) -> str:
    """Generate a cryptographically secure numeric OTP."""
    return "".join(secrets.choice("0123456789") for _ in range(length))


def hash_otp(otp: str) -> str:
    """Hash an OTP using HMAC-SHA256 keyed with SECRET_KEY."""
    return hmac.new(
        settings.SECRET_KEY.encode("utf-8"),
        otp.encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def verify_otp(plain_otp: str, otp_hash: str) -> bool:
    """Constant-time verification of an OTP against its HMAC-SHA256 hash."""
    expected = hash_otp(plain_otp)
    return hmac.compare_digest(expected, otp_hash)


def generate_secure_token(nbytes: int = 32) -> str:
    """Generate a cryptographically secure URL-safe random token."""
    return secrets.token_urlsafe(nbytes)


def hash_token(token: str) -> str:
    """Hash a refresh/opaque token using SHA-256 for safe database storage."""
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def create_access_token(
    subject: str | int,
    role: str,
    expires_delta: timedelta | None = None,
    roles: list[str] | None = None,
) -> str:
    """Create a signed JWT access token with active role and authorized roles."""
    expire = datetime.now(timezone.utc) + (
        expires_delta or timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    authorized_roles = sorted(set(roles)) if roles else [role]
    payload: dict[str, Any] = {
        "sub": str(subject),
        "role": role,
        "roles": authorized_roles,
        "type": "access",
        "exp": expire,
    }
    return jwt.encode(payload, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def create_refresh_token(
    subject: str | int,
    role: str,
    expires_delta: timedelta | None = None,
    roles: list[str] | None = None,
) -> str:
    """Create a signed JWT refresh token with active role and authorized roles."""
    expire = datetime.now(timezone.utc) + (
        expires_delta or timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
    )
    authorized_roles = sorted(set(roles)) if roles else [role]
    payload: dict[str, Any] = {
        "sub": str(subject),
        "role": role,
        "roles": authorized_roles,
        "type": "refresh",
        "jti": secrets.token_hex(16),
        "exp": expire,
    }
    return jwt.encode(payload, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def decode_token(token: str) -> dict[str, Any]:
    """Decode and validate a JWT token. Raises JWTError on failure."""
    return jwt.decode(token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM])
