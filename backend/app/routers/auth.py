from datetime import datetime, timedelta, timezone

import pyotp
from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import OAuth2PasswordRequestForm
from jose import JWTError
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.dependencies import get_current_user
from app.core.limiter import limiter
from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    generate_otp,
    hash_otp,
    hash_password,
    hash_token,
    verify_otp,
    verify_password,
)
from app.db.database import get_db
from app.models.user import OTPCode, RefreshToken, User, UserRole
from app.schemas.auth import (
    AddRoleRequest,
    ForgotPasswordRequest,
    LoginRequest,
    LogoutRequest,
    MessageResponse,
    RefreshRequest,
    RegisterRequest,
    RegisterResponse,
    ResendOTPRequest,
    ResetPasswordRequest,
    SwitchRoleRequest,
    TokenResponse,
    UserMeResponse,
    VerifyOTPRequest,
)
from app.services.email_service import EmailDeliveryError, send_otp_email

router = APIRouter(prefix="/auth", tags=["Authentication"])


def _utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


def _issue_otp(db: Session, user: User) -> str:
    """Invalidate unused OTPs for user, create a new hashed OTP, email it, and commit atomically."""
    db.query(OTPCode).filter(
        OTPCode.user_id == user.id, OTPCode.is_used == False  # noqa: E712
    ).update({"is_used": True})

    otp = generate_otp()
    now = _utcnow()
    otp_record = OTPCode(
        user_id=user.id,
        code_hash=hash_otp(otp),
        attempts=0,
        last_sent_at=now,
        expires_at=now + timedelta(minutes=settings.OTP_EXPIRE_MINUTES),
        is_used=False,
    )
    db.add(otp_record)
    db.flush()
    try:
        send_otp_email(user.email, otp)
    except EmailDeliveryError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        )
    db.commit()
    return otp


@router.post("/register", response_model=RegisterResponse, status_code=status.HTTP_201_CREATED)
@limiter.limit("5/minute")
def register(request: Request, payload: RegisterRequest, db: Session = Depends(get_db)):
    """Register a new donor, recipient, or volunteer and send an OTP."""
    existing = (
        db.query(User)
        .filter((User.email == payload.email) | (User.phone == payload.phone))
        .first()
    )
    if existing:
        if existing.is_verified:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account with this email or phone already exists",
            )
        if existing.email != payload.email:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This phone number is already registered with another account",
            )
        latest = (
            db.query(OTPCode)
            .filter(OTPCode.user_id == existing.id)
            .order_by(OTPCode.id.desc())
            .first()
        )
        if latest:
            elapsed = (_utcnow() - latest.last_sent_at).total_seconds()
            if elapsed < settings.OTP_RESEND_COOLDOWN_SECONDS:
                wait = int(settings.OTP_RESEND_COOLDOWN_SECONDS - elapsed)
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Account pending verification. Please wait {wait} seconds before requesting a new OTP.",
                )
        _issue_otp(db, existing)
        return RegisterResponse(
            message="Account is pending verification. A fresh OTP has been sent to your email.",
            email=existing.email,
            role=existing.role,
            roles=existing.authorized_roles,
        )

    selected_roles = payload.roles or ([payload.role] if payload.role else [])
    primary_role = selected_roles[0]
    user = User(
        full_name=payload.full_name,
        email=payload.email,
        phone=payload.phone,
        password_hash=hash_password(payload.password),
        role=primary_role,
        is_verified=False,
        is_active=True,
    )
    db.add(user)
    db.flush()
    for role_name in selected_roles:
        db.add(UserRole(user_id=user.id, role=role_name))
    db.flush()

    _issue_otp(db, user)
    return RegisterResponse(
        message="Registration successful. Please verify your email with the OTP sent.",
        email=user.email,
        role=user.role,
        roles=user.authorized_roles,
    )


