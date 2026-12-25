import pyotp
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.limiter import limiter
from app.core.security import hash_password
from app.db.base import Base
from app.db.database import get_db
from app.main import app
from app.models.user import User

SQLALCHEMY_TEST_URL = "sqlite:///:memory:"
test_engine = create_engine(
    SQLALCHEMY_TEST_URL,
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=test_engine)


def override_get_db():
    db = TestingSessionLocal()
    try:
        yield db
    finally:
        db.close()


@pytest.fixture(autouse=True)
def setup_test_db():
    Base.metadata.create_all(bind=test_engine)
    app.dependency_overrides[get_db] = override_get_db
    limiter.enabled = False
    yield
    limiter.enabled = True
    app.dependency_overrides.clear()
    Base.metadata.drop_all(bind=test_engine)


client = TestClient(app)


def test_register_blocks_admin_role():
    res = client.post(
        "/auth/register",
        json={
            "full_name": "Bad Admin",
            "email": "badadmin@example.com",
            "phone": "1234567890",
            "password": "Password123!",
            "role": "admin",
        },
    )
    assert res.status_code == 422


def test_register_verify_login_refresh_logout_flow(monkeypatch):
    captured_otp = {}

    def fake_send_otp(to_email: str, otp: str):
        captured_otp["email"] = to_email
        captured_otp["otp"] = otp

    monkeypatch.setattr("app.routers.auth.send_otp_email", fake_send_otp)

    # 1. Register donor
    res = client.post(
        "/auth/register",
        json={
            "full_name": "FreshMart",
            "email": "donor@example.com",
            "phone": "9876543210",
            "password": "StrongPassword1!",
            "role": "donor",
        },
    )
    assert res.status_code == 201
    assert captured_otp["email"] == "donor@example.com"

    # 2. Login before verification -> 403
    res = client.post(
        "/auth/login",
        json={"email": "donor@example.com", "password": "StrongPassword1!"},
    )
    assert res.status_code == 403

    # 3. Verify OTP
    res = client.post(
        "/auth/verify-otp",
        json={"email": "donor@example.com", "otp": captured_otp["otp"]},
    )
    assert res.status_code == 200

    # 4. Login after verification -> 200 + tokens
    res = client.post(
        "/auth/login",
        json={"email": "donor@example.com", "password": "StrongPassword1!"},
    )
    assert res.status_code == 200
    tokens = res.json()
    assert "access_token" in tokens
    assert "refresh_token" in tokens
    assert tokens["role"] == "donor"

    # 5. Access /auth/me
    me = client.get(
        "/auth/me",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
    )
    assert me.status_code == 200
    assert me.json()["email"] == "donor@example.com"

    # 6. Refresh token rotation
    ref = client.post(
        "/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert ref.status_code == 200
    new_tokens = ref.json()
    assert new_tokens["refresh_token"] != tokens["refresh_token"]

    # 7. Logout revokes new refresh token
    out = client.post(
        "/auth/logout", json={"refresh_token": new_tokens["refresh_token"]}
    )
    assert out.status_code == 200

    ref_after = client.post(
        "/auth/refresh", json={"refresh_token": new_tokens["refresh_token"]}
    )
    assert ref_after.status_code == 401


def test_login_lockout_after_failed_attempts(monkeypatch):
    monkeypatch.setattr("app.routers.auth.send_otp_email", lambda *_: None)
    client.post(
        "/auth/register",
        json={
            "full_name": "Volunteer",
            "email": "vol@example.com",
            "phone": "5551234567",
            "password": "ValidPassword1!",
            "role": "volunteer",
        },
    )
    for _ in range(5):
        r = client.post(
            "/auth/login",
            json={"email": "vol@example.com", "password": "WrongPassword!"},
        )
        assert r.status_code == 401

    locked = client.post(
        "/auth/login",
        json={"email": "vol@example.com", "password": "ValidPassword1!"},
    )
    assert locked.status_code == 423


def test_admin_totp_2fa_required():
    secret = pyotp.random_base32()
    db = TestingSessionLocal()
    admin = User(
        full_name="Super Admin",
        email="admin@foodresq.org",
        phone="1112223333",
        password_hash=hash_password("AdminPass123!"),
        role="admin",
        is_verified=True,
        is_active=True,
        totp_secret=secret,
        is_totp_enabled=True,
    )
    db.add(admin)
    db.commit()
    db.close()

    # Without TOTP -> 401
    res = client.post(
        "/auth/login",
        json={"email": "admin@foodresq.org", "password": "AdminPass123!"},
    )
    assert res.status_code == 401

    # With valid TOTP -> 200
    code = pyotp.TOTP(secret).now()
    res = client.post(
        "/auth/login",
        json={
            "email": "admin@foodresq.org",
            "password": "AdminPass123!",
            "totp_code": code,
        },
    )
    assert res.status_code == 200
    assert res.json()["role"] == "admin"


def test_smtp_email_delivery_success_and_failure(monkeypatch):
    import smtplib
    from unittest.mock import MagicMock
    from app.core.config import settings
    from app.services.email_service import EmailDeliveryError, send_otp_email

    monkeypatch.setattr(settings, "SMTP_USERNAME", "sender@gmail.com")
    monkeypatch.setattr(settings, "SMTP_PASSWORD", "app-password-1234")
    monkeypatch.setattr(settings, "SMTP_FROM_EMAIL", "sender@gmail.com")

    mock_server = MagicMock()
    mock_smtp_cls = MagicMock()
    mock_smtp_cls.return_value.__enter__.return_value = mock_server
    monkeypatch.setattr(smtplib, "SMTP", mock_smtp_cls)

    send_otp_email("user@example.com", "654321")
    mock_server.starttls.assert_called_once()
    mock_server.login.assert_called_once_with("sender@gmail.com", "app-password-1234")
    mock_server.send_message.assert_called_once()

    # Simulate SMTP failure -> 503 on /auth/register
    mock_server.send_message.side_effect = smtplib.SMTPException("SMTP down")
    res = client.post(
        "/auth/register",
        json={
            "full_name": "Fail User",
            "email": "fail@example.com",
            "phone": "9998887776",
            "password": "Password123!",
            "role": "donor",
        },
    )
    assert res.status_code == 503


def test_invalid_expired_otp_and_resend_cooldown(monkeypatch):
    from datetime import datetime, timedelta, timezone
    from app.models.user import OTPCode

    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    res = client.post(
        "/auth/register",
        json={
            "full_name": "OTP User",
            "email": "otp@example.com",
            "phone": "8887776665",
            "password": "Password123!",
            "role": "recipient",
        },
    )
    assert res.status_code == 201

    # Resend immediately -> 429 cooldown
    resend_res = client.post("/auth/resend-otp", json={"email": "otp@example.com"})
    assert resend_res.status_code == 429

    # Invalid OTP -> 400
    bad_res = client.post(
        "/auth/verify-otp", json={"email": "otp@example.com", "otp": "000000"}
    )
    assert bad_res.status_code == 400

    # Expire OTP in DB -> 400
    db = TestingSessionLocal()
    otp_row = db.query(OTPCode).order_by(OTPCode.id.desc()).first()
    otp_row.expires_at = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(minutes=1)
    db.commit()
    db.close()

    exp_res = client.post(
        "/auth/verify-otp",
        json={"email": "otp@example.com", "otp": captured["otp"]},
    )
    assert exp_res.status_code == 400


def test_forgot_reset_password_and_logout_all(monkeypatch):
    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    client.post(
        "/auth/register",
        json={
            "full_name": "Reset User",
            "email": "reset@example.com",
            "phone": "7776665554",
            "password": "OldPassword123!",
            "role": "donor",
        },
    )
    client.post(
        "/auth/verify-otp",
        json={"email": "reset@example.com", "otp": captured["otp"]},
    )
    login_res = client.post(
        "/auth/login",
        json={"email": "reset@example.com", "password": "OldPassword123!"},
    )
    tokens = login_res.json()

    # Forgot password -> sends new OTP
    fp = client.post("/auth/forgot-password", json={"email": "reset@example.com"})
    assert fp.status_code == 200

    # Reset password -> revokes old refresh token
    rp = client.post(
        "/auth/reset-password",
        json={
            "email": "reset@example.com",
            "otp": captured["otp"],
            "new_password": "NewStrongPassword123!",
        },
    )
    assert rp.status_code == 200

    # Old refresh token is revoked
    assert (
        client.post(
            "/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
        ).status_code
        == 401
    )

    # Login with new password & test logout-all
    new_login = client.post(
        "/auth/login",
        json={"email": "reset@example.com", "password": "NewStrongPassword123!"},
    )
    assert new_login.status_code == 200
    new_tokens = new_login.json()

    out_all = client.post(
        "/auth/logout-all",
        headers={"Authorization": f"Bearer {new_tokens['access_token']}"},
    )
    assert out_all.status_code == 200
    assert (
        client.post(
            "/auth/refresh", json={"refresh_token": new_tokens["refresh_token"]}
        ).status_code
        == 401
    )


def test_existing_unverified_email_can_recover_otp(monkeypatch):
    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    payload = {
        "full_name": "Pending User",
        "email": "pending@example.com",
        "phone": "6665554443",
        "password": "Password123!",
        "role": "volunteer",
    }
    r1 = client.post("/auth/register", json=payload)
    assert r1.status_code == 201
    first_otp = captured["otp"]

    # Immediately re-registering hits cooldown (429), not 409
    r2 = client.post("/auth/register", json=payload)
    assert r2.status_code == 429

    # Verify with first_otp -> succeeds, and subsequent re-register -> 409
    v = client.post(
        "/auth/verify-otp",
        json={"email": "pending@example.com", "otp": first_otp},
    )
    assert v.status_code == 200
    r3 = client.post("/auth/register", json=payload)
    assert r3.status_code == 409


def test_otp_five_attempts_and_old_otp_invalidation(monkeypatch):
    from datetime import datetime, timedelta, timezone
    from app.models.user import OTPCode

    sent_otps = []
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: sent_otps.append(otp),
    )

    payload = {
        "full_name": "Limit User",
        "email": "limit@example.com",
        "phone": "5554443332",
        "password": "Password123!",
        "role": "donor",
    }
    assert client.post("/auth/register", json=payload).status_code == 201
    first_otp = sent_otps[-1]

    # 5 wrong attempts -> 400 each, 6th attempt -> 429 max attempts exceeded
    for _ in range(5):
        r = client.post(
            "/auth/verify-otp", json={"email": "limit@example.com", "otp": "000000"}
        )
        assert r.status_code == 400

    locked = client.post(
        "/auth/verify-otp", json={"email": "limit@example.com", "otp": first_otp}
    )
    assert locked.status_code == 429

    # Simulate cooldown elapsed -> resend-otp issues a new OTP and invalidates old ones
    db = TestingSessionLocal()
    otp_row = db.query(OTPCode).order_by(OTPCode.id.desc()).first()
    otp_row.last_sent_at = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(seconds=61)
    db.commit()
    db.close()

    res_resend = client.post("/auth/resend-otp", json={"email": "limit@example.com"})
    assert res_resend.status_code == 200
    second_otp = sent_otps[-1]
    assert second_otp != first_otp

    # Old OTP is rejected
    old_try = client.post(
        "/auth/verify-otp", json={"email": "limit@example.com", "otp": first_otp}
    )
    assert old_try.status_code == 400

    # New OTP succeeds, then login -> logout -> login again
    ok = client.post(
        "/auth/verify-otp", json={"email": "limit@example.com", "otp": second_otp}
    )
    assert ok.status_code == 200

    # Verified account cannot reuse OTP
    reuse = client.post(
        "/auth/verify-otp", json={"email": "limit@example.com", "otp": second_otp}
    )
    assert reuse.status_code == 200
    assert "already verified" in reuse.json()["message"].lower()

    login1 = client.post(
        "/auth/login", json={"email": "limit@example.com", "password": "Password123!"}
    )
    assert login1.status_code == 200
    assert (
        client.post(
            "/auth/logout", json={"refresh_token": login1.json()["refresh_token"]}
        ).status_code
        == 200
    )
    login2 = client.post(
        "/auth/login", json={"email": "limit@example.com", "password": "Password123!"}
    )
    assert login2.status_code == 200


