from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.donation import FoodDonation
from app.models.organization import Organization
from app.models.user import User
from app.schemas.donation import DonationCreate, DonationOut

router = APIRouter(prefix="/donations", tags=["Food Donations"])


def _utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


@router.post("", response_model=DonationOut, status_code=status.HTTP_201_CREATED)
def create_donation(
    payload: DonationCreate,
    current_user: User = Depends(require_role("donor")),
    db: Session = Depends(get_db),
):
    """Create a food donation after verifying org approval and food safety."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org or org.verification_status != "approved":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Organization must be approved by an administrator before donating",
        )

    now = _utcnow()
    expires = payload.expires_at.replace(tzinfo=None)
    prepared = payload.prepared_at.replace(tzinfo=None)

    if expires <= now:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Expired food cannot be listed for donation",
        )
    if expires <= prepared:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Expiry time must be after preparation time",
        )
    if not payload.safety_checklist_passed:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Food safety checklist must be passed",
        )

    donation = FoodDonation(
        donor_id=current_user.id,
        food_name=payload.food_name,
        category=payload.category,
        quantity_kg=payload.quantity_kg,
        remaining_quantity_kg=payload.quantity_kg,
        prepared_at=prepared,
        expires_at=expires,
        storage_conditions=payload.storage_conditions,
        safety_checklist_passed=True,
        is_safe_verified=True,
        status="available",
    )
    db.add(donation)
    db.commit()
    db.refresh(donation)
    return donation


@router.get("/me", response_model=list[DonationOut])
def list_my_donations(
    current_user: User = Depends(require_role("donor")),
    db: Session = Depends(get_db),
):
    """List all donations created by the authenticated donor."""
    return (
        db.query(FoodDonation)
        .filter(FoodDonation.donor_id == current_user.id)
        .order_by(FoodDonation.created_at.desc())
        .all()
    )


@router.get("/available", response_model=list[DonationOut])
def list_available_donations(
    _: User = Depends(require_role("recipient", "admin")),
    db: Session = Depends(get_db),
):
    """List safe, non-expired donations with remaining quantity > 0."""
    now = _utcnow()
    return (
        db.query(FoodDonation)
        .filter(
            FoodDonation.is_safe_verified == True,  # noqa: E712
            FoodDonation.expires_at > now,
            FoodDonation.remaining_quantity_kg > 0,
            FoodDonation.status.in_(("available", "partially_matched")),
        )
        .order_by(FoodDonation.expires_at.asc())
        .all()
    )


@router.patch("/{donation_id}/cancel", response_model=DonationOut)
def cancel_donation(
    donation_id: int,
    current_user: User = Depends(require_role("donor")),
    db: Session = Depends(get_db),
):
    """Cancel own donation if it has not been picked up or delivered."""
    donation = (
        db.query(FoodDonation)
        .filter(FoodDonation.id == donation_id, FoodDonation.donor_id == current_user.id)
        .first()
    )
    if not donation:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Donation not found")
    if donation.status in ("picked_up", "delivered", "cancelled"):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Cannot cancel donation in '{donation.status}' status",
        )
    donation.status = "cancelled"
    db.commit()
    db.refresh(donation)
    return donation
