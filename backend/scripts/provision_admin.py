"""
Interactive, owner-authorized server-side script to grant the 'admin' role
to an existing verified, active FoodResQ Nexus account with mandatory TOTP MFA.

Usage (from backend/):
    .\\venv\\Scripts\\python.exe -m scripts.provision_admin
"""

import json
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Callable

import pyotp
from sqlalchemy import inspect, text
from sqlalchemy.orm import Session

from app.db.database import SessionLocal, engine
from app.models.system import AuditLog
from app.models.user import RefreshToken, User, UserRole


def backup_database(backup_dir: Path, db_engine=engine) -> tuple[Path, dict[str, int]]:
    """Dump all tables to a timestamped JSON backup and verify readability."""
    backup_dir.mkdir(parents=True, exist_ok=True)
    ts = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup_path = backup_dir / f"foodresq_backup_{ts}.json"

    snapshot: dict[str, list[dict]] = {}
    counts: dict[str, int] = {}
    with db_engine.connect() as conn:
        for table in inspect(db_engine).get_table_names():
            rows = conn.execute(text(f"SELECT * FROM `{table}`")).mappings().all()
            snapshot[table] = [dict(r) for r in rows]
            counts[table] = len(rows)

    backup_path.write_text(json.dumps(snapshot, default=str, indent=2), encoding="utf-8")
    # Verify backup exists and is readable JSON
    loaded = json.loads(backup_path.read_text(encoding="utf-8"))
    if set(loaded.keys()) != set(counts.keys()):
        raise RuntimeError("Backup verification failed: table mismatch")
    return backup_path, counts


def _mask_phone(phone: str) -> str:
    if len(phone) <= 4:
        return "****"
    return "*" * (len(phone) - 4) + phone[-4:]


def run_provisioning(
    db: Session,
    backup_dir: Path,
    db_engine=engine,
    input_fn: Callable[[str], str] = input,
    print_fn: Callable[..., None] = print,
) -> bool:
    """Interactive admin provisioning workflow. Returns True if admin was granted."""
    email = input_fn("Enter your existing registered email address: ").strip()
    if not email:
        print_fn("Aborted: email cannot be empty.")
        return False

    user = db.query(User).filter(User.email == email).first()
    if not user:
        print_fn("Aborted: no account found with that email.")
        return False
    if not user.is_verified:
        print_fn("Aborted: account email is not verified.")
        return False
    if not user.is_active:
        print_fn("Aborted: account is inactive.")
        return False

    print_fn("\n--- Verified Account Details ---")
    print_fn(f"User ID         : {user.id}")
    print_fn(f"Full Name       : {user.full_name}")
    print_fn(f"Email           : {user.email}")
    print_fn(f"Phone           : {_mask_phone(user.phone)}")
    print_fn(f"Primary Role    : {user.role}")
    print_fn(f"Authorized Roles: {user.authorized_roles}")
    print_fn(f"Verified        : {user.is_verified}")
    print_fn(f"Active          : {user.is_active}")
    print_fn(f"TOTP Enabled    : {user.is_totp_enabled}")
    print_fn("--------------------------------\n")

    confirm = input_fn("Confirm granting ADMIN role to this account? (yes/no): ").strip().lower()
    if confirm != "yes":
        print_fn("Aborted by operator. No database changes were made.")
        return False

    # Step 2: Mandatory backup before any modification
    backup_path, before_counts = backup_database(backup_dir, db_engine=db_engine)
    print_fn(f"Database backup created and verified: {backup_path}")
    print_fn(
        f"Before counts -> users: {before_counts.get('users', 0)}, "
        f"user_roles: {before_counts.get('user_roles', 0)}, "
        f"audit_logs: {before_counts.get('audit_logs', 0)}"
    )

    # Step 3 & 4: Transactional admin role grant + mandatory TOTP MFA + AuditLog + session revocation
    try:
        if not user.is_totp_enabled or not user.totp_secret:
            secret = pyotp.random_base32()
            uri = pyotp.TOTP(secret).provisioning_uri(
                name=user.email, issuer_name="FoodResQ Nexus"
            )
            print_fn("\n--- TOTP MFA Enrollment ---")
            print_fn("Scan or enter this URI in Google/Microsoft Authenticator (do not share or log):")
            print_fn(uri)
            print_fn(f"Manual setup key: {secret}")
            print_fn("---------------------------\n")
        else:
            secret = user.totp_secret
            print_fn("\nAccount already has TOTP MFA enrolled. Please verify a current 6-digit code.")

        totp = pyotp.TOTP(secret)
        verified_mfa = False
        for attempt in range(1, 4):
            code = input_fn(f"Enter 6-digit authenticator code (attempt {attempt}/3): ").strip()
            if totp.verify(code, valid_window=1):
                verified_mfa = True
                break
            print_fn("Invalid TOTP code.")

        if not verified_mfa:
            db.rollback()
            print_fn("Aborted: TOTP MFA verification failed. No database changes were made.")
            return False

        user.totp_secret = secret
        user.is_totp_enabled = True

        existing_admin = (
            db.query(UserRole)
            .filter(UserRole.user_id == user.id, UserRole.role == "admin")
            .first()
        )
        if not existing_admin:
            db.add(UserRole(user_id=user.id, role="admin"))

        # Revoke existing active refresh tokens so prior sessions must re-authenticate with MFA
        revoked_count = (
            db.query(RefreshToken)
            .filter(RefreshToken.user_id == user.id, RefreshToken.revoked == False)  # noqa: E712
            .update({"revoked": True})
        )

        db.add(
            AuditLog(
                user_id=user.id,
                action="grant_admin_role",
                target_table="user_roles",
                target_id=user.id,
                details=f"Owner-authorized admin role granted with TOTP MFA; revoked_sessions={revoked_count}",
            )
        )
        db.commit()
        db.refresh(user)
    except Exception:
        db.rollback()
        raise

    print_fn("\nAdmin provisioning succeeded.")
    print_fn(f"Preserved User ID : {user.id}")
    print_fn(f"Preserved Primary : {user.role}")
    print_fn(f"Authorized Roles  : {user.authorized_roles}")
    print_fn(f"TOTP MFA Enabled  : {user.is_totp_enabled}")
    return True


def main() -> int:
    backup_dir = Path(__file__).resolve().parent.parent / "backups"
    db = SessionLocal()
    try:
        ok = run_provisioning(db=db, backup_dir=backup_dir, db_engine=engine)
        return 0 if ok else 1
    finally:
        db.close()


if __name__ == "__main__":
    sys.exit(main())
