from unittest.mock import MagicMock

import numpy as np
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
from app.models.system import DemandForecast
from app.models.user import User
from app.schemas.ml import DemandPredictRequest
from app.services.ml_service import MLModelService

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


def _create_user_token(role: str, email: str) -> str:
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
    token = create_access_token(subject=user.id, role=user.role)
    db.close()
    return token


def test_ml_auth_and_role_restrictions():
    payload = {
        "location": "Chennai",
        "org_type": "restaurant",
        "food_category": "cooked_meals",
        "forecast_date": "2026-01-10",
        "historical_avg_sales_kg": 80.0,
        "previous_requests_kg": 70.0,
    }
    assert client.post("/ml/predict/demand", json=payload).status_code == 401
    assert client.get("/ml/models/status").status_code == 401

    rec_tok = _create_user_token("recipient", "rec@ml.com")
    vol_tok = _create_user_token("volunteer", "vol@ml.com")
    donor_tok = _create_user_token("donor", "don@ml.com")

    for tok in (rec_tok, vol_tok):
        assert (
            client.post(
                "/ml/predict/demand",
                json=payload,
                headers={"Authorization": f"Bearer {tok}"},
            ).status_code
            == 403
        )

    # Donor cannot view admin-only model status
    assert (
        client.get(
            "/ml/models/status", headers={"Authorization": f"Bearer {donor_tok}"}
        ).status_code
        == 403
    )


def test_admin_models_status_hides_paths():
    admin_tok = _create_user_token("admin", "admin@ml.com")
    res = client.get(
        "/ml/models/status", headers={"Authorization": f"Bearer {admin_tok}"}
    )
    assert res.status_code == 200
    body = res.json()
    assert len(body["models"]) == 2
    assert all(m["loaded"] is True for m in body["models"])
    assert "saved_models" not in str(body)
    assert ".joblib" not in str(body)


def test_demand_and_surplus_predictions_and_db_storage():
    donor_tok = _create_user_token("donor", "donor@ml.com")
    headers = {"Authorization": f"Bearer {donor_tok}"}

    # Demand prediction with missing optional lags
    demand_res = client.post(
        "/ml/predict/demand",
        json={
            "location": "Chennai",
            "org_type": "hotel",
            "food_category": "cooked_meals",
            "forecast_date": "2026-01-10",
            "historical_avg_sales_kg": 100.0,
            "previous_requests_kg": 85.0,
        },
        headers=headers,
    )
    assert demand_res.status_code == 200
    d_body = demand_res.json()
    assert d_body["predicted_demand_kg"] >= 0
    assert d_body["transparency"]["is_estimate"] is True
    assert d_body["transparency"]["trained_on_synthetic_data"] is True
    assert d_body["transparency"]["historical_lags_imputed"] is True
    assert "food safety" in d_body["transparency"]["food_safety_disclaimer"].lower()

    # Surplus prediction
    surplus_res = client.post(
        "/ml/predict/surplus",
        json={
            "available_inventory_kg": 120.0,
            "food_category": "cooked_meals",
            "location": "Chennai",
            "org_type": "hotel",
            "forecast_date": "2026-01-10",
            "expected_demand_kg": 95.0,
            "historical_avg_sales_kg": 92.0,
            "previous_surplus_kg": 10.0,
        },
        headers=headers,
    )
    assert surplus_res.status_code == 200
    s_body = surplus_res.json()
    assert 0.0 <= s_body["estimated_surplus_kg"] <= 120.0

    # Verify DB persistence
    db = TestingSessionLocal()
    rows = db.query(DemandForecast).all()
    assert len(rows) == 2
    assert {r.prediction_type for r in rows} == {"demand", "surplus"}
    db.close()


def test_invalid_inputs_rejected():
    donor_tok = _create_user_token("donor", "badinput@ml.com")
    headers = {"Authorization": f"Bearer {donor_tok}"}

    # Negative inventory
    res1 = client.post(
        "/ml/predict/surplus",
        json={
            "available_inventory_kg": -10.0,
            "food_category": "cooked_meals",
            "location": "Chennai",
            "org_type": "hotel",
            "forecast_date": "2026-01-10",
            "expected_demand_kg": 50.0,
            "historical_avg_sales_kg": 50.0,
            "previous_surplus_kg": 5.0,
        },
        headers=headers,
    )
    assert res1.status_code == 422

    # Unsupported category & location
    res2 = client.post(
        "/ml/predict/demand",
        json={
            "location": "UnknownCity",
            "org_type": "restaurant",
            "food_category": "invalid_cat",
            "forecast_date": "2026-01-10",
            "historical_avg_sales_kg": 50.0,
            "previous_requests_kg": 40.0,
        },
        headers=headers,
    )
    assert res2.status_code == 422


def test_non_finite_and_negative_output_guards():
    svc = MLModelService()
    mock_model = MagicMock()

    # Non-finite output -> ValueError
    mock_model.predict.return_value = np.array([np.nan])
    svc._demand_model = mock_model
    req = DemandPredictRequest(
        location="Chennai",
        org_type="restaurant",
        food_category="cooked_meals",
        forecast_date="2026-01-10",
        historical_avg_sales_kg=60.0,
        previous_requests_kg=50.0,
        lag_1d_demand_kg=55.0,
        rolling_7d_demand_kg=58.0,
    )
    with pytest.raises(ValueError):
        svc.predict_demand(req)

    # Negative output -> clamped to 0.0
    mock_model.predict.return_value = np.array([-15.0])
    val, _ = svc.predict_demand(req)
    assert val == 0.0