def test_smtp_auth_login_fallback_and_register_rollback(monkeypatch):
    import smtplib
    from unittest.mock import MagicMock
    from app.core.config import settings
    from app.services.email_service import send_otp_email

    monkeypatch.setattr(settings, "SMTP_USERNAME", "sender@example.com")
    monkeypatch.setattr(settings, "SMTP_PASSWORD", "16charapppass123")
    monkeypatch.setattr(settings, "SMTP_FROM_EMAIL", "sender@example.com")

    first_server = MagicMock()
    first_server.login.side_effect = smtplib.SMTPServerDisconnected("disconnected")
    second_server = MagicMock()

    mock_smtp_cls = MagicMock()
    mock_smtp_cls.return_value.__enter__.side_effect = [first_server, second_server]
    monkeypatch.setattr(smtplib, "SMTP", mock_smtp_cls)

    send_otp_email("user@example.com", "123456")
    second_server.auth.assert_called_once()
    second_server.send_message.assert_called_once()

    # Rollback on email delivery failure: failed registration does not leave user in DB
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda *_: (_ for _ in ()).throw(
            __import__("app.services.email_service", fromlist=["EmailDeliveryError"]).EmailDeliveryError("SMTP failed")
        ),
    )
    fail_res = client.post(
        "/auth/register",
        json={
            "full_name": "Rollback User",
            "email": "rollback@example.com",
            "phone": "4443332221",
            "password": "Password123!",
            "role": "donor",
        },
    )
    assert fail_res.status_code == 503
    db = TestingSessionLocal()
    assert db.query(User).filter(User.email == "rollback@example.com").first() is None
    db.close()


