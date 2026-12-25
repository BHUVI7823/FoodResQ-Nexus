from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError
from sqlalchemy.orm import Session

from app.core.security import decode_token
from app.db.database import get_db
from app.models.user import User

ALLOWED_ROLES = ("donor", "recipient", "volunteer", "admin")

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/token")


def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> User:
    """Validate JWT access token and return the active, verified User from MySQL."""
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = decode_token(token)
        if payload.get("type") != "access":
            raise credentials_exception
        user_id_str = payload.get("sub")
        if user_id_str is None:
            raise credentials_exception
        user_id = int(user_id_str)
        token_role = payload.get("role")
        token_roles = payload.get("roles")
    except (JWTError, ValueError):
        raise credentials_exception

    user = db.query(User).filter(User.id == user_id).first()
    if user is None:
        raise credentials_exception
    if not user.is_active or getattr(user, "account_status", "active") != "active":
        detail = (
            "User account has been suspended"
            if getattr(user, "account_status", "active") == "suspended"
            else "User account is inactive"
        )
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=detail,
        )
    if not user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="User account is not verified",
        )

    authorized = user.authorized_roles
    if token_role is not None and token_role not in authorized:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Role authorization has changed; please sign in again",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if isinstance(token_roles, list) and set(token_roles) != set(authorized):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User roles have changed; please sign in again",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user.active_role = token_role if isinstance(token_role, str) else user.role
    return user


def require_role(*allowed_roles: str):
    """Dependency factory that enforces active-role RBAC validated against the database."""
    invalid = [r for r in allowed_roles if r not in ALLOWED_ROLES]
    if invalid:
        raise ValueError(f"Unsupported role(s): {invalid}")

    def role_checker(current_user: User = Depends(get_current_user)) -> User:
        active_role = getattr(current_user, "active_role", current_user.role)
        authorized = getattr(current_user, "authorized_roles", [current_user.role])
        if active_role not in authorized or active_role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Insufficient permissions for this action",
            )
        return current_user

    return role_checker
