from datetime import datetime, timezone
from pathlib import Path

import pyotp
from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import FileResponse
from sqlalchemy import or_
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.core.limiter import limiter
from app.core.security import hash_password
from app.db.database import get_db
from app.models.delivery import Delivery
from app.models.donation import FoodDonation, RecipientRequest
from app.models.organization import Organization, OrganizationDocument
from app.models.system import AuditLog, Notification
from app.models.user import RefreshToken, User, UserRole
from app.routers.organizations import UPLOAD_ROOT
from app.schemas.admin import (
    AdminDashboardSummary,
    AuditLogOut,
    PermanentDeleteUserRequest,
    RejectOrganizationRequest,
    UserManagementSummary,
    UserModerationReasonRequest,
    VerificationDecisionResponse,
)
from app.schemas.organization import OrganizationOut

router = APIRouter(prefix="/admin", tags=["Admin Verification"])


def _utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


@router.get("/dashboard", response_model=AdminDashboardSummary)
def get_admin_dashboard(
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Return organization verification counts for the admin dashboard."""
    total = db.query(Organization).count()
    pending = db.query(Organization).filter(Organization.verification_status == "pending").count()
    approved = db.query(Organization).filter(Organization.verification_status == "approved").count()
    rejected = db.query(Organization).filter(Organization.verification_status == "rejected").count()
    not_submitted = db.query(Organization).filter(Organization.verification_status == "not_submitted").count()
    return AdminDashboardSummary(
        total_organizations=total,
        pending_count=pending,
        approved_count=approved,
        rejected_count=rejected,
        not_submitted_count=not_submitted,
    )


@router.get("/organizations", response_model=list[OrganizationOut])
def list_organizations(
    verification_status: str | None = Query(default=None),
    org_type: str | None = Query(default=None),
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """List organizations with optional status and type filters."""
    query = db.query(Organization)
    if verification_status:
        query = query.filter(Organization.verification_status == verification_status)
    if org_type:
        query = query.filter(Organization.org_type == org_type)
    return query.order_by(Organization.created_at.desc()).all()


@router.get("/organizations/{org_id}", response_model=OrganizationOut)
def get_organization_details(
    org_id: int,
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Retrieve full profile and submitted document metadata for review."""
    org = db.query(Organization).filter(Organization.id == org_id).first()
    if not org:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Organization not found")
    return org


@router.get("/organizations/{org_id}/documents/{doc_id}/preview")
def preview_organization_document(
    org_id: int,
    doc_id: int,
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Securely stream a private verification document for admin review."""
    doc = (
        db.query(OrganizationDocument)
        .filter(OrganizationDocument.id == doc_id, OrganizationDocument.organization_id == org_id)
        .first()
    )
    if not doc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document not found")

    file_path = Path(doc.file_path).resolve()
    upload_root = UPLOAD_ROOT.resolve()
    if upload_root not in file_path.parents or not file_path.is_file():
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Document file unavailable")

    return FileResponse(path=file_path)


@router.post("/organizations/{org_id}/approve", response_model=VerificationDecisionResponse)
def approve_organization(
    org_id: int,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Approve a pending organization, create audit log and notification."""
    org = db.query(Organization).filter(Organization.id == org_id).first()
    if not org:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Organization not found")

    if org.user_id == current_admin.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Administrators cannot approve their own organization",
        )

    if org.verification_status != "pending":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot approve organization from '{org.verification_status}' state",
        )

    now = _utcnow()
    org.verification_status = "approved"
    org.verified_by_admin_id = current_admin.id
    org.verified_at = now
    org.rejection_reason = None

    for doc in org.documents:
        if doc.status == "pending":
            doc.status = "approved"
            doc.reviewed_by = current_admin.id

    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="organization_approved",
            target_table="organizations",
            target_id=org.id,
            details=f"Approved organization '{org.name}' (id={org.id})",
        )
    )
    db.add(
        Notification(
            user_id=org.user_id,
            title="Organization Approved",
            message=f"Your organization '{org.name}' has been verified and approved.",
        )
    )
    db.commit()
    db.refresh(org)

    return VerificationDecisionResponse(
        organization_id=org.id,
        verification_status=org.verification_status,
        verified_by_admin_id=current_admin.id,
        verified_at=now,
    )