@router.post("/verify-otp", response_model=MessageResponse)
@limiter.limit("10/minute")
def verify_otp_endpoint(
    request: Request, payload: VerifyOTPRequest, db: Session = Depends(get_db)
):
    """Verify a user's email using the latest active OTP."""
    user = db.query(User).filter(User.email == payload.email).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.is_verified:
        return MessageResponse(message="Account is already verified")

    otp_record = (
        db.query(OTPCode)
        .filter(OTPCode.user_id == user.id, OTPCode.is_used == False)  # noqa: E712
        .order_by(OTPCode.id.desc())
        .first()
    )
    if not otp_record:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No active OTP found. Please request a new one.",
        )

    if otp_record.expires_at < _utcnow():
        otp_record.is_used = True
        db.commit()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="OTP has expired")

    if otp_record.attempts >= settings.OTP_MAX_ATTEMPTS:
        otp_record.is_used = True
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Maximum OTP verification attempts exceeded",
        )

    if not verify_otp(payload.otp, otp_record.code_hash):
        otp_record.attempts += 1
        db.commit()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid OTP")

    otp_record.is_used = True
    user.is_verified = True
    db.commit()
    return MessageResponse(message="Email verified successfully")


@router.post("/resend-otp", response_model=MessageResponse)
@limiter.limit("3/minute")
def resend_otp(
    request: Request, payload: ResendOTPRequest, db: Session = Depends(get_db)
):
    """Resend a new OTP while enforcing cooldown."""
    user = db.query(User).filter(User.email == payload.email).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if user.is_verified:
        return MessageResponse(message="Account is already verified")

    latest = (
        db.query(OTPCode)
        .filter(OTPCode.user_id == user.id)
        .order_by(OTPCode.id.desc())
        .first()
    )
    if latest:
        elapsed = (_utcnow() - latest.last_sent_at).total_seconds()
        if elapsed < settings.OTP_RESEND_COOLDOWN_SECONDS:
            wait = int(settings.OTP_RESEND_COOLDOWN_SECONDS - elapsed)
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=f"Please wait {wait} seconds before requesting a new OTP",
            )

    _issue_otp(db, user)
    return MessageResponse(message="A new OTP has been sent to your email")


def _authenticate_user(
    db: Session,
    email: str,
    password: str,
    totp_code: str | None = None,
) -> TokenResponse:
    """Authenticate user, enforce lockout & admin 2FA, and issue JWT tokens."""
    user = db.query(User).filter(User.email == email).first()
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )

    now = _utcnow()
    if user.locked_until and user.locked_until > now:
        raise HTTPException(
            status_code=status.HTTP_423_LOCKED,
            detail="Account temporarily locked due to failed login attempts",
        )

    if not verify_password(password, user.password_hash):
        user.failed_login_attempts += 1
        if user.failed_login_attempts >= settings.MAX_LOGIN_ATTEMPTS:
            user.locked_until = now + timedelta(minutes=settings.LOGIN_LOCKOUT_MINUTES)
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
        )

    if not user.is_active or getattr(user, "account_status", "active") != "active":
        detail = (
            "Account has been suspended by an administrator"
            if getattr(user, "account_status", "active") == "suspended"
            else "Account is inactive"
        )
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail=detail
        )
    if not user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Please verify your email before logging in",
        )

    if "admin" in user.authorized_roles:
        if not user.is_totp_enabled or not user.totp_secret:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Admin MFA enrollment required before login",
            )
        if not totp_code:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Admin 2FA TOTP code required",
            )
        totp = pyotp.TOTP(user.totp_secret)
        if not totp.verify(totp_code, valid_window=1):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid 2FA TOTP code",
            )

    user.failed_login_attempts = 0
    user.locked_until = None

    authorized_roles = user.authorized_roles
    active_role = user.role if user.role in authorized_roles else authorized_roles[0]
    access_token = create_access_token(
        subject=user.id, role=active_role, roles=authorized_roles
    )
    refresh_token = create_refresh_token(
        subject=user.id, role=active_role, roles=authorized_roles
    )

    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=hash_token(refresh_token),
            expires_at=now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
            revoked=False,
        )
    )
    db.commit()

    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        role=active_role,
        roles=authorized_roles,
    )


@router.post("/login", response_model=TokenResponse)
@limiter.limit("10/minute")
def login(request: Request, payload: LoginRequest, db: Session = Depends(get_db)):
    """Authenticate user via JSON payload (Flutter/API clients) and issue JWT tokens."""
    return _authenticate_user(
        db=db,
        email=payload.email,
        password=payload.password,
        totp_code=payload.totp_code,
    )


@router.post("/token", response_model=TokenResponse)
@limiter.limit("10/minute")
def login_for_swagger_oauth2(
    request: Request,
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db),
):
    """OAuth2 password-flow token endpoint for Swagger UI Authorize."""
    return _authenticate_user(
        db=db,
        email=form_data.username,
        password=form_data.password,
    )