def test_swagger_oauth2_token_endpoint_and_auth_me(monkeypatch):
    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    client.post(
        "/auth/register",
        json={
            "full_name": "Swagger User",
            "email": "swagger@example.com",
            "phone": "3332221110",
            "password": "SwaggerPass123!",
            "role": "recipient",
        },
    )
    client.post(
        "/auth/verify-otp",
        json={"email": "swagger@example.com", "otp": captured["otp"]},
    )

    # OpenAPI schema points OAuth2PasswordBearer to /auth/token
    schema = client.get("/openapi.json").json()
    oauth2_flow = schema["components"]["securitySchemes"]["OAuth2PasswordBearer"]["flows"]["password"]
    assert oauth2_flow["tokenUrl"] == "/auth/token"

    # Swagger Authorize sends application/x-www-form-urlencoded (username + password)
    token_res = client.post(
        "/auth/token",
        data={"username": "swagger@example.com", "password": "SwaggerPass123!"},
    )
    assert token_res.status_code == 200
    tokens = token_res.json()
    assert tokens["token_type"] == "bearer"
    assert "access_token" in tokens
    assert "refresh_token" in tokens

    # GET /auth/me succeeds with the obtained Bearer token
    me_res = client.get(
        "/auth/me",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
    )
    assert me_res.status_code == 200
    assert me_res.json()["email"] == "swagger@example.com"
    assert me_res.json()["role"] == "recipient"

    # Invalid password via /auth/token -> 401
    bad_res = client.post(
        "/auth/token",
        data={"username": "swagger@example.com", "password": "WrongPassword!"},
    )
    assert bad_res.status_code == 401


