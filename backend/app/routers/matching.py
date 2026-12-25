from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.orm import Session

from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.donation import DistributionMatch, FoodDonation, RecipientRequest
from app.models.organization import Organization
from app.models.user import User
from app.schemas.donation import (
    DistributionMatchOut,
    RecipientRequestCreate,
    RecipientRequestOut,
)
from app.services.priority_matcher import run_priority_matching

router = APIRouter(tags=["Recipient Requests & Priority Matching"])


@router.post("/recipient-requests", response_model=RecipientRequestOut, status_code=status.HTTP_201_CREATED)
def create_recipient_request(
    payload: RecipientRequestCreate,
    current_user: User = Depends(require_role("recipient")),
    db: Session = Depends(get_db),
):
    """Create a food request for an approved recipient organization."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org or org.verification_status != "approved":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Organization must be approved before requesting food",
        )

    req = RecipientRequest(
        recipient_org_id=org.id,
        requested_kg=payload.requested_kg,
        urgency_level=payload.urgency_level,
        notes=payload.notes,
        status="open",
    )
    db.add(req)
    db.commit()
    db.refresh(req)
    return req


@router.get("/recipient-requests/me", response_model=list[RecipientRequestOut])
def list_my_requests(
    current_user: User = Depends(require_role("recipient")),
    db: Session = Depends(get_db),
):
    """List all food requests for the authenticated recipient organization."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        return []
    return (
        db.query(RecipientRequest)
        .filter(RecipientRequest.recipient_org_id == org.id)
        .order_by(RecipientRequest.created_at.desc())
        .all()
    )


@router.get("/recipient-requests/allocations/me", response_model=list[DistributionMatchOut])
def list_my_allocations(
    current_user: User = Depends(require_role("recipient")),
    db: Session = Depends(get_db),
):
    """List food allocations matched to the authenticated recipient organization."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        return []
    return (
        db.query(DistributionMatch)
        .filter(DistributionMatch.recipient_org_id == org.id)
        .order_by(DistributionMatch.matched_at.desc())
        .all()
    )


@router.post("/matching/run/{donation_id}", response_model=list[DistributionMatchOut])
def trigger_priority_matching(
    donation_id: int,
    current_user: User = Depends(require_role("donor", "admin")),
    db: Session = Depends(get_db),
):
    """Run priority-based matching for an eligible food donation."""
    donation = db.query(FoodDonation).filter(FoodDonation.id == donation_id).first()
    if not donation:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Donation not found")
    if current_user.active_role == "donor" and donation.donor_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Not your donation")

    try:
        return run_priority_matching(db, donation, current_user.id)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc))