@router.post("/refresh", response_model=TokenResponse)
def refresh_tokens(payload: RefreshRequest, db: Session = Depends(get_db)):
    """Rotate refresh token and issue a new access/refresh token pair."""
    try:
        decoded = decode_token(payload.refresh_token)
        if decoded.get("type") != "refresh":
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token"
            )
        user_id = int(decoded["sub"])
        token_role = decoded.get("role")
        token_roles = decoded.get("roles")
    except (JWTError, ValueError, KeyError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid refresh token"
        )

    token_hash_val = hash_token(payload.refresh_token)
    stored = (
        db.query(RefreshToken)
        .filter(
            RefreshToken.token_hash == token_hash_val,
            RefreshToken.revoked == False,  # noqa: E712
        )
        .first()
    )
    if not stored or stored.expires_at < _utcnow():
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Refresh token expired or revoked",
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user or not user.is_active or getattr(user, "account_status", "active") != "active":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED, detail="User unavailable"
        )

    authorized_roles = user.authorized_roles
    if (isinstance(token_role, str) and token_role not in authorized_roles) or (
        isinstance(token_roles, list) and set(token_roles) != set(authorized_roles)
    ):
        stored.revoked = True
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Role authorization has changed; please sign in again",
        )

    stored.revoked = True
    active_role = token_role if isinstance(token_role, str) else user.role
    if active_role not in authorized_roles:
        active_role = authorized_roles[0]
    new_access = create_access_token(
        subject=user.id, role=active_role, roles=authorized_roles
    )
    new_refresh = create_refresh_token(
        subject=user.id, role=active_role, roles=authorized_roles
    )
    db.add(
        RefreshToken(
            user_id=user.id,
            token_hash=hash_token(new_refresh),
            expires_at=_utcnow() + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
            revoked=False,
        )
    )
    db.commit()

    return TokenResponse(
        access_token=new_access,
        refresh_token=new_refresh,
        role=active_role,
        roles=authorized_roles,
    )


@router.post("/logout", response_model=MessageResponse)
def logout(payload: LogoutRequest, db: Session = Depends(get_db)):
    """Revoke the provided refresh token."""
    token_hash_val = hash_token(payload.refresh_token)
    stored = (
        db.query(RefreshToken)
        .filter(RefreshToken.token_hash == token_hash_val)
        .first()
    )
    if stored:
        stored.revoked = True
        db.commit()
    return MessageResponse(message="Logged out successfully")


@router.get("/me", response_model=UserMeResponse)
def get_me(current_user: User = Depends(get_current_user)):
    """Return the authenticated user's profile with active and authorized roles."""
    return UserMeResponse(
        id=current_user.id,
        full_name=current_user.full_name,
        email=current_user.email,
        phone=current_user.phone,
        role=current_user.active_role,
        roles=current_user.authorized_roles,
        is_verified=current_user.is_verified,
        is_active=current_user.is_active,
    )