def test_multi_role_registration_add_role_switch_and_rbac(monkeypatch):
    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    # 1. Multi-role registration (Donor + Volunteer)
    reg = client.post(
        "/auth/register",
        json={
            "full_name": "Multi Role User",
            "email": "multi@example.com",
            "phone": "2223334445",
            "password": "MultiPass123!",
            "roles": ["donor", "volunteer"],
        },
    )
    assert reg.status_code == 201
    assert reg.json()["role"] == "donor"
    assert reg.json()["roles"] == ["donor", "volunteer"]

    # Duplicate phone with different email is still blocked -> 409
    dup_phone = client.post(
        "/auth/register",
        json={
            "full_name": "Other User",
            "email": "other@example.com",
            "phone": "2223334445",
            "password": "MultiPass123!",
            "role": "recipient",
        },
    )
    assert dup_phone.status_code == 409

    # Verify OTP and login
    assert (
        client.post(
            "/auth/verify-otp",
            json={"email": "multi@example.com", "otp": captured["otp"]},
        ).status_code
        == 200
    )
    login_res = client.post(
        "/auth/login",
        json={"email": "multi@example.com", "password": "MultiPass123!"},
    )
    assert login_res.status_code == 200
    tokens = login_res.json()
    assert tokens["role"] == "donor"
    assert tokens["roles"] == ["donor", "volunteer"]

    donor_headers = {"Authorization": f"Bearer {tokens['access_token']}"}
    me = client.get("/auth/me", headers=donor_headers)
    assert me.status_code == 200
    assert me.json()["role"] == "donor"
    assert me.json()["roles"] == ["donor", "volunteer"]

    # Active role is donor: donor endpoint allowed, volunteer endpoint forbidden
    assert client.get("/donations/me", headers=donor_headers).status_code == 200
    assert client.get("/deliveries/me", headers=donor_headers).status_code == 403

    # Unauthorized role switch & admin self-assignment blocked
    assert (
        client.post(
            "/auth/switch-role",
            json={"role": "recipient"},
            headers=donor_headers,
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/auth/switch-role",
            json={"role": "admin"},
            headers=donor_headers,
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/auth/roles",
            json={"role": "admin"},
            headers=donor_headers,
        ).status_code
        == 422
    )

    # Device B logs in separately as donor
    device_b_login = client.post(
        "/auth/login",
        json={"email": "multi@example.com", "password": "MultiPass123!"},
    ).json()
    device_b_headers = {"Authorization": f"Bearer {device_b_login['access_token']}"}

    # Device A switches active role to volunteer (passing its own refresh_token) -> rotates Device A's refresh token
    sw = client.post(
        "/auth/switch-role",
        json={"role": "volunteer", "refresh_token": tokens["refresh_token"]},
        headers=donor_headers,
    )
    assert sw.status_code == 200
    vol_tokens = sw.json()
    assert vol_tokens["role"] == "volunteer"
    assert vol_tokens["roles"] == ["donor", "volunteer"]

    # Device A's old refresh token was revoked on role switch
    assert (
        client.post(
            "/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
        ).status_code
        == 401
    )
    # Device B's donor session & refresh token remain unaffected!
    assert client.get("/donations/me", headers=device_b_headers).status_code == 200
    device_b_ref = client.post(
        "/auth/refresh", json={"refresh_token": device_b_login["refresh_token"]}
    )
    assert device_b_ref.status_code == 200
    assert device_b_ref.json()["role"] == "donor"

    vol_headers = {"Authorization": f"Bearer {vol_tokens['access_token']}"}
    assert client.get("/deliveries/me", headers=vol_headers).status_code == 200
    assert client.get("/donations/me", headers=vol_headers).status_code == 403

    # Organization verification is still required before creating donations
    from datetime import datetime, timedelta, timezone
    now = datetime.now(timezone.utc)
    unapproved_don = client.post(
        "/donations",
        json={
            "food_name": "Bread",
            "category": "bakery",
            "quantity_kg": 5.0,
            "prepared_at": (now - timedelta(hours=1)).isoformat(),
            "expires_at": (now + timedelta(hours=6)).isoformat(),
            "storage_conditions": "cool",
            "safety_checklist_passed": True,
        },
        headers=device_b_headers,
    )
    assert unapproved_don.status_code == 403

    # Add recipient role to existing verified account
    add_res = client.post(
        "/auth/roles",
        json={"role": "recipient"},
        headers=vol_headers,
    )
    assert add_res.status_code == 200
    updated_tokens = add_res.json()
    assert updated_tokens["roles"] == ["donor", "recipient", "volunteer"]

    # Stale access token with outdated roles list is rejected against DB
    assert client.get("/auth/me", headers=vol_headers).status_code == 401

    # Fresh token works
    fresh_headers = {"Authorization": f"Bearer {updated_tokens['access_token']}"}
    assert client.get("/auth/me", headers=fresh_headers).json()["roles"] == [
        "donor",
        "recipient",
        "volunteer",
    ]

    # Revoking a role in DB immediately invalidates previously issued access & refresh tokens
    from app.models.user import UserRole
    db = TestingSessionLocal()
    user_row = db.query(User).filter(User.email == "multi@example.com").first()
    db.query(UserRole).filter(
        UserRole.user_id == user_row.id, UserRole.role == "recipient"
    ).delete()
    db.commit()
    db.close()

    assert client.get("/auth/me", headers=fresh_headers).status_code == 401
    assert (
        client.post(
            "/auth/refresh", json={"refresh_token": updated_tokens["refresh_token"]}
        ).status_code
        == 401
    )


