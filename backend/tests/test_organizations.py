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


def _create_user_and_token(role: str, email: str) -> str:
    db = TestingSessionLocal()
    user = User(
        full_name="Test User",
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
    db.close()
    return token


def _org_payload():
    return {
        "name": "Hope Shelter",
        "org_type": "homeless_shelter",
        "is_shelterless_focus": True,
        "contact_person": "Ravi Kumar",
        "email": "hope@shelter.org",
        "phone": "9876543210",
        "address": "12 Main Road",
        "state": "Tamil Nadu",
        "district": "Chennai",
        "pin_code": "600001",
        "description": "Serving shelterless people",
        "registration_number": "TN-NGO-101",
        "people_served": 150,
        "capacity_kg": 100.0,
        "collection_capacity_kg": 50.0,
    }


def test_unauthorized_and_role_access():
    res = client.get("/organizations/me")
    assert res.status_code == 401

    vol_token = _create_user_and_token("volunteer", "vol@org.com")
    res = client.post(
        "/organizations/me",
        json=_org_payload(),
        headers={"Authorization": f"Bearer {vol_token}"},
    )
    assert res.status_code == 403


def test_organization_create_update_upload_and_status(tmp_path, monkeypatch):
    monkeypatch.setattr("app.routers.organizations.UPLOAD_ROOT", tmp_path)
    token = _create_user_and_token("recipient", "shelter@org.com")
    headers = {"Authorization": f"Bearer {token}"}

    # 1. Create
    res = client.post("/organizations/me", json=_org_payload(), headers=headers)
    assert res.status_code == 201
    assert res.json()["verification_status"] == "not_submitted"

    # 2. Update
    res = client.put(
        "/organizations/me",
        json={"people_served": 200},
        headers=headers,
    )
    assert res.status_code == 200
    assert res.json()["people_served"] == 200

    # 3. Invalid file type
    bad_file = {"file": ("malware.exe", io.BytesIO(b"bad"), "application/octet-stream")}
    res = client.post(
        "/organizations/me/documents",
        data={"document_type": "registration_certificate"},
        files=bad_file,
        headers=headers,
    )
    assert res.status_code == 400

    # 4. Valid PDF upload -> status becomes pending
    good_file = {"file": ("cert.pdf", io.BytesIO(b"%PDF-1.4 test"), "application/pdf")}
    res = client.post(
        "/organizations/me/documents",
        data={"document_type": "registration_certificate"},
        files=good_file,
        headers=headers,
    )
    assert res.status_code == 201

    # 5. Oversized file (>5MB) rejected
    big_file = {"file": ("big.pdf", io.BytesIO(b"%PDF-1.4 " + b"a" * (5 * 1024 * 1024 + 10)), "application/pdf")}
    big_res = client.post(
        "/organizations/me/documents",
        data={"document_type": "govt_proof"},
        files=big_file,
        headers=headers,
    )
    assert big_res.status_code == 400

    # 6. Fake extension (exe disguised as pdf) rejected
    fake_pdf = {"file": ("fake.pdf", io.BytesIO(b"MZ_NOT_A_PDF"), "application/pdf")}
    fake_res = client.post(
        "/organizations/me/documents",
        data={"document_type": "govt_proof"},
        files=fake_pdf,
        headers=headers,
    )
    assert fake_res.status_code == 400

    # 7. Check status
    status_res = client.get("/organizations/me/status", headers=headers)
    assert status_res.status_code == 200
    assert status_res.json()["verification_status"] == "pending"
    assert status_res.json()["documents_count"] == 1

    # 8. Donor 2 cannot see Recipient's organization (gets 404 for their own /me)
    donor_token = _create_user_and_token("donor", "other@donor.com")
    other_res = client.get(
        "/organizations/me",
        headers={"Authorization": f"Bearer {donor_token}"},
    )
    assert other_res.status_code == 404

    # 9. Admin role cannot create org profile directly on /organizations/me
    admin_token = _create_user_and_token("admin", "admin@foodresq.org")
    admin_res = client.post(
        "/organizations/me",
        json=_org_payload(),
        headers={"Authorization": f"Bearer {admin_token}"},
    )
    assert admin_res.status_code == 403
