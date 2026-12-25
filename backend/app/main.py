from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from slowapi import _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from sqlalchemy import text
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.limiter import limiter
from app.db.database import get_db
from app.routers import (
    admin,
    analytics,
    auth,
    deliveries,
    donations,
    matching,
    ml,
    notifications,
    organizations,
)

app = FastAPI(
    title=settings.APP_NAME,
    debug=settings.DEBUG,
    docs_url=None if settings.is_production else "/docs",
    redoc_url=None if settings.is_production else "/redoc",
    openapi_url=None if settings.is_production else "/openapi.json",
)
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins_list,
    allow_origin_regex=(
        None
        if settings.is_production or settings.CORS_ORIGINS.strip()
        else r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$"
    ),
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(organizations.router)
app.include_router(admin.router)
app.include_router(notifications.router)
app.include_router(ml.router)
app.include_router(donations.router)
app.include_router(matching.router)
app.include_router(deliveries.router)
app.include_router(analytics.router)


@app.get("/health")
def health_check(db: Session = Depends(get_db)):
    """Verify API and MySQL database connectivity."""
    try:
        db.execute(text("SELECT 1"))
        db_status = "connected"
    except Exception as exc:
        db_status = f"error: {exc}"
    return {
        "status": "ok",
        "app": settings.APP_NAME,
        "database": db_status,
    }
