import httpx
import pytest
from pydantic import ValidationError

from app.core.config import Settings, settings
from app.services.email_service import BREVO_API_URL, EmailDeliveryError, send_otp_email


def test_email_provider_validation():
    s_brevo = Settings(_env_file=None, EMAIL_PROVIDER="BREVO")
    assert s_brevo.EMAIL_PROVIDER == "brevo"

    with pytest.raises(ValidationError):
        Settings(_env_file=None, EMAIL_PROVIDER="unknown_provider")


def test_brevo_email_delivery_success(monkeypatch):
    monkeypatch.setattr(settings, "EMAIL_PROVIDER", "brevo")
    monkeypatch.setattr(settings, "EMAIL_API_KEY", "xkeysib-test-placeholder")
    monkeypatch.setattr(settings, "EMAIL_FROM", "noreply@sharebite.example.com")

    captured = {}

    def fake_post(url, json=None, headers=None, timeout=None):
        captured["url"] = url
        captured["json"] = json
        captured["headers"] = headers
        captured["timeout"] = timeout
        return httpx.Response(status_code=201, json={"messageId": "<msg-123>"})

    monkeypatch.setattr("app.services.email_service.httpx.post", fake_post)

    send_otp_email("donor@example.com", "654321")

    assert captured["url"] == BREVO_API_URL
    assert captured["headers"]["api-key"] == "xkeysib-test-placeholder"
    assert captured["json"]["sender"]["email"] == "noreply@sharebite.example.com"
    assert captured["json"]["to"] == [{"email": "donor@example.com"}]
    assert "ShareBite" in captured["json"]["subject"]
    assert "654321" in captured["json"]["htmlContent"]
    assert "654321" in captured["json"]["textContent"]


def test_brevo_missing_credentials_raises_email_delivery_error(monkeypatch):
    monkeypatch.setattr(settings, "EMAIL_PROVIDER", "brevo")
    monkeypatch.setattr(settings, "EMAIL_API_KEY", "")
    monkeypatch.setattr(settings, "EMAIL_FROM", "")
    monkeypatch.setattr(settings, "SMTP_FROM_EMAIL", "")

    with pytest.raises(EmailDeliveryError, match="Brevo email service is not configured"):
        send_otp_email("donor@example.com", "123456")


def test_brevo_http_error_and_network_failure_hide_secrets(monkeypatch):
    secret_key = "xkeysib-super-secret-do-not-leak"
    monkeypatch.setattr(settings, "EMAIL_PROVIDER", "brevo")
    monkeypatch.setattr(settings, "EMAIL_API_KEY", secret_key)
    monkeypatch.setattr(settings, "EMAIL_FROM", "noreply@sharebite.example.com")

    def fake_http_error(*args, **kwargs):
        return httpx.Response(status_code=401, json={"message": "Unauthorized"})

    monkeypatch.setattr("app.services.email_service.httpx.post", fake_http_error)
    with pytest.raises(EmailDeliveryError, match="HTTP 401") as exc_info:
        send_otp_email("donor@example.com", "999888")
    assert secret_key not in str(exc_info.value)
    assert "999888" not in str(exc_info.value)

    def fake_network_error(*args, **kwargs):
        raise httpx.ConnectTimeout("timed out")

    monkeypatch.setattr("app.services.email_service.httpx.post", fake_network_error)
    with pytest.raises(EmailDeliveryError, match="Failed to deliver verification email via Brevo"):
        send_otp_email("donor@example.com", "999888")
