from datetime import datetime
from sqlalchemy import Boolean, DateTime, Enum, Float, ForeignKey, Integer, String, Text, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class FoodDonation(Base):
    __tablename__ = "food_donations"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    donor_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    food_name: Mapped[str] = mapped_column(String(150), nullable=False)
    category: Mapped[str] = mapped_column(String(80), nullable=False)
    quantity_kg: Mapped[float] = mapped_column(Float, nullable=False)
    remaining_quantity_kg: Mapped[float] = mapped_column(Float, nullable=False)
    prepared_at: Mapped[datetime] = mapped_column(DateTime, nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime, nullable=False)
    storage_conditions: Mapped[str] = mapped_column(String(150), nullable=False)
    safety_checklist_passed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    is_safe_verified: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    status: Mapped[str] = mapped_column(
        Enum(
            "available",
            "partially_matched",
            "matched",
            "picked_up",
            "delivered",
            "expired",
            "cancelled",
            name="donation_status_enum",
        ),
        default="available",
        nullable=False,
    )
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), nullable=False)


class RecipientRequest(Base):
    __tablename__ = "recipient_requests"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    recipient_org_id: Mapped[int] = mapped_column(
        ForeignKey("organizations.id", ondelete="CASCADE"), nullable=False
    )
    requested_kg: Mapped[float] = mapped_column(Float, nullable=False)
    urgency_level: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[str] = mapped_column(
        Enum("open", "fulfilled", "cancelled", name="request_status_enum"),
        default="open",
        nullable=False,
    )
    created_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), nullable=False)


class DistributionMatch(Base):
    __tablename__ = "distribution_matches"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    donation_id: Mapped[int] = mapped_column(
        ForeignKey("food_donations.id", ondelete="CASCADE"), nullable=False
    )
    recipient_org_id: Mapped[int] = mapped_column(
        ForeignKey("organizations.id", ondelete="CASCADE"), nullable=False
    )
    allocated_kg: Mapped[float] = mapped_column(Float, nullable=False)
    priority_score: Mapped[float] = mapped_column(Float, nullable=False)
    status: Mapped[str] = mapped_column(
        Enum("pending", "accepted", "rejected", "completed", name="match_status_enum"),
        default="pending",
        nullable=False,
    )
    matched_at: Mapped[datetime] = mapped_column(DateTime, server_default=func.now(), nullable=False)