@router.post("/organizations/{org_id}/reject", response_model=VerificationDecisionResponse)
def reject_organization(
    org_id: int,
    payload: RejectOrganizationRequest,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Reject a pending organization with a mandatory reason, log audit & notify."""
    org = db.query(Organization).filter(Organization.id == org_id).first()
    if not org:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Organization not found")

    if org.user_id == current_admin.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Administrators cannot reject their own organization",
        )

    if org.verification_status != "pending":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot reject organization from '{org.verification_status}' state",
        )

    now = _utcnow()
    org.verification_status = "rejected"
    org.verified_by_admin_id = current_admin.id
    org.verified_at = now
    org.rejection_reason = payload.reason.strip()

    for doc in org.documents:
        if doc.status == "pending":
            doc.status = "rejected"
            doc.reviewed_by = current_admin.id

    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="organization_rejected",
            target_table="organizations",
            target_id=org.id,
            details=f"Rejected organization '{org.name}' (id={org.id}). Reason: {org.rejection_reason}",
        )
    )
    db.add(
        Notification(
            user_id=org.user_id,
            title="Organization Verification Rejected",
            message=f"Your organization '{org.name}' was rejected. Reason: {org.rejection_reason}. Please update your details and resubmit.",
        )
    )
    db.commit()
    db.refresh(org)

    return VerificationDecisionResponse(
        organization_id=org.id,
        verification_status=org.verification_status,
        verified_by_admin_id=current_admin.id,
        verified_at=now,
        rejection_reason=org.rejection_reason,
    )


@router.get("/verification-history", response_model=list[AuditLogOut])
def get_verification_history(
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Return audit logs for organization approval and rejection actions."""
    return (
        db.query(AuditLog)
        .filter(AuditLog.target_table == "organizations")
        .order_by(AuditLog.created_at.desc())
        .all()
    )


def _count_active_admins(db: Session) -> int:
    return (
        db.query(User)
        .join(UserRole, UserRole.user_id == User.id)
        .filter(
            UserRole.role == "admin",
            User.is_active == True,  # noqa: E712
            User.account_status == "active",
        )
        .distinct()
        .count()
    )


def _mask_phone(phone: str) -> str:
    if len(phone) <= 4:
        return "****"
    return "*" * (len(phone) - 4) + phone[-4:]


def _suspicious_indicators(db: Session, user: User) -> list[str]:
    indicators: list[str] = []
    if user.failed_login_attempts >= 3:
        indicators.append(f"Repeated failed login attempts ({user.failed_login_attempts})")
    if user.locked_until and user.locked_until > _utcnow():
        indicators.append("Account currently locked due to failed logins")
    cancelled = (
        db.query(FoodDonation)
        .filter(FoodDonation.donor_id == user.id, FoodDonation.status == "cancelled")
        .count()
    )
    if cancelled >= 3:
        indicators.append(f"Repeated donation cancellations ({cancelled})")
    if user.is_flagged:
        indicators.append(f"Flagged by admin: {user.flag_reason or 'under review'}")
    if not user.is_verified:
        indicators.append("Email address not yet verified")
    return indicators


@router.get("/users/summary", response_model=UserManagementSummary)
def get_user_management_summary(
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Return overview counts for Admin User Management."""
    total = db.query(User).filter(User.account_status != "deleted").count()
    active = db.query(User).filter(User.account_status == "active", User.is_active == True).count()  # noqa: E712
    suspended = db.query(User).filter(User.account_status == "suspended").count()
    pending_ver = db.query(User).filter(User.is_verified == False, User.account_status != "deleted").count()  # noqa: E712
    verified_orgs = db.query(Organization).filter(Organization.verification_status == "approved").count()
    flagged = db.query(User).filter(User.is_flagged == True, User.account_status != "deleted").count()  # noqa: E712
    return UserManagementSummary(
        total_users=total,
        active_users=active,
        suspended_users=suspended,
        pending_verification_users=pending_ver,
        verified_organizations=verified_orgs,
        flagged_users=flagged,
    )


@router.get("/users")
def list_users(
    search: str | None = Query(default=None, max_length=120),
    role: str | None = Query(default=None),
    is_verified: bool | None = Query(default=None),
    account_status: str | None = Query(default=None),
    is_flagged: bool | None = Query(default=None),
    limit: int = Query(default=100, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """List, search, and filter registered users (excluding sensitive password/TOTP fields)."""
    query = db.query(User)
    if search:
        pattern = f"%{search.strip()}%"
        query = query.filter(
            or_(User.full_name.ilike(pattern), User.email.ilike(pattern), User.phone.ilike(pattern))
        )
    if role:
        query = query.join(UserRole, UserRole.user_id == User.id).filter(UserRole.role == role).distinct()
    if is_verified is not None:
        query = query.filter(User.is_verified == is_verified)
    if account_status:
        query = query.filter(User.account_status == account_status)
    if is_flagged is not None:
        query = query.filter(User.is_flagged == is_flagged)

    users = query.order_by(User.created_at.desc()).offset(offset).limit(limit).all()
    return [
        {
            "id": u.id,
            "full_name": u.full_name,
            "email": u.email,
            "phone": _mask_phone(u.phone),
            "role": u.role,
            "roles": u.authorized_roles,
            "is_verified": u.is_verified,
            "is_active": u.is_active,
            "account_status": u.account_status,
            "is_flagged": u.is_flagged,
            "flag_reason": u.flag_reason,
            "suspended_reason": u.suspended_reason,
            "created_at": u.created_at,
        }
        for u in users
    ]


@router.get("/users/{user_id}")
def get_user_detail(
    user_id: int,
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Return full non-sensitive profile, org, activity counts, and suspicious indicators for a user."""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")

    org = db.query(Organization).filter(Organization.user_id == user.id).first()
    donation_count = db.query(FoodDonation).filter(FoodDonation.donor_id == user.id).count()
    request_count = (
        db.query(RecipientRequest).filter(RecipientRequest.recipient_org_id == org.id).count()
        if org
        else 0
    )
    delivery_count = db.query(Delivery).filter(Delivery.volunteer_id == user.id).count()

    return {
        "id": user.id,
        "full_name": user.full_name,
        "email": user.email,
        "phone": _mask_phone(user.phone),
        "role": user.role,
        "roles": user.authorized_roles,
        "is_verified": user.is_verified,
        "is_active": user.is_active,
        "account_status": user.account_status,
        "is_flagged": user.is_flagged,
        "flag_reason": user.flag_reason,
        "flagged_at": user.flagged_at,
        "suspended_reason": user.suspended_reason,
        "suspended_at": user.suspended_at,
        "deleted_at": user.deleted_at,
        "deletion_reason": user.deletion_reason,
        "failed_login_attempts": user.failed_login_attempts,
        "created_at": user.created_at,
        "organization": (
            {
                "id": org.id,
                "name": org.name,
                "org_type": org.org_type,
                "verification_status": org.verification_status,
            }
            if org
            else None
        ),
        "activity_counts": {
            "donations": donation_count,
            "requests": request_count,
            "deliveries": delivery_count,
        },
        "suspicious_indicators": _suspicious_indicators(db, user),
    }


@router.post("/users/{user_id}/flag")
@limiter.limit("20/minute")
def flag_user_account(
    request: Request,
    user_id: int,
    payload: UserModerationReasonRequest,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Flag a user account as suspicious for investigation without suspending it."""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.account_status == "deleted":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Cannot flag a deleted account")

    now = _utcnow()
    prev = user.account_status
    user.is_flagged = True
    user.flag_reason = payload.reason.strip()
    user.flagged_at = now

    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="user_flagged",
            target_table="users",
            target_id=user.id,
            details=f"prev_status={prev}; new_status={user.account_status}; reason={user.flag_reason}",
        )
    )
    db.commit()
    return {"user_id": user.id, "is_flagged": True, "flag_reason": user.flag_reason, "flagged_at": now}


@router.post("/users/{user_id}/suspend")
@limiter.limit("10/minute")
def suspend_user_account(
    request: Request,
    user_id: int,
    payload: UserModerationReasonRequest,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Temporarily suspend a user, revoke all refresh tokens, and preserve historical data."""
    if user_id == current_admin.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Administrators cannot suspend their own account",
        )
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.account_status == "deleted":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Account is already deleted")
    if "admin" in user.authorized_roles and _count_active_admins(db) <= 1:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot suspend the last active administrator",
        )

    now = _utcnow()
    prev = user.account_status
    user.is_active = False
    user.account_status = "suspended"
    user.suspended_reason = payload.reason.strip()
    user.suspended_at = now

    revoked = (
        db.query(RefreshToken)
        .filter(RefreshToken.user_id == user.id, RefreshToken.revoked == False)  # noqa: E712
        .update({"revoked": True})
    )
    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="user_suspended",
            target_table="users",
            target_id=user.id,
            details=f"prev_status={prev}; new_status=suspended; revoked_tokens={revoked}; reason={user.suspended_reason}",
        )
    )
    db.commit()
    return {"user_id": user.id, "account_status": "suspended", "revoked_tokens": revoked}


