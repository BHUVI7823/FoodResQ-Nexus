from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.delivery import Delivery
from app.models.donation import DistributionMatch, FoodDonation
from app.models.organization import Organization
from app.models.system import Notification
from app.models.user import User
from app.schemas.donation import DeliveryOut, DeliveryStatusUpdate

router = APIRouter(prefix="/deliveries", tags=["Volunteer Deliveries"])


def _utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


@router.get("/available", response_model=list[DeliveryOut])
def list_available_deliveries(
    _: User = Depends(require_role("volunteer", "admin")),
    db: Session = Depends(get_db),
):
    """List unassigned pickup tasks available for volunteers."""
    return (
        db.query(Delivery)
        .filter(Delivery.volunteer_id.is_(None), Delivery.status == "assigned")
        .order_by(Delivery.created_at.desc())
        .all()
    )


@router.get("/me", response_model=list[DeliveryOut])
def list_my_deliveries(
    current_user: User = Depends(require_role("volunteer")),
    db: Session = Depends(get_db),
):
    """List deliveries accepted by the authenticated volunteer."""
    return (
        db.query(Delivery)
        .filter(Delivery.volunteer_id == current_user.id)
        .order_by(Delivery.created_at.desc())
        .all()
    )


@router.post("/{delivery_id}/accept", response_model=DeliveryOut)
def accept_delivery(
    delivery_id: int,
    current_user: User = Depends(require_role("volunteer")),
    db: Session = Depends(get_db),
):
    """Assign an available delivery task to the authenticated volunteer."""
    delivery = db.query(Delivery).filter(Delivery.id == delivery_id).first()
    if not delivery:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Delivery not found")
    if delivery.volunteer_id is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Delivery is already assigned to a volunteer",
        )
    delivery.volunteer_id = current_user.id
    db.commit()
    db.refresh(delivery)
    return delivery


@router.patch("/{delivery_id}/status", response_model=DeliveryOut)
def update_delivery_status(
    delivery_id: int,
    payload: DeliveryStatusUpdate,
    current_user: User = Depends(require_role("volunteer")),
    db: Session = Depends(get_db),
):
    """Update delivery status (in_transit -> delivered) and notify participants."""
    delivery = (
        db.query(Delivery)
        .filter(Delivery.id == delivery_id, Delivery.volunteer_id == current_user.id)
        .first()
    )
    if not delivery:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Delivery not found")

    now = _utcnow()
    delivery.status = payload.status
    if payload.proof_notes:
        delivery.proof_notes = payload.proof_notes

    match = db.query(DistributionMatch).filter(DistributionMatch.id == delivery.match_id).first()
    donation = db.query(FoodDonation).filter(FoodDonation.id == match.donation_id).first() if match else None
    rec_org = db.query(Organization).filter(Organization.id == match.recipient_org_id).first() if match else None

    if payload.status == "in_transit":
        delivery.pickup_time = now
        if donation:
            donation.status = "picked_up"
    elif payload.status == "delivered":
        delivery.delivery_time = now
        if match:
            match.status = "completed"
        if donation:
            donation.status = "delivered"
        if rec_org:
            db.add(
                Notification(
                    user_id=rec_org.user_id,
                    title="Food Delivered",
                    message=f"Your allocated food ({match.allocated_kg} kg) has been delivered.",
                )
            )
        if donation:
            db.add(
                Notification(
                    user_id=donation.donor_id,
                    title="Donation Delivered",
                    message=f"Your donation '{donation.food_name}' has been delivered.",
                )
            )

    db.commit()
    db.refresh(delivery)
    return delivery
