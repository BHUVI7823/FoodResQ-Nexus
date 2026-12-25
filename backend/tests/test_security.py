from datetime import timedelta
from types import SimpleNamespace
from unittest.mock import MagicMock

import pytest
from fastapi import HTTPException
from jose import JWTError

from app.core.dependencies import get_current_user, require_role
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    generate_otp,
    generate_secure_token,
    hash_otp,
    hash_password,
    verify_otp,
    verify_password,
)


def test_password_hashing_and_verification():
    plain = "SecurePass123!"
    hashed = hash_password(plain)
    assert hashed != plain
    assert verify_password(plain, hashed) is True
    assert verify_password("WrongPass", hashed) is False


def test_otp_hashing_and_verification():
    otp = generate_otp()
    assert len(otp) == 6
    assert otp.isdigit()
    otp_hash = hash_otp(otp)
    assert otp_hash != otp
    assert verify_otp(otp, otp_hash) is True
    assert verify_otp("000000", otp_hash) is False


def test_secure_token_generation():
    t1 = generate_secure_token()
    t2 = generate_secure_token()
    assert len(t1) >= 32
    assert t1 != t2


def test_jwt_access_and_refresh_tokens():
    access = create_access_token(subject=42, role="donor")
    refresh = create_refresh_token(subject=42, role="donor")

    access_payload = decode_token(access)
    assert access_payload["sub"] == "42"
    assert access_payload["role"] == "donor"
    assert access_payload["type"] == "access"

    refresh_payload = decode_token(refresh)
    assert refresh_payload["sub"] == "42"
    assert refresh_payload["type"] == "refresh"
    assert "jti" in refresh_payload


def test_invalid_and_expired_tokens():
    with pytest.raises(JWTError):
        decode_token("not.a.valid.jwt")

    expired = create_access_token(
        subject=1, role="donor", expires_delta=timedelta(seconds=-5)
    )
    with pytest.raises(JWTError):
        decode_token(expired)


def _mock_db_with_user(user):
    db = MagicMock()
    db.query.return_value.filter.return_value.first.return_value = user
    return db


def test_get_current_user_rejects_refresh_token():
    refresh = create_refresh_token(subject=1, role="donor")
    db = _mock_db_with_user(None)
    with pytest.raises(HTTPException) as exc:
        get_current_user(token=refresh, db=db)
    assert exc.value.status_code == 401


def test_get_current_user_rejects_inactive_user():
    token = create_access_token(subject=1, role="donor")
    inactive_user = SimpleNamespace(
        id=1, role="donor", is_active=False, is_verified=True
    )
    db = _mock_db_with_user(inactive_user)
    with pytest.raises(HTTPException) as exc:
        get_current_user(token=token, db=db)
    assert exc.value.status_code == 403


def test_get_current_user_rejects_unverified_user():
    token = create_access_token(subject=1, role="donor")
    unverified_user = SimpleNamespace(
        id=1, role="donor", is_active=True, is_verified=False
    )
    db = _mock_db_with_user(unverified_user)
    with pytest.raises(HTTPException) as exc:
        get_current_user(token=token, db=db)
    assert exc.value.status_code == 403


def test_require_role_authorization():
    donor = SimpleNamespace(id=1, role="donor", is_active=True, is_verified=True)
    admin = SimpleNamespace(id=2, role="admin", is_active=True, is_verified=True)

    admin_only = require_role("admin")
    assert admin_only(current_user=admin) == admin

    with pytest.raises(HTTPException) as exc:
        admin_only(current_user=donor)
    assert exc.value.status_code == 403

    donor_or_recipient = require_role("donor", "recipient")
    assert donor_or_recipient(current_user=donor) == donor
