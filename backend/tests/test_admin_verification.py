import io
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
from app.models.organization import Organization
from app.models.system import AuditLog, Notification
from app.models.user import User

test_engine = create_engine(
    "sqlite:///:memory:",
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
def setup_db():
    Base.metadata.create_all(bind=test_engine)
    app.dependency_overrides[get_db] = override_get_db
    limiter.enabled = False
    yield
    limiter.enabled = True
    app.dependency_overrides.clear()
    Base.metadata.drop_all(bind=test_engine)


client = TestClient(app)


def _create_user_and_token(role: str, email: str) -> tuple[int, str]:
    db = TestingSessionLocal()
    user = User(
        full_name=f"{role.title()} User",
        email=email,
        phone="9876543210",
        password_hash=hash_password("Pass1234!"),
        role=role,
        is_verified=True,
        is_active=True,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    token = create_access_token(subject=user.id, role=user.role)
    uid = user.id
    db.close()
    return uid, token


def _create_pending_org(tmp_path, monkeypatch, email: str, org_type: str = "homeless_shelter"):
    monkeypatch.setattr("app.routers.organizations.UPLOAD_ROOT", tmp_path)
    monkeypatch.setattr("app.routers.admin.UPLOAD_ROOT", tmp_path)
    uid, token = _create_user_and_token("recipient", email)
    headers = {"Authorization": f"Bearer {token}"}
    res = client.post(
        "/organizations/me",
        json={
            "name": "Hope Shelter",
            "org_type": org_type,
            "is_shelterless_focus": True,
            "contact_person": "Ravi",
            "email": email,
            "phone": "9876543210",
            "address": "12 Main St",
            "state": "Tamil Nadu",
            "district": "Chennai",
            "pin_code": "600001",
        },
        headers=headers,
    )
    assert res.status_code == 201
    org_id = res.json()["id"]

    doc_res = client.post(
        "/organizations/me/documents",
        data={"document_type": "registration_certificate"},
        files={"file": ("cert.pdf", io.BytesIO(b"%PDF-1.4 test"), "application/pdf")},
        headers=headers,
    )
    assert doc_res.status_code == 201
    doc_id = doc_res.json()["id"]
    return uid, token, org_id, doc_id


def test_non_admin_roles_denied(tmp_path, monkeypatch):
    _, recipient_token, org_id, doc_id = _create_pending_org(tmp_path, monkeypatch, "rec@org.com")
    _, donor_token = _create_user_and_token("donor", "don@org.com")
    _, vol_token = _create_user_and_token("volunteer", "vol@org.com")

    assert client.get("/admin/dashboard").status_code == 401
    for tok in (recipient_token, donor_token, vol_token):
        h = {"Authorization": f"Bearer {tok}"}
        assert client.get("/admin/dashboard", headers=h).status_code == 403
        assert client.get("/admin/organizations", headers=h).status_code == 403
        assert client.get(f"/admin/organizations/{org_id}/documents/{doc_id}/preview", headers=h).status_code == 403
        assert client.post(f"/admin/organizations/{org_id}/approve", headers=h).status_code == 403
        assert client.post(f"/admin/organizations/{org_id}/reject", json={"reason": "Invalid"}, headers=h).status_code == 403


def test_admin_approve_workflow_and_audit_and_notifications(tmp_path, monkeypatch):
    uid, recipient_token, org_id, doc_id = _create_pending_org(tmp_path, monkeypatch, "shelter1@org.com")
    admin_id, admin_token = _create_user_and_token("admin", "admin@foodresq.org")
    admin_headers = {"Authorization": f"Bearer {admin_token}"}

    # Dashboard & pending list
    dash = client.get("/admin/dashboard", headers=admin_headers)
    assert dash.status_code == 200
    assert dash.json()["pending_count"] == 1

    pending_list = client.get("/admin/organizations?verification_status=pending", headers=admin_headers)
    assert pending_list.status_code == 200
    assert len(pending_list.json()) == 1

    # Secure document preview works for admin
    preview = client.get(f"/admin/organizations/{org_id}/documents/{doc_id}/preview", headers=admin_headers)
    assert preview.status_code == 200
    assert preview.content.startswith(b"%PDF-1.4")

    # Approve
    approve = client.post(f"/admin/organizations/{org_id}/approve", headers=admin_headers)
    assert approve.status_code == 200
    assert approve.json()["verification_status"] == "approved"
    assert approve.json()["verified_by_admin_id"] == admin_id

    # Invalid repeated transition
    repeat = client.post(f"/admin/organizations/{org_id}/approve", headers=admin_headers)
    assert repeat.status_code == 400
    repeat_reject = client.post(
        f"/admin/organizations/{org_id}/reject",
        json={"reason": "Should fail"},
        headers=admin_headers,
    )
    assert repeat_reject.status_code == 400

    # Audit log & verification history
    history = client.get("/admin/verification-history", headers=admin_headers)
    assert history.status_code == 200
    assert len(history.json()) == 1
    assert history.json()[0]["action"] == "organization_approved"

    # Notifications for recipient (1 doc submit + 1 approved)
    notifs = client.get("/notifications/me", headers={"Authorization": f"Bearer {recipient_token}"})
    assert notifs.status_code == 200
    assert len(notifs.json()) == 2


def test_admin_reject_requires_reason_and_allows_resubmission(tmp_path, monkeypatch):
    _, recipient_token, org_id, _ = _create_pending_org(tmp_path, monkeypatch, "shelter2@org.com")
    _, admin_token = _create_user_and_token("admin", "admin2@foodresq.org")
    admin_headers = {"Authorization": f"Bearer {admin_token}"}
    rec_headers = {"Authorization": f"Bearer {recipient_token}"}

    # Missing/short reason fails validation
    bad_reject = client.post(
        f"/admin/organizations/{org_id}/reject",
        json={"reason": "No"},
        headers=admin_headers,
    )
    assert bad_reject.status_code == 422

    # Valid rejection
    reject = client.post(
        f"/admin/organizations/{org_id}/reject",
        json={"reason": "Blurry registration certificate"},
        headers=admin_headers,
    )
    assert reject.status_code == 200
    assert reject.json()["verification_status"] == "rejected"
    assert reject.json()["rejection_reason"] == "Blurry registration certificate"

    # Recipient sees reason & can resubmit
    status_res = client.get("/organizations/me/status", headers=rec_headers)
    assert status_res.json()["rejection_reason"] == "Blurry registration certificate"

    resubmit = client.post(
        "/organizations/me/documents",
        data={"document_type": "registration_certificate"},
        files={"file": ("clear.pdf", io.BytesIO(b"%PDF-1.4 clear"), "application/pdf")},
        headers=rec_headers,
    )
    assert resubmit.status_code == 201
    assert client.get("/organizations/me/status", headers=rec_headers).json()["verification_status"] == "pending"


def test_admin_cannot_approve_own_organization():
    admin_id, admin_token = _create_user_and_token("admin", "selfadmin@foodresq.org")
    db = TestingSessionLocal()
    org = Organization(
        user_id=admin_id,
        name="Self Org",
        org_type="ngo",
        is_shelterless_focus=False,
        contact_person="Self",
        email="selfadmin@foodresq.org",
        phone="9876543210",
        address="12 Street",
        state="Tamil Nadu",
        district="Chennai",
        pin_code="600001",
        verification_status="pending",
    )
    db.add(org)
    db.commit()
    db.refresh(org)
    org_id = org.id
    db.close()

    res = client.post(
        f"/admin/organizations/{org_id}/approve",
        headers={"Authorization": f"Bearer {admin_token}"},
    )
    assert res.status_code == 403
