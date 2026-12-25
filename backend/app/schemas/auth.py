from typing import Literal

from pydantic import BaseModel, EmailStr, Field, model_validator

SelfServiceRole = Literal["donor", "recipient", "volunteer"]
AnyRole = Literal["donor", "recipient", "volunteer", "admin"]


class RegisterRequest(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=120)
    email: EmailStr
    phone: str = Field(..., min_length=7, max_length=20)
    password: str = Field(..., min_length=8, max_length=128)
    role: SelfServiceRole | None = None
    roles: list[SelfServiceRole] | None = None

    @model_validator(mode="after")
    def validate_roles(self) -> "RegisterRequest":
        resolved: list[SelfServiceRole] = []
        if self.roles:
            for r in self.roles:
                if r not in resolved:
                    resolved.append(r)
        elif self.role is not None:
            resolved.append(self.role)
        else:
            raise ValueError("At least one role must be selected")
        self.role = resolved[0]
        self.roles = resolved
        return self


class RegisterResponse(BaseModel):
    message: str
    email: EmailStr
    role: str
    roles: list[str] = []


class VerifyOTPRequest(BaseModel):
    email: EmailStr
    otp: str = Field(..., min_length=6, max_length=6)


class ResendOTPRequest(BaseModel):
    email: EmailStr


class LoginRequest(BaseModel):
    email: EmailStr
    password: str
    totp_code: str | None = Field(default=None, min_length=6, max_length=6)


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    role: str
    roles: list[str] = []


class AddRoleRequest(BaseModel):
    role: SelfServiceRole


class SwitchRoleRequest(BaseModel):
    role: AnyRole
    refresh_token: str | None = None
    totp_code: str | None = Field(default=None, min_length=6, max_length=6)


class RefreshRequest(BaseModel):
    refresh_token: str


class LogoutRequest(BaseModel):
    refresh_token: str


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str = Field(..., min_length=6, max_length=6)
    new_password: str = Field(..., min_length=8, max_length=128)


class MessageResponse(BaseModel):
    message: str


class UserMeResponse(BaseModel):
    id: int
    full_name: str
    email: EmailStr
    phone: str
    role: str
    roles: list[str] = []
    is_verified: bool
    is_active: bool

    model_config = {"from_attributes": True}
