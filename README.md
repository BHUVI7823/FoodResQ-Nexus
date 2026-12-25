# ShareBite

### Share Food. Spread Hope.

ShareBite is an intelligent food waste prevention and redistribution platform built with **FastAPI**, **MySQL**, and **Flutter** (Web & Android). It connects restaurants, supermarkets, grocery stores, and other food donors with verified NGOs, homeless shelters, recipients, and volunteers through structured verification, ML demand forecasting, priority matching, delivery tracking, and strong security controls.

---

## Problem Statement & Objectives

Large quantities of safe surplus food are discarded daily while shelters, orphanages, and community kitchens face shortages. Existing informal coordination lacks verification, accountability, and real-time tracking.

**Objectives:**
- Provide a trustworthy, accessible public-service interface for Donors, Recipients, Volunteers, and Administrators.
- Verify participating organizations before enabling restricted donation/request operations.
- Automate fair priority-based matching and end-to-end delivery status tracking.
- Enforce strong authentication (Argon2, email OTP, mandatory Admin TOTP MFA, per-session role switching, and refresh-token rotation).
- Give administrators complete user moderation and audit oversight tools.

---

## Implemented Features

### Authentication & Multi-Role Security
- Argon2 password hashing (`passlib[argon2]`).
- Email OTP verification (6-digit CSPRNG, HMAC-SHA256 hashed, 10-minute expiry, 5-attempt limit, 60-second resend cooldown, old OTP invalidation).
- JWT access & refresh tokens with SHA-256 hashed refresh-token storage and rotation.
- **One Verified Account → Multiple Authorized Roles → Per-Session Active Role Switching** (`user_roles` table + `POST /auth/roles` + `POST /auth/switch-role`).
- Mandatory **TOTP MFA** for Admin login and switching to Admin.
- Account lockout after repeated failed login attempts and rate limiting (`slowapi`).
- Swagger UI OAuth2 password endpoint (`POST /auth/token`) alongside JSON login (`POST /auth/login`).
- Session restoration with automatic `POST /auth/refresh` fallback and friendly login error handling in Flutter.
- Interactive owner-only Admin provisioning script (`backend/create_admin.py` / `backend/scripts/provision_admin.py`).

### Role-Based Dashboards (Flutter Web & Android)
- **Public Website (Flutter Web):** Light Emerald public-service landing page with navigation, hero (`"Share Food. Spread Hope."` / `"Reducing Food Waste. Feeding Communities."`), About, How It Works, Services, Contact, and Footer.
- **Donor:** Donate Food, My Donations, Donation History, Track Distribution, Organization verification, Profile & Roles.
- **Recipient:** Request Food, Available Food, My Requests, Allocation Status, Organization verification, Profile & Roles.
- **Volunteer:** Available Pickups, Active Deliveries, Completed history, Profile & Roles.
- **Admin:** Platform Overview, **User Management**, Organization Verification, Deliveries monitoring, Analytics charts, Audit History, Settings.
- Light Mode default (`#07865C` Emerald / `#F7F9F8` Background / `#FFFFFF` Surface / `#E5F5ED` Soft Mint) with optional persisted Dark Mode and accent presets.
- 5-language text localization: **English, Tamil, Telugu, Kannada, Malayalam**.

### Admin User Management & Moderation
- Search and filter users by name, email, phone (masked in list view), role, verification status, account status, and flagged state.
- User detail view with organization info, activity counts, and suspicious activity indicators.
- Non-destructive moderation actions with mandatory reasons and append-only audit logs:
  - **Flag / Review** (`POST /admin/users/{user_id}/flag`)
  - **Suspend** (`POST /admin/users/{user_id}/suspend` — blocks login and revokes refresh tokens)
  - **Restore** (`POST /admin/users/{user_id}/restore`)
  - **Permanent Delete** (`POST /admin/users/{user_id}/delete` — requires Admin TOTP re-authentication + confirmation + reason; anonymizes PII while preserving donation/request/delivery/audit records)

### Core Redistribution & ML Modules
- Organization profile creation, document upload, and Admin verification workflow.
- Donation publishing, availability listing, cancellation, and priority matching (`POST /matching/run/{donation_id}`).
- Volunteer delivery task acceptance and status transitions (`assigned` → `in_transit` → `delivered`).
- Analytics summary endpoints and ML demand/surplus prediction pipelines & APIs.

---

## Technology Stack

| Layer | Technologies |
|---|---|
| **Backend** | Python, FastAPI, SQLAlchemy, Alembic, Pydantic, SlowAPI, Uvicorn |
| **Database** | MySQL (`PyMySQL`) |
| **Security** | Argon2 (`passlib`), JWT (`python-jose`), HMAC-SHA256 OTP, TOTP MFA (`pyotp`) |
| **Frontend** | Flutter (Web & Android), Provider, `http`, `flutter_secure_storage`, `shared_preferences`, `file_picker` |
| **Testing** | `pytest`, `flutter test`, `flutter analyze` |

