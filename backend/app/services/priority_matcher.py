from datetime import datetime, timezone
import math

from sqlalchemy.orm import Session

from app.models.delivery import Delivery
from app.models.donation import DistributionMatch, FoodDonation, RecipientRequest
from app.models.organization import Organization
from app.models.system import AuditLog, Notification


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def run_priority_matching(db: Session, donation: FoodDonation, actor_user_id: int) -> list[DistributionMatch]:
    """
    Match a safe, non-expired donation to approved recipient organizations.
    Prioritizes verified homeless shelters and shelterless-focused organizations,
    supports partial allocation, and never exceeds remaining_quantity_kg.
    """
    now = datetime.now(timezone.utc).replace(tzinfo=None)
    if not donation.is_safe_verified or donation.expires_at <= now:
        raise ValueError("Cannot match expired or unsafe food")
    if donation.remaining_quantity_kg <= 0:
        raise ValueError("No remaining quantity to allocate")

    donor_org = db.query(Organization).filter(Organization.user_id == donation.donor_id).first()
    donor_lat = donor_org.latitude if donor_org else 0.0
    donor_lon = donor_org.longitude if donor_org else 0.0

    open_requests = (
        db.query(RecipientRequest, Organization)
        .join(Organization, RecipientRequest.recipient_org_id == Organization.id)
        .filter(
            RecipientRequest.status == "open",
            Organization.verification_status == "approved",
        )
        .all()
    )

    scored: list[tuple[float, RecipientRequest, Organization]] = []
    for req, org in open_requests:
        dist_km = _haversine_km(donor_lat, donor_lon, org.latitude, org.longitude)
        score = (
            (50.0 if org.is_shelterless_focus else 0.0)
            + (req.urgency_level * 10.0)
            + min(org.people_served / 50.0, 10.0)
            + min(org.collection_capacity_kg / 20.0, 5.0)
            - (dist_km * 0.5)
        )
        scored.append((round(score, 2), req, org))

    scored.sort(key=lambda item: item[0], reverse=True)

    created_matches: list[DistributionMatch] = []
    for score, req, org in scored:
        if donation.remaining_quantity_kg <= 0:
            break
        cap = org.collection_capacity_kg if org.collection_capacity_kg > 0 else req.requested_kg
        alloc = round(min(donation.remaining_quantity_kg, req.requested_kg, cap), 2)
        if alloc <= 0:
            continue

        match = DistributionMatch(
            donation_id=donation.id,
            recipient_org_id=org.id,
            allocated_kg=alloc,
            priority_score=score,
            status="pending",
        )
        db.add(match)
        db.flush()

        db.add(Delivery(match_id=match.id, status="assigned"))
        db.add(
            Notification(
                user_id=org.user_id,
                title="Food Donation Matched",
                message=f"You have been allocated {alloc} kg of {donation.food_name}.",
            )
        )

        donation.remaining_quantity_kg = round(donation.remaining_quantity_kg - alloc, 2)
        if alloc >= req.requested_kg:
            req.status = "fulfilled"
        else:
            req.requested_kg = round(req.requested_kg - alloc, 2)

        created_matches.append(match)

    if created_matches:
        donation.status = "matched" if donation.remaining_quantity_kg <= 0 else "partially_matched"
        db.add(
            AuditLog(
                user_id=actor_user_id,
                action="priority_matching_executed",
                target_table="food_donations",
                target_id=donation.id,
                details=f"Created {len(created_matches)} match(es) for donation #{donation.id}",
            )
        )
        db.commit()
        for m in created_matches:
            db.refresh(m)

    return created_matches
