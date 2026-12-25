from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.system import DemandForecast
from app.models.user import User
from app.schemas.ml import (
    DemandPredictRequest,
    DemandPredictResponse,
    MLModelsStatusResponse,
    PredictionTransparency,
    SurplusPredictRequest,
    SurplusPredictResponse,
)
from app.services.ml_service import MODEL_VERSION, ml_service

router = APIRouter(prefix="/ml", tags=["ML Predictions"])


@router.post("/predict/demand", response_model=DemandPredictResponse)
def predict_demand(
    payload: DemandPredictRequest,
    current_user: User = Depends(require_role("donor", "admin")),
    db: Session = Depends(get_db),
):
    """Forecast daily food demand (kg) and store the estimate in demand_forecasts."""
    try:
        predicted_kg, lags_imputed = ml_service.predict_demand(payload)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=str(exc))
    except RuntimeError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))

    record = DemandForecast(
        donor_id=current_user.id,
        item_name=payload.food_category,
        prediction_type="demand",
        location=payload.location,
        org_type=payload.org_type,
        historical_avg_sales=payload.historical_avg_sales_kg,
        predicted_demand=predicted_kg,
        predicted_surplus=0.0,
        model_version=MODEL_VERSION,
        is_synthetic_model=True,
        forecast_date=payload.forecast_date,
    )
    db.add(record)
    db.commit()
    db.refresh(record)

    return DemandPredictResponse(
        forecast_id=record.id,
        predicted_demand_kg=predicted_kg,
        forecast_date=payload.forecast_date,
        food_category=payload.food_category,
        location=payload.location,
        org_type=payload.org_type,
        model_version=MODEL_VERSION,
        transparency=PredictionTransparency(historical_lags_imputed=lags_imputed),
    )


@router.post("/predict/surplus", response_model=SurplusPredictResponse)
def predict_surplus(
    payload: SurplusPredictRequest,
    current_user: User = Depends(require_role("donor", "admin")),
    db: Session = Depends(get_db),
):
    """Estimate potential surplus food (kg) and store the estimate in demand_forecasts."""
    try:
        estimated_surplus = ml_service.predict_surplus(payload)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=str(exc))
    except RuntimeError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(exc))

    record = DemandForecast(
        donor_id=current_user.id,
        item_name=payload.food_category,
        prediction_type="surplus",
        location=payload.location,
        org_type=payload.org_type,
        historical_avg_sales=payload.historical_avg_sales_kg,
        predicted_demand=payload.expected_demand_kg,
        predicted_surplus=estimated_surplus,
        model_version=MODEL_VERSION,
        is_synthetic_model=True,
        forecast_date=payload.forecast_date,
    )
    db.add(record)
    db.commit()
    db.refresh(record)

    return SurplusPredictResponse(
        forecast_id=record.id,
        estimated_surplus_kg=estimated_surplus,
        forecast_date=payload.forecast_date,
        food_category=payload.food_category,
        location=payload.location,
        org_type=payload.org_type,
        model_version=MODEL_VERSION,
        transparency=PredictionTransparency(historical_lags_imputed=False),
    )


@router.get("/models/status", response_model=MLModelsStatusResponse)
def get_ml_models_status(_: User = Depends(require_role("admin"))):
    """Admin-only endpoint returning ML model readiness without exposing file paths."""
    return ml_service.get_models_status()