---

## System Architecture

```text
Flutter Web / Android App
        │  HTTPS / REST (JSON + Bearer JWT)
        ▼
FastAPI Backend (backend/app)
  ├── /auth            (Register, OTP, Login, Refresh, Multi-Role, Switch Role, TOTP)
  ├── /organizations   (Org profile, documents, status)
  ├── /donations       (Create, list, cancel)
  ├── /matching        (Priority allocation)
  ├── /deliveries      (Volunteer pickup & delivery lifecycle)
  ├── /admin           (Org verification, User Management, Audit logs)
  ├── /analytics       (Real-time platform stats)
  └── /ml              (Demand & surplus predictions)
        │  SQLAlchemy ORM + Alembic Migrations
        ▼
MySQL Database (foodresq_nexus)
```

---

## Project Folder Structure

```text
Food ResQ-Nexus/
├── backend/
│   ├── alembic/                  # Database migrations
│   ├── app/
│   │   ├── core/                 # Config, security, dependencies, rate limiter
│   │   ├── db/                   # SQLAlchemy base & session setup
│   │   ├── models/               # User, UserRole, OTP, RefreshToken, Org, Redistribution
│   │   ├── routers/              # FastAPI route handlers
│   │   ├── schemas/              # Pydantic request/response schemas
│   │   ├── services/             # Email (SMTP) & business services
│   │   └── main.py               # FastAPI entry point & CORS
│   ├── scripts/                  # Interactive admin provisioning utility
│   ├── tests/                    # Backend pytest suite (41 tests)
│   ├── .env.example              # Safe environment variable template
│   ├── create_admin.py           # Admin provisioning launcher
│   └── requirements.txt
├── mobile_app/
│   ├── lib/
│   │   ├── core/                 # ApiClient & ThemeManager
│   │   ├── l10n/                 # 5-language localizations
│   │   ├── providers/            # Auth, Admin, Org, Settings providers
│   │   ├── screens/              # Landing, Auth, Role Dashboards, Admin User Management
│   │   ├── widgets/              # Reusable accessible & dashboard UI components
│   │   └── main.dart
│   ├── test/                     # Flutter widget & unit tests (18 tests)
│   └── pubspec.yaml
├── .gitignore
└── README.md
```

---

## Backend Installation & Startup

```powershell
cd backend
python -m venv venv
.\venv\Scripts\activate
pip install -r requirements.txt
```

### Database & Environment Configuration
1. Copy the safe template:
   ```powershell
   Copy-Item .env.example .env
   ```
2. Update `backend/.env` with your local MySQL credentials, a strong random `SECRET_KEY`, and your SMTP settings (**never commit `.env`**).
3. Apply Alembic migrations:
   ```powershell
   alembic upgrade head
   ```
4. Start the API server:
   ```powershell
   .\venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
   ```
5. Verify health: `http://127.0.0.1:8000/health`  
   Swagger UI: `http://127.0.0.1:8000/docs`

*(Optional)* Provision an Admin role on an existing verified user account:
```powershell
.\venv\Scripts\python.exe .\create_admin.py
```

---

## Flutter Web & Android Startup

```powershell
cd mobile_app
flutter pub get
```

- **Flutter Web:**
  ```powershell
  flutter run -d chrome
  # Production build:
  flutter build web --no-wasm-dry-run
  ```
- **Android:**
  ```powershell
  flutter run
  # Release APK:
  flutter build apk --release
  ```
> Note: On Android Emulator, `ApiClient` connects to `http://10.0.2.2:8000`. On Web/desktop, it connects to `http://127.0.0.1:8000`.

---

## Testing

```powershell
# Backend tests (41 passing)
cd backend
.\venv\Scripts\python.exe -m pytest -v

# Flutter analysis & tests (18 passing)
cd ..\mobile_app
flutter analyze
flutter test
```

---

## Current Implementation Status

### Implemented
- FastAPI backend with MySQL + Alembic migrations
- Argon2, OTP, JWT rotation, multi-role `user_roles`, per-session switching, and mandatory Admin TOTP MFA
- Light Emerald public-service redesign across Flutter Web and Android
- Service-oriented dashboards for Admin, Donor, Recipient, and Volunteer
- Admin User Management (overview, filters, detail view, flag, suspend, restore, TOTP-protected delete, audit logs)
- 5-language text localization (EN, TA, TE, KN, ML)
- Organization verification, donations, matching, deliveries, analytics, and ML APIs
- Automated backend tests (41 passed) and Flutter widget tests (18 passed)

### Planned / Future Enhancements
- Re-introducing an optional, non-intrusive Voice Assistant module in a future release
- Real-time map routing & live GPS tracking for volunteer deliveries
- Push notifications (FCM) for instant pickup and allocation alerts
- Production deployment with HTTPS, managed secrets, and automated CI/CD
- Live email OTP delivery with a verified production SMTP provider (e.g. 16-character Google App Password in local `.env`)
