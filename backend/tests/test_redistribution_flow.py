from datetime import datetime, timedelta, timezone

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


def _create_user_and_org(role: str, email: str, is_shelterless: bool = False, approved: bool = True) -> tuple[int, str]:
    db = TestingSessionLocal()
    user = User(
        full_name=f"{role} User",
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

    if role in ("donor", "recipient"):
        org = Organization(
            user_id=user.id,
            name=f"{role} Org",
            org_type="homeless_shelter" if is_shelterless else ("restaurant" if role == "donor" else "ngo"),
            is_shelterless_focus=is_shelterless,
            contact_person="Manager",
            email=email,
            phone="9876543210",
            address="12 Main St",
            state="Tamil Nadu",
            district="Chennai",
            pin_code="600001",
            people_served=120 if is_shelterless else 40,
            collection_capacity_kg=30.0,
            verification_status="approved" if approved else "pending",
        )
        db.add(org)
        db.commit()

    token = create_access_token(subject=user.id, role=user.role)
    uid = user.id
    db.close()
    return uid, token


def test_full_redistribution_matching_delivery_and_analytics():
    _, donor_tok = _create_user_and_org("donor", "donor@flow.com")
    _, shelter_tok = _create_user_and_org("recipient", "shelter@flow.com", is_shelterless=True)
    _, ngo_tok = _create_user_and_org("recipient", "ngo@flow.com", is_shelterless=False)
    _, vol_tok = _create_user_and_org("volunteer", "vol@flow.com")
    _, admin_tok = _create_user_and_org("admin", "admin@flow.com")

    now = datetime.now(timezone.utc)
    # 1. Expired food blocked
    bad_don = client.post(
        "/donations",
        json={
            "food_name": "Old Rice",
            "category": "cooked_meals",
            "quantity_kg": 20.0,
            "prepared_at": (now - timedelta(hours=10)).isoformat(),
            "expires_at": (now - timedelta(hours=1)).isoformat(),
            "storage_conditions": "Room temp",
            "safety_checklist_passed": True,
        },
        headers={"Authorization": f"Bearer {donor_tok}"},
    )
    assert bad_don.status_code == 400

    # 2. Valid donation (50 kg)
    don = client.post(
        "/donations",
        json={
            "food_name": "Fresh Meals",
            "category": "cooked_meals",
            "quantity_kg": 50.0,
            "prepared_at": (now - timedelta(hours=1)).isoformat(),
            "expires_at": (now + timedelta(hours=6)).isoformat(),
            "storage_conditions": "Hot box",
            "safety_checklist_passed": True,
        },
        headers={"Authorization": f"Bearer {donor_tok}"},
    )
    assert don.status_code == 201
    don_id = don.json()["id"]

    # 3. Recipients create requests (NGO requests 25 kg, Shelter requests 25 kg)
    assert client.post(
        "/recipient-requests",
        json={"requested_kg": 25.0, "urgency_level": 2},
        headers={"Authorization": f"Bearer {ngo_tok}"},
    ).status_code == 201
    assert client.post(
        "/recipient-requests",
        json={"requested_kg": 25.0, "urgency_level": 5},
        headers={"Authorization": f"Bearer {shelter_tok}"},
    ).status_code == 201

    # 4. Priority matching -> Shelter gets higher priority_score
    matches = client.post(
        f"/matching/run/{don_id}",
        headers={"Authorization": f"Bearer {donor_tok}"},
    )
    assert matches.status_code == 200
    m_list = matches.json()
    assert len(m_list) == 2
    assert m_list[0]["priority_score"] > m_list[1]["priority_score"]

    # 5. Volunteer accepts and delivers first task
    avail = client.get("/deliveries/available", headers={"Authorization": f"Bearer {vol_tok}"})
    assert avail.status_code == 200
    del_id = avail.json()[0]["id"]

    assert client.post(
        f"/deliveries/{del_id}/accept",
        headers={"Authorization": f"Bearer {vol_tok}"},
    ).status_code == 200
    assert client.patch(
        f"/deliveries/{del_id}/status",
        json={"status": "in_transit"},
        headers={"Authorization": f"Bearer {vol_tok}"},
    ).status_code == 200
    assert client.patch(
        f"/deliveries/{del_id}/status",
        json={"status": "delivered", "proof_notes": "Handed over safely"},
        headers={"Authorization": f"Bearer {vol_tok}"},
    ).status_code == 200

    # 6. Analytics & Admin User Management
    summary = client.get("/analytics/summary", headers={"Authorization": f"Bearer {admin_tok}"})
    assert summary.status_code == 200
    assert summary.json()["total_donated_kg"] == 50.0
    assert summary.json()["completed_deliveries"] == 1

    users = client.get("/admin/users", headers={"Authorization": f"Bearer {admin_tok}"})
    assert users.status_code == 200
    assert len(users.json()) == 5