def test_existing_volunteer_adds_donor_and_recipient_persists_across_login(monkeypatch):
    from app.models.user import UserRole

    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    # 1. Existing verified Volunteer account
    assert (
        client.post(
            "/auth/register",
            json={
                "full_name": "Volunteer User",
                "email": "volonly@example.com",
                "phone": "9001122334",
                "password": "VolPassword123!",
                "role": "volunteer",
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/auth/verify-otp",
            json={"email": "volonly@example.com", "otp": captured["otp"]},
        ).status_code
        == 200
    )

    login1 = client.post(
        "/auth/login",
        json={"email": "volonly@example.com", "password": "VolPassword123!"},
    ).json()
    headers = {"Authorization": f"Bearer {login1['access_token']}"}
    me1 = client.get("/auth/me", headers=headers).json()
    original_id = me1["id"]

    # 2. Add Donor, then Recipient via POST /auth/roles
    add_donor = client.post("/auth/roles", json={"role": "donor"}, headers=headers)
    assert add_donor.status_code == 200
    assert add_donor.json()["roles"] == ["donor", "volunteer"]

    headers = {"Authorization": f"Bearer {add_donor.json()['access_token']}"}
    add_recip = client.post("/auth/roles", json={"role": "recipient"}, headers=headers)
    assert add_recip.status_code == 200
    assert add_recip.json()["roles"] == ["donor", "recipient", "volunteer"]

    headers = {"Authorization": f"Bearer {add_recip.json()['access_token']}"}

    # 3. Duplicate role addition is safely rejected (409) without creating duplicates
    dup = client.post("/auth/roles", json={"role": "donor"}, headers=headers)
    assert dup.status_code == 409

    # 4. DB contains exactly 1 User record and 3 UserRole records
    db = TestingSessionLocal()
    users = db.query(User).filter(User.phone == "9001122334").all()
    assert len(users) == 1
    assert users[0].id == original_id
    roles_in_db = sorted(
        r.role for r in db.query(UserRole).filter(UserRole.user_id == original_id).all()
    )
    assert roles_in_db == ["donor", "recipient", "volunteer"]
    db.close()

    # 5. All 3 roles can be switched successfully
    for target in ("donor", "recipient", "volunteer"):
        sw = client.post(
            "/auth/switch-role", json={"role": target}, headers=headers
        )
        assert sw.status_code == 200
        assert sw.json()["role"] == target
        headers = {"Authorization": f"Bearer {sw.json()['access_token']}"}

    # 6. Logout and login again -> all 3 roles remain available
    assert (
        client.post(
            "/auth/logout", json={"refresh_token": login1["refresh_token"]}
        ).status_code
        == 200
    )
    login2 = client.post(
        "/auth/login",
        json={"email": "volonly@example.com", "password": "VolPassword123!"},
    )
    assert login2.status_code == 200
    assert login2.json()["roles"] == ["donor", "recipient", "volunteer"]
    me2 = client.get(
        "/auth/me",
        headers={"Authorization": f"Bearer {login2.json()['access_token']}"},
    ).json()
    assert me2["id"] == original_id
    assert me2["roles"] == ["donor", "recipient", "volunteer"]


def test_admin_provisioning_script_and_mandatory_totp_mfa(tmp_path, monkeypatch):
    from app.models.system import AuditLog
    from app.models.user import RefreshToken, UserRole
    from scripts.provision_admin import run_provisioning

    captured = {}
    monkeypatch.setattr(
        "app.routers.auth.send_otp_email",
        lambda email, otp: captured.update({"email": email, "otp": otp}),
    )

    # Create verified Volunteer+Donor+Recipient user
    assert (
        client.post(
            "/auth/register",
            json={
                "full_name": "Project Owner",
                "email": "owner@example.com",
                "phone": "9112233445",
                "password": "OwnerPassword123!",
                "roles": ["volunteer", "donor", "recipient"],
            },
        ).status_code
        == 201
    )
    assert (
        client.post(
            "/auth/verify-otp",
            json={"email": "owner@example.com", "otp": captured["otp"]},
        ).status_code
        == 200
    )
    pre_login = client.post(
        "/auth/login",
        json={"email": "owner@example.com", "password": "OwnerPassword123!"},
    ).json()
    pre_refresh = pre_login["refresh_token"]

    db = TestingSessionLocal()
    owner = db.query(User).filter(User.email == "owner@example.com").first()
    original_id = owner.id
    original_hash = owner.password_hash

    printed_lines = []
    enrolled_secret = {}

    def fake_print(*args, **kwargs):
        text_line = " ".join(str(a) for a in args)
        printed_lines.append(text_line)
        if "Manual setup key:" in text_line:
            enrolled_secret["key"] = text_line.split("Manual setup key:")[-1].strip()

    responses = iter(["owner@example.com", "yes"])

    def fake_input(prompt: str) -> str:
        if "6-digit authenticator code" in prompt:
            return pyotp.TOTP(enrolled_secret["key"]).now()
        return next(responses)

    ok = run_provisioning(
        db=db,
        backup_dir=tmp_path,
        db_engine=test_engine,
        input_fn=fake_input,
        print_fn=fake_print,
    )
    assert ok is True

    # Verify backup created, user preserved, 4 roles in user_roles, AuditLog written, old session revoked
    assert len(list(tmp_path.glob("foodresq_backup_*.json"))) == 1
    assert db.query(User).filter(User.email == "owner@example.com").count() == 1
    db.refresh(owner)
    assert owner.id == original_id
    assert owner.password_hash == original_hash
    assert owner.role == "volunteer"
    assert owner.is_totp_enabled is True
    assert sorted(r.role for r in db.query(UserRole).filter(UserRole.user_id == owner.id).all()) == [
        "admin",
        "donor",
        "recipient",
        "volunteer",
    ]
    assert db.query(AuditLog).filter(AuditLog.action == "grant_admin_role", AuditLog.target_id == owner.id).count() == 1
    db.close()

    # Old refresh token revoked
    assert client.post("/auth/refresh", json={"refresh_token": pre_refresh}).status_code == 401

    # Login without TOTP -> 401; Login with valid TOTP -> 200
    no_totp = client.post(
        "/auth/login",
        json={"email": "owner@example.com", "password": "OwnerPassword123!"},
    )
    assert no_totp.status_code == 401

    code = pyotp.TOTP(enrolled_secret["key"]).now()
    with_totp = client.post(
        "/auth/login",
        json={
            "email": "owner@example.com",
            "password": "OwnerPassword123!",
            "totp_code": code,
        },
    )
    assert with_totp.status_code == 200
    assert with_totp.json()["roles"] == ["admin", "donor", "recipient", "volunteer"]

    vol_headers = {"Authorization": f"Bearer {with_totp.json()['access_token']}"}
    # Switching to admin without TOTP -> 401; with TOTP -> 200 and /admin/dashboard accessible
    assert (
        client.post("/auth/switch-role", json={"role": "admin"}, headers=vol_headers).status_code
        == 401
    )
    sw_admin = client.post(
        "/auth/switch-role",
        json={"role": "admin", "totp_code": pyotp.TOTP(enrolled_secret["key"]).now()},
        headers=vol_headers,
    )
    assert sw_admin.status_code == 200
    admin_headers = {"Authorization": f"Bearer {sw_admin.json()['access_token']}"}
    assert client.get("/admin/dashboard", headers=admin_headers).status_code == 200
    # Volunteer token cannot access /admin/dashboard
    assert client.get("/admin/dashboard", headers=vol_headers).status_code == 403