@router.post("/roles", response_model=TokenResponse)
def add_user_role(
    payload: AddRoleRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Grant an additional non-admin role to the authenticated verified user and rotate tokens."""
    if payload.role == "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin role cannot be self-assigned",
        )

    preserved_active_role = current_user.active_role
    existing_role = (
        db.query(UserRole)
        .filter(UserRole.user_id == current_user.id, UserRole.role == payload.role)
        .first()
    )
    if existing_role:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Role is already assigned to this account",
        )
    try:
        db.add(UserRole(user_id=current_user.id, role=payload.role))
        db.flush()
    except IntegrityError:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Role is already assigned to this account",
        )

    # Revoke prior refresh tokens so stale tokens cannot mint outdated role lists.
    db.query(RefreshToken).filter(
        RefreshToken.user_id == current_user.id,
        RefreshToken.revoked == False,  # noqa: E712
    ).update({"revoked": True})

    db.refresh(current_user)
    authorized_roles = current_user.authorized_roles
    active_role = preserved_active_role if preserved_active_role in authorized_roles else authorized_roles[0]
    now = _utcnow()
    new_access = create_access_token(
        subject=current_user.id, role=active_role, roles=authorized_roles
    )
    new_refresh = create_refresh_token(
        subject=current_user.id, role=active_role, roles=authorized_roles
    )
    db.add(
        RefreshToken(
            user_id=current_user.id,
            token_hash=hash_token(new_refresh),
            expires_at=now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
            revoked=False,
        )
    )
    db.commit()

    return TokenResponse(
        access_token=new_access,
        refresh_token=new_refresh,
        role=active_role,
        roles=authorized_roles,
    )


@router.post("/switch-role", response_model=TokenResponse)
def switch_user_role(
    payload: SwitchRoleRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Switch the current session's active role to another DB-authorized role without affecting other devices."""
    authorized_roles = current_user.authorized_roles
    if payload.role not in authorized_roles:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You are not authorized for the requested role",
        )

    if payload.role == "admin":
        if not current_user.is_totp_enabled or not current_user.totp_secret:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Admin MFA enrollment required before switching to Admin",
            )
        if not payload.totp_code:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Admin 2FA TOTP code required",
            )
        totp = pyotp.TOTP(current_user.totp_secret)
        if not totp.verify(payload.totp_code, valid_window=1):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid 2FA TOTP code",
            )

    # Rotate only the current session's refresh token if provided.
    if payload.refresh_token:
        token_hash_val = hash_token(payload.refresh_token)
        stored = (
            db.query(RefreshToken)
            .filter(
                RefreshToken.user_id == current_user.id,
                RefreshToken.token_hash == token_hash_val,
                RefreshToken.revoked == False,  # noqa: E712
            )
            .first()
        )
        if stored:
            stored.revoked = True

    now = _utcnow()
    new_access = create_access_token(
        subject=current_user.id, role=payload.role, roles=authorized_roles
    )
    new_refresh = create_refresh_token(
        subject=current_user.id, role=payload.role, roles=authorized_roles
    )
    db.add(
        RefreshToken(
            user_id=current_user.id,
            token_hash=hash_token(new_refresh),
            expires_at=now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS),
            revoked=False,
        )
    )
    db.commit()

    return TokenResponse(
        access_token=new_access,
        refresh_token=new_refresh,
        role=payload.role,
        roles=authorized_roles,
    )


@router.post("/logout-all", response_model=MessageResponse)
def logout_all_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Revoke all active refresh tokens for the authenticated user."""
    db.query(RefreshToken).filter(
        RefreshToken.user_id == current_user.id,
        RefreshToken.revoked == False,  # noqa: E712
    ).update({"revoked": True})
    db.commit()
    return MessageResponse(message="All sessions revoked successfully")


@router.post("/forgot-password", response_model=MessageResponse)
@limiter.limit("3/minute")
def forgot_password(
    request: Request,
    payload: ForgotPasswordRequest,
    db: Session = Depends(get_db),
):
    """Send a password reset OTP if the account exists (generic response)."""
    user = db.query(User).filter(User.email == payload.email).first()
    if user and user.is_active:
        _issue_otp(db, user)
    return MessageResponse(
        message="If an account with that email exists, a reset code has been sent."
    )


@router.post("/reset-password", response_model=MessageResponse)
@limiter.limit("5/minute")
def reset_password(
    request: Request,
    payload: ResetPasswordRequest,
    db: Session = Depends(get_db),
):
    """Verify reset OTP, update password hash, and revoke all existing sessions."""
    user = db.query(User).filter(User.email == payload.email).first()
    if not user:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid reset request")

    otp_record = (
        db.query(OTPCode)
        .filter(OTPCode.user_id == user.id, OTPCode.is_used == False)  # noqa: E712
        .order_by(OTPCode.id.desc())
        .first()
    )
    if not otp_record or otp_record.expires_at < _utcnow():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid or expired OTP")
    if otp_record.attempts >= settings.OTP_MAX_ATTEMPTS:
        otp_record.is_used = True
        db.commit()
        raise HTTPException(status_code=status.HTTP_429_TOO_MANY_REQUESTS, detail="Maximum OTP attempts exceeded")
    if not verify_otp(payload.otp, otp_record.code_hash):
        otp_record.attempts += 1
        db.commit()
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid OTP")

    otp_record.is_used = True
    user.password_hash = hash_password(payload.new_password)
    user.failed_login_attempts = 0
    user.locked_until = None
    db.query(RefreshToken).filter(
        RefreshToken.user_id == user.id,
        RefreshToken.revoked == False,  # noqa: E712
    ).update({"revoked": True})
    db.commit()
    return MessageResponse(message="Password reset successfully. Please sign in again.")