@router.post("/users/{user_id}/restore")
@limiter.limit("10/minute")
def restore_user_account(
    request: Request,
    user_id: int,
    payload: UserModerationReasonRequest,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Restore a suspended account with mandatory reason and audit record."""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.account_status == "deleted":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Permanently deleted accounts cannot be restored")

    prev = user.account_status
    user.is_active = True
    user.account_status = "active"
    user.suspended_reason = None
    user.suspended_at = None

    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="user_restored",
            target_table="users",
            target_id=user.id,
            details=f"prev_status={prev}; new_status=active; reason={payload.reason.strip()}",
        )
    )
    db.commit()
    return {"user_id": user.id, "account_status": "active", "is_active": True}


@router.post("/users/{user_id}/delete")
@limiter.limit("5/minute")
def permanently_delete_user_account(
    request: Request,
    user_id: int,
    payload: PermanentDeleteUserRequest,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """
    Soft-delete & anonymize PII while preserving donations, requests, deliveries,
    referential integrity, and append-only audit logs. Requires admin TOTP reauthentication.
    """
    if not payload.confirm:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Explicit confirmation is required for permanent deletion",
        )
    if user_id == current_admin.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Administrators cannot delete their own account",
        )

    # Mandatory admin TOTP reauthentication
    if not current_admin.is_totp_enabled or not current_admin.totp_secret:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin TOTP MFA must be enabled to perform permanent deletion",
        )
    if not pyotp.TOTP(current_admin.totp_secret).verify(payload.totp_code, valid_window=1):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid admin TOTP verification code",
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.account_status == "deleted":
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Account is already deleted")
    if "admin" in user.authorized_roles and _count_active_admins(db) <= 1:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot delete the last active administrator",
        )

    now = _utcnow()
    prev = user.account_status
    user.full_name = f"Deleted User #{user.id}"
    user.email = f"deleted-{user.id}-{int(now.timestamp())}@deleted.foodresq.local"
    user.phone = "0000000000"
    user.password_hash = hash_password(f"deleted-{user.id}-{now.isoformat()}")
    user.is_active = False
    user.is_verified = False
    user.is_totp_enabled = False
    user.totp_secret = None
    user.account_status = "deleted"
    user.deleted_at = now
    user.deletion_reason = payload.reason.strip()

    revoked = (
        db.query(RefreshToken)
        .filter(RefreshToken.user_id == user.id, RefreshToken.revoked == False)  # noqa: E712
        .update({"revoked": True})
    )
    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="user_permanently_deleted",
            target_table="users",
            target_id=user.id,
            details=f"prev_status={prev}; new_status=deleted; pii_anonymized=true; revoked_tokens={revoked}; reason={user.deletion_reason}",
        )
    )
    db.commit()
    return {"user_id": user.id, "account_status": "deleted", "pii_anonymized": True, "revoked_tokens": revoked}


@router.get("/audit-logs", response_model=list[AuditLogOut])
def get_admin_audit_logs(
    limit: int = Query(default=100, ge=1, le=500),
    _: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Return append-only administrative and security audit logs."""
    return (
        db.query(AuditLog)
        .order_by(AuditLog.created_at.desc())
        .limit(limit)
        .all()
    )


@router.patch("/users/{user_id}/status")
def toggle_user_active_status(
    user_id: int,
    is_active: bool,
    current_admin: User = Depends(require_role("admin")),
    db: Session = Depends(get_db),
):
    """Activate or deactivate a user account (prevents self-deactivation)."""
    if user_id == current_admin.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Administrators cannot deactivate their own account",
        )
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    user.is_active = is_active
    db.add(
        AuditLog(
            user_id=current_admin.id,
            action="user_status_updated",
            target_table="users",
            target_id=user.id,
            details=f"Set is_active={is_active} for user #{user.id}",
        )
    )
    db.commit()
    return {"id": user.id, "is_active": user.is_active}
