from datetime import datetime

from pydantic import BaseModel, Field


class AdminDashboardSummary(BaseModel):
    total_organizations: int
    pending_count: int
    approved_count: int
    rejected_count: int
    not_submitted_count: int


class RejectOrganizationRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)


class VerificationDecisionResponse(BaseModel):
    organization_id: int
    verification_status: str
    verified_by_admin_id: int
    verified_at: datetime
    rejection_reason: str | None = None


class AuditLogOut(BaseModel):
    id: int
    user_id: int | None
    action: str
    target_table: str
    target_id: int | None
    details: str | None
    created_at: datetime

    model_config = {"from_attributes": True}


class NotificationOut(BaseModel):
    id: int
    title: str
    message: str
    is_read: bool
    created_at: datetime

    model_config = {"from_attributes": True}


class UserModerationReasonRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)


class PermanentDeleteUserRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)
    totp_code: str = Field(..., min_length=6, max_length=6)
    confirm: bool = Field(..., description="Must be true to confirm permanent deletion")


class UserManagementSummary(BaseModel):
    total_users: int
    active_users: int
    suspended_users: int
    pending_verification_users: int
    verified_organizations: int
    flagged_users: int
