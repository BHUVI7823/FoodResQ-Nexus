from fastapi import APIRouter, Depends
from sqlalchemy import func
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.delivery import Delivery
from app.models.donation import DistributionMatch, FoodDonation
from app.models.organization import Organization
from app.models.user import User

router = APIRouter(prefix="/analytics", tags=["Analytics"])


@router.get("/summary")
def get_analytics_summary(
    _: User = Depends(require_role("admin", "donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Return real database aggregates for food donations, redistribution, and users."""
    total_donated_kg = float(db.query(func.coalesce(func.sum(FoodDonation.quantity_kg), 0.0)).scalar() or 0.0)
    total_redistributed_kg = float(
        db.query(func.coalesce(func.sum(DistributionMatch.allocated_kg), 0.0))
        .filter(DistributionMatch.status == "completed")
        .scalar()
        or 0.0
    )
    active_donations = (
        db.query(FoodDonation)
        .filter(FoodDonation.status.in_(("available", "partially_matched", "matched")))
        .count()
    )
    completed_deliveries = db.query(Delivery).filter(Delivery.status == "delivered").count()
    total_users = db.query(User).count()
    total_donors = db.query(User).filter(User.role == "donor").count()
    total_recipients = db.query(User).filter(User.role == "recipient").count()
    total_volunteers = db.query(User).filter(User.role == "volunteer").count()
    pending_verifications = (
        db.query(Organization).filter(Organization.verification_status == "pending").count()
    )

    return {
        "total_donated_kg": round(total_donated_kg, 2),
        "total_redistributed_kg": round(total_redistributed_kg, 2),
        "active_donations": active_donations,
        "completed_deliveries": completed_deliveries,
        "total_users": total_users,
        "total_donors": total_donors,
        "total_recipients": total_recipients,
        "total_volunteers": total_volunteers,
        "pending_verifications": pending_verifications,
    }
