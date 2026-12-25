from datetime import datetime
from typing import Literal

from pydantic import BaseModel, EmailStr, Field

OrgType = Literal[
    "restaurant",
    "hotel",
    "supermarket",
    "grocery",
    "homeless_shelter",
    "ngo",
    "orphanage",
    "old_age_home",
    "community_kitchen",
]


class OrganizationCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=200)
    org_type: OrgType
    is_shelterless_focus: bool = False
    contact_person: str = Field(..., min_length=2, max_length=120)
    email: EmailStr
    phone: str = Field(..., min_length=7, max_length=20)
    address: str = Field(..., min_length=5, max_length=300)
    state: str = Field(..., min_length=2, max_length=100)
    district: str = Field(..., min_length=2, max_length=100)
    pin_code: str = Field(..., min_length=4, max_length=12)
    description: str | None = None
    registration_number: str | None = Field(default=None, max_length=100)
    people_served: int = Field(default=0, ge=0)
    capacity_kg: float = Field(default=0.0, ge=0.0)
    collection_capacity_kg: float = Field(default=0.0, ge=0.0)


class OrganizationUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=200)
    org_type: OrgType | None = None
    is_shelterless_focus: bool | None = None
    contact_person: str | None = Field(default=None, min_length=2, max_length=120)
    email: EmailStr | None = None
    phone: str | None = Field(default=None, min_length=7, max_length=20)
    address: str | None = Field(default=None, min_length=5, max_length=300)
    state: str | None = Field(default=None, min_length=2, max_length=100)
    district: str | None = Field(default=None, min_length=2, max_length=100)
    pin_code: str | None = Field(default=None, min_length=4, max_length=12)
    description: str | None = None
    registration_number: str | None = Field(default=None, max_length=100)
    people_served: int | None = Field(default=None, ge=0)
    capacity_kg: float | None = Field(default=None, ge=0.0)
    collection_capacity_kg: float | None = Field(default=None, ge=0.0)


class OrganizationDocumentOut(BaseModel):
    id: int
    document_type: str
    status: str
    uploaded_at: datetime

    model_config = {"from_attributes": True}


class OrganizationOut(BaseModel):
    id: int
    user_id: int
    name: str
    org_type: str
    is_shelterless_focus: bool
    contact_person: str
    email: EmailStr
    phone: str
    address: str
    state: str
    district: str
    pin_code: str
    description: str | None
    registration_number: str | None
    people_served: int
    capacity_kg: float
    collection_capacity_kg: float
    verification_status: str
    verified_at: datetime | None = None
    rejection_reason: str | None = None
    created_at: datetime
    documents: list[OrganizationDocumentOut] = []

    model_config = {"from_attributes": True}


class OrganizationStatusOut(BaseModel):
    verification_status: str
    verified_at: datetime | None = None
    rejection_reason: str | None = None
    documents_count: int
    documents: list[OrganizationDocumentOut] = []
