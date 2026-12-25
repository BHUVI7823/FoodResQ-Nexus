import os
import uuid
from pathlib import Path

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.dependencies import require_role
from app.db.database import get_db
from app.models.organization import Organization, OrganizationDocument
from app.models.system import Notification
from app.models.user import User
from app.schemas.organization import (
    OrganizationCreate,
    OrganizationDocumentOut,
    OrganizationOut,
    OrganizationStatusOut,
    OrganizationUpdate,
)

router = APIRouter(prefix="/organizations", tags=["Organizations"])

ALLOWED_EXTENSIONS = {".pdf", ".jpg", ".jpeg", ".png"}
MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024  # 5 MB
UPLOAD_ROOT = Path(settings.UPLOAD_DIR)


def get_upload_root() -> Path:
    return Path(settings.UPLOAD_DIR)


def _has_valid_signature(ext: str, content: bytes) -> bool:
    if ext == ".pdf":
        return content.startswith(b"%PDF-")
    if ext in (".jpg", ".jpeg"):
        return content.startswith(b"\xff\xd8\xff")
    if ext == ".png":
        return content.startswith(b"\x89PNG\r\n\x1a\n")
    return False


@router.post("/me", response_model=OrganizationOut, status_code=status.HTTP_201_CREATED)
def create_my_organization(
    payload: OrganizationCreate,
    current_user: User = Depends(require_role("donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Create an organization profile for the authenticated donor or recipient."""
    existing = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Organization profile already exists for this user",
        )

    org = Organization(
        user_id=current_user.id,
        **payload.model_dump(),
        verification_status="not_submitted",
    )
    db.add(org)
    db.commit()
    db.refresh(org)
    return org


@router.get("/me", response_model=OrganizationOut)
def get_my_organization(
    current_user: User = Depends(require_role("donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Retrieve the authenticated user's organization profile."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Organization profile not found",
        )
    return org


@router.put("/me", response_model=OrganizationOut)
def update_my_organization(
    payload: OrganizationUpdate,
    current_user: User = Depends(require_role("donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Update the authenticated user's organization profile."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Organization profile not found",
        )

    updates = payload.model_dump(exclude_unset=True)
    for key, value in updates.items():
        setattr(org, key, value)

    if org.verification_status == "rejected":
        org.verification_status = "not_submitted"

    db.commit()
    db.refresh(org)
    return org


@router.post("/me/documents", response_model=OrganizationDocumentOut, status_code=status.HTTP_201_CREATED)
async def upload_organization_document(
    document_type: str = Form(..., min_length=2, max_length=100),
    file: UploadFile = File(...),
    current_user: User = Depends(require_role("donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Upload a verification document (PDF/JPG/PNG, max 5MB) to protected storage."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Create an organization profile before uploading documents",
        )

    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported file type. Allowed: PDF, JPG, JPEG, PNG",
        )

    content = await file.read()
    if len(content) == 0 or len(content) > MAX_FILE_SIZE_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="File size must be between 1 byte and 5 MB",
        )
    if not _has_valid_signature(ext, content):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="File content does not match its extension",
        )

    org_dir = UPLOAD_ROOT / str(org.id)
    org_dir.mkdir(parents=True, exist_ok=True)
    safe_name = f"{uuid.uuid4().hex}{ext}"
    dest_path = org_dir / safe_name
    dest_path.write_bytes(content)

    doc = OrganizationDocument(
        organization_id=org.id,
        document_type=document_type,
        file_path=str(dest_path),
        status="pending",
    )
    db.add(doc)

    if org.verification_status in ("not_submitted", "rejected"):
        org.verification_status = "pending"
        org.rejection_reason = None

    db.add(
        Notification(
            user_id=current_user.id,
            title="Verification Documents Submitted",
            message=f"Your document ({document_type}) has been submitted and is pending admin review.",
        )
    )

    db.commit()
    db.refresh(doc)
    return doc


@router.get("/me/status", response_model=OrganizationStatusOut)
def get_my_verification_status(
    current_user: User = Depends(require_role("donor", "recipient")),
    db: Session = Depends(get_db),
):
    """Return the current verification status and uploaded documents."""
    org = db.query(Organization).filter(Organization.user_id == current_user.id).first()
    if not org:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Organization profile not found",
        )
    return OrganizationStatusOut(
        verification_status=org.verification_status,
        verified_at=org.verified_at,
        rejection_reason=org.rejection_reason,
        documents_count=len(org.documents),
        documents=org.documents,
    )
