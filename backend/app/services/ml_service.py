import math
from pathlib import Path
import joblib
import numpy as np
import pandas as pd

from app.ml.dataset_generator import (
    FOOD_CATEGORIES,
    LOCATIONS,
    ORG_TYPES,
    _season_for_month,
)
from app.ml.demand_pipeline import (
    DEMAND_CATEGORICAL_FEATURES,
    DEMAND_MODEL_PATH,
    DEMAND_NUMERIC_FEATURES,
)
from app.ml.surplus_pipeline import (
    SURPLUS_CATEGORICAL_FEATURES,
    SURPLUS_MODEL_PATH,
    SURPLUS_NUMERIC_FEATURES,
)
from app.schemas.ml import DemandPredictRequest, SurplusPredictRequest

MODEL_VERSION = "1.0.0-synthetic"


class MLModelService:
    """Loads saved Scikit-learn pipelines safely and performs validated inference."""

    def __init__(
        self,
        demand_path: Path = DEMAND_MODEL_PATH,
        surplus_path: Path = SURPLUS_MODEL_PATH,
    ):
        self._demand_path = demand_path
        self._surplus_path = surplus_path
        self._demand_model = None
        self._surplus_model = None

    def _get_demand_model(self):
        if self._demand_model is None:
            if not self._demand_path.is_file():
                raise RuntimeError("Demand forecasting model artifact is unavailable")
            self._demand_model = joblib.load(self._demand_path)
        return self._demand_model

    def _get_surplus_model(self):
        if self._surplus_model is None:
            if not self._surplus_path.is_file():
                raise RuntimeError("Surplus prediction model artifact is unavailable")
            self._surplus_model = joblib.load(self._surplus_path)
        return self._surplus_model

    def predict_demand(self, payload: DemandPredictRequest) -> tuple[float, bool]:
        """Return (predicted_demand_kg, historical_lags_imputed)."""
        model = self._get_demand_model()
        dow = payload.forecast_date.weekday()
        month = payload.forecast_date.month
        is_weekend = 1 if dow >= 5 else 0
        season = _season_for_month(month)

        lags_imputed = (
            payload.lag_1d_demand_kg is None or payload.rolling_7d_demand_kg is None
        )

        row = {
            "historical_avg_sales_kg": payload.historical_avg_sales_kg,
            "previous_requests_kg": payload.previous_requests_kg,
            "lag_1d_demand_kg": (
                payload.lag_1d_demand_kg
                if payload.lag_1d_demand_kg is not None
                else np.nan
            ),
            "rolling_7d_demand_kg": (
                payload.rolling_7d_demand_kg
                if payload.rolling_7d_demand_kg is not None
                else np.nan
            ),
            "day_of_week": dow,
            "month": month,
            "is_weekend": is_weekend,
            "location": payload.location,
            "org_type": payload.org_type,
            "food_category": payload.food_category,
            "season": season,
        }
        cols = DEMAND_NUMERIC_FEATURES + DEMAND_CATEGORICAL_FEATURES
        df = pd.DataFrame([row], columns=cols)
        raw_pred = float(model.predict(df)[0])
        if not math.isfinite(raw_pred):
            raise ValueError("Model returned a non-finite demand prediction")

        return round(max(0.0, raw_pred), 2), lags_imputed

    def predict_surplus(self, payload: SurplusPredictRequest) -> float:
        """Return non-negative finite estimated_surplus_kg."""
        model = self._get_surplus_model()
        dow = payload.forecast_date.weekday()
        month = payload.forecast_date.month
        is_weekend = 1 if dow >= 5 else 0
        season = _season_for_month(month)

        ratio = (
            payload.available_inventory_kg / payload.expected_demand_kg
            if payload.expected_demand_kg > 0
            else 1.0
        )

        row = {
            "available_inventory_kg": payload.available_inventory_kg,
            "historical_avg_sales_kg": payload.historical_avg_sales_kg,
            "rolling_7d_demand_kg": payload.expected_demand_kg,
            "previous_surplus_kg": payload.previous_surplus_kg,
            "inventory_to_expected_ratio": ratio,
            "day_of_week": dow,
            "month": month,
            "is_weekend": is_weekend,
            "location": payload.location,
            "org_type": payload.org_type,
            "food_category": payload.food_category,
            "season": season,
        }
        cols = SURPLUS_NUMERIC_FEATURES + SURPLUS_CATEGORICAL_FEATURES
        df = pd.DataFrame([row], columns=cols)
        raw_pred = float(model.predict(df)[0])
        if not math.isfinite(raw_pred):
            raise ValueError("Model returned a non-finite surplus prediction")

        # Surplus cannot be negative or exceed available inventory
        clamped = min(payload.available_inventory_kg, max(0.0, raw_pred))
        return round(clamped, 2)

    def get_models_status(self) -> dict:
        """Return safe model health & metadata without exposing filesystem paths."""
        items = []
        for key, loader, expected_cols in (
            ("demand_forecasting", self._get_demand_model, DEMAND_NUMERIC_FEATURES + DEMAND_CATEGORICAL_FEATURES),
            ("surplus_prediction", self._get_surplus_model, SURPLUS_NUMERIC_FEATURES + SURPLUS_CATEGORICAL_FEATURES),
        ):
            try:
                pipe = loader()
                algo = type(pipe.named_steps["model"]).__name__
                loaded = True
            except Exception:
                algo = None
                loaded = False
            items.append(
                {
                    "model_key": key,
                    "loaded": loaded,
                    "algorithm": algo,
                    "model_version": MODEL_VERSION,
                    "feature_count": len(expected_cols),
                    "trained_on_synthetic_data": True,
                }
            )
        return {
            "models": items,
            "supported_locations": LOCATIONS,
            "supported_org_types": ORG_TYPES,
            "supported_food_categories": FOOD_CATEGORIES,
        }


ml_service = MLModelService()
