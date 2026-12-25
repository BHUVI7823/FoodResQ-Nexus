from datetime import datetime
from pydantic import BaseModel, Field


class DonationCreate(BaseModel):
    food_name: str = Field(..., min_length=2, max_length=150)
    category: str = Field(..., min_length=2, max_length=80)
    quantity_kg: float = Field(..., gt=0.0)
    prepared_at: datetime
    expires_at: datetime
    storage_conditions: str = Field(..., min_length=2, max_length=150)
    safety_checklist_passed: bool


class DonationOut(BaseModel):
    id: int
    donor_id: int
    food_name: str
    category: str
    quantity_kg: float
    remaining_quantity_kg: float
    prepared_at: datetime
    expires_at: datetime
    storage_conditions: str
    safety_checklist_passed: bool
    is_safe_verified: bool
    status: str
    created_at: datetime

    model_config = {"from_attributes": True}


class RecipientRequestCreate(BaseModel):
    requested_kg: float = Field(..., gt=0.0)
    urgency_level: int = Field(default=1, ge=1, le=5)
    notes: str | None = None


class RecipientRequestOut(BaseModel):
    id: int
    recipient_org_id: int
    requested_kg: float
    urgency_level: int
    notes: str | None
    status: str
    created_at: datetime

    model_config = {"from_attributes": True}


class DistributionMatchOut(BaseModel):
    id: int
    donation_id: int
    recipient_org_id: int
    allocated_kg: float
    priority_score: float
    status: str
    matched_at: datetime

    model_config = {"from_attributes": True}


class DeliveryOut(BaseModel):
    id: int
    match_id: int
    volunteer_id: int | None
    pickup_time: datetime | None
    delivery_time: datetime | None
    status: str
    proof_notes: str | None
    created_at: datetime

    model_config = {"from_attributes": True}


class DeliveryStatusUpdate(BaseModel):
    status: str = Field(..., pattern="^(in_transit|delivered)$")
    proof_notes: str | None = None
