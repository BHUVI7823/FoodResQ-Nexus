import pyotp
import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.limiter import limiter
from app.core.security import create_access_token, hash_password
from app.db.base import Base
from app.db.database import get_db
from app.main import app
from app.models.donation import FoodDonation
from app.models.system import AuditLog
from app.models.user import User, UserRole
from datetime import datetime, timedelta, timezone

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


def _seed_user(email: str, role: str, totp_secret: str | None = None, phone: str = "9876543210"):
    db = TestingSessionLocal()
    u = User(
        full_name=f"User {role}",
        email=email,
        phone=phone,
        password_hash=hash_password("StrongPass123!"),
        role=role,
        is_verified=True,
        is_active=True,
        account_status="active",
        totp_secret=totp_secret,
        is_totp_enabled=totp_secret is not None,
    )
    db.add(u)
    db.flush()
    db.add(UserRole(user_id=u.id, role=role))
    db.commit()
    db.refresh(u)
    uid = u.id
    db.close()
    tok = create_access_token(subject=uid, role=role, roles=[role])
    return uid, tok


def test_admin_user_management_lifecycle_and_security():
    secret = pyotp.random_base32()
    admin_id, admin_tok = _seed_user("admin@nexus.org", "admin", totp_secret=secret, phone="9000000001")
    donor_id, donor_tok = _seed_user("donor@nexus.org", "donor", phone="9000000002")
    admin_h = {"Authorization": f"Bearer {admin_tok}"}
    donor_h = {"Authorization": f"Bearer {donor_tok}"}

    # Seed a historical donation to ensure deletion preserves transaction records
    db = TestingSessionLocal()
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    db.add(
        FoodDonation(
            donor_id=donor_id,
            food_name="Rice Bags",
            category="packaged",
            quantity_kg=25.0,
            remaining_quantity_kg=25.0,
            prepared_at=now - timedelta(hours=1),
            expires_at=now + timedelta(hours=24),
            storage_conditions="dry",
            safety_checklist_passed=True,
            is_safe_verified=True,
            status="available",
        )
    )
    db.commit()
    db.close()

    # Non-admin denied on all user-management endpoints
    assert client.get("/admin/users/summary", headers=donor_h).status_code == 403
    assert client.get(f"/admin/users/{donor_id}", headers=donor_h).status_code == 403
    assert client.post(f"/admin/users/{donor_id}/flag", json={"reason": "Suspicious"}, headers=donor_h).status_code == 403
    assert client.post(f"/admin/users/{donor_id}/suspend", json={"reason": "Fraud check"}, headers=donor_h).status_code == 403

    # Summary & search/filter
    summary = client.get("/admin/users/summary", headers=admin_h)
    assert summary.status_code == 200
    assert summary.json()["total_users"] == 2
    assert summary.json()["active_users"] == 2

    filtered = client.get("/admin/users?search=donor&role=donor", headers=admin_h)
    assert filtered.status_code == 200
    assert len(filtered.json()) == 1
    assert filtered.json()[0]["phone"].endswith("0002")
    assert "*" in filtered.json()[0]["phone"]

    # Detail view
    detail = client.get(f"/admin/users/{donor_id}", headers=admin_h)
    assert detail.status_code == 200
    assert detail.json()["activity_counts"]["donations"] == 1

    # Flag does NOT suspend
    flag_res = client.post(
        f"/admin/users/{donor_id}/flag",
        json={"reason": "Repeated unusual activity"},
        headers=admin_h,
    )
    assert flag_res.status_code == 200
    assert flag_res.json()["is_flagged"] is True
    assert client.get("/auth/me", headers=donor_h).status_code == 200

    # Last active admin protection (cannot self-suspend or self-delete)
    assert (
        client.post(f"/admin/users/{admin_id}/suspend", json={"reason": "Self suspend"}, headers=admin_h).status_code
        == 400
    )
    assert (
        client.post(
            f"/admin/users/{admin_id}/delete",
            json={"reason": "Self delete", "totp_code": pyotp.TOTP(secret).now(), "confirm": True},
            headers=admin_h,
        ).status_code
        == 400
    )

    # Login donor to get refresh token before suspension
    donor_login = client.post(
        "/auth/login", json={"email": "donor@nexus.org", "password": "StrongPass123!"}
    ).json()

    # Suspend immediately blocks existing access token, refresh token, and login
    susp = client.post(
        f"/auth/me",
        headers=donor_h,
    )
    assert susp.status_code == 405  # sanity (only GET /auth/me)

    suspend_res = client.post(
        f"/admin/users/{donor_id}/suspend",
        json={"reason": "Confirmed policy violation"},
        headers=admin_h,
    )
    assert suspend_res.status_code == 200
    assert client.get("/auth/me", headers=donor_h).status_code == 403
    assert client.post("/auth/refresh", json={"refresh_token": donor_login["refresh_token"]}).status_code == 401
    assert (
        client.post(
            "/auth/login", json={"email": "donor@nexus.org", "password": "StrongPass123!"}
        ).status_code
        == 403
    )

    # Restore account -> can log in again
    restore_res = client.post(
        f"/admin/users/{donor_id}/restore",
        json={"reason": "Appeal approved after review"},
        headers=admin_h,
    )
    assert restore_res.status_code == 200
    assert (
        client.post(
            "/auth/login", json={"email": "donor@nexus.org", "password": "StrongPass123!"}
        ).status_code
        == 200
    )

    # Permanent deletion requires valid admin TOTP + confirm=True
    assert (
        client.post(
            f"/admin/users/{donor_id}/delete",
            json={"reason": "Permanent ban", "totp_code": "000000", "confirm": True},
            headers=admin_h,
        ).status_code
        == 401
    )
    del_res = client.post(
        f"/admin/users/{donor_id}/delete",
        json={"reason": "Permanent ban after fraud", "totp_code": pyotp.TOTP(secret).now(), "confirm": True},
        headers=admin_h,
    )
    assert del_res.status_code == 200
    assert del_res.json()["pii_anonymized"] is True

    # Historical donation & audit logs preserved!
    db = TestingSessionLocal()
    assert db.query(FoodDonation).filter(FoodDonation.donor_id == donor_id).count() == 1
    actions = {a.action for a in db.query(AuditLog).filter(AuditLog.target_id == donor_id).all()}
    assert {"user_flagged", "user_suspended", "user_restored", "user_permanently_deleted"}.issubset(actions)
    deleted_user = db.query(User).filter(User.id == donor_id).first()
    assert deleted_user.email.endswith("@deleted.foodresq.local")
    assert deleted_user.phone == "0000000000"
    db.close()

    # Audit log endpoint works for admin
    logs = client.get("/admin/audit-logs", headers=admin_h)
    assert logs.status_code == 200
    assert len(logs.json()) >= 4
