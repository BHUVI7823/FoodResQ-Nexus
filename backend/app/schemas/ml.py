import math
from datetime import date
from typing import Literal

from pydantic import BaseModel, Field, field_validator

LocationType = Literal["Chennai", "Coimbatore", "Madurai", "Bengaluru"]
MLOrgType = Literal["restaurant", "hotel", "supermarket", "community_kitchen"]
FoodCategoryType = Literal["cooked_meals", "bakery", "vegetables", "dairy", "grains"]


def _ensure_finite(v: float | None) -> float | None:
    if v is not None and not math.isfinite(v):
        raise ValueError("Value must be a finite number")
    return v


class PredictionTransparency(BaseModel):
    is_estimate: bool = True
    trained_on_synthetic_data: bool = True
    requires_real_data_validation: bool = True
    historical_lags_imputed: bool = False
    food_safety_disclaimer: str = (
        "ML predictions are planning estimates only and never determine food safety or edibility."
    )
    disclaimer: str = (
        "Results are estimates trained on synthetic historical data and require validation against real operational data."
    )


class DemandPredictRequest(BaseModel):
    location: LocationType
    org_type: MLOrgType
    food_category: FoodCategoryType
    forecast_date: date
    historical_avg_sales_kg: float = Field(..., ge=0.0)
    previous_requests_kg: float = Field(..., ge=0.0)
    lag_1d_demand_kg: float | None = Field(default=None, ge=0.0)
    rolling_7d_demand_kg: float | None = Field(default=None, ge=0.0)

    @field_validator(
        "historical_avg_sales_kg",
        "previous_requests_kg",
        "lag_1d_demand_kg",
        "rolling_7d_demand_kg",
    )
    @classmethod
    def check_finite(cls, v: float | None) -> float | None:
        return _ensure_finite(v)


class DemandPredictResponse(BaseModel):
    forecast_id: int
    predicted_demand_kg: float
    forecast_date: date
    food_category: str
    location: str
    org_type: str
    model_version: str
    transparency: PredictionTransparency


class SurplusPredictRequest(BaseModel):
    available_inventory_kg: float = Field(..., ge=0.0)
    food_category: FoodCategoryType
    location: LocationType
    org_type: MLOrgType
    forecast_date: date
    expected_demand_kg: float = Field(..., ge=0.0)
    historical_avg_sales_kg: float = Field(..., ge=0.0)
    previous_surplus_kg: float = Field(..., ge=0.0)

    @field_validator(
        "available_inventory_kg",
        "expected_demand_kg",
        "historical_avg_sales_kg",
        "previous_surplus_kg",
    )
    @classmethod
    def check_finite(cls, v: float | None) -> float | None:
        return _ensure_finite(v)


class SurplusPredictResponse(BaseModel):
    forecast_id: int
    estimated_surplus_kg: float
    forecast_date: date
    food_category: str
    location: str
    org_type: str
    model_version: str
    transparency: PredictionTransparency


class ModelStatusItem(BaseModel):
    model_key: str
    loaded: bool
    algorithm: str | None
    model_version: str
    feature_count: int
    trained_on_synthetic_data: bool = True


class MLModelsStatusResponse(BaseModel):
    models: list[ModelStatusItem]
    supported_locations: list[str]
    supported_org_types: list[str]
    supported_food_categories: list[str]
