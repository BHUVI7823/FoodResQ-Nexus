from contextlib import contextmanager
import logging
import smtplib
from email.message import EmailMessage
from typing import Iterator

from app.core.config import settings

logger = logging.getLogger("foodresq.email")


class EmailDeliveryError(Exception):
    """Raised when an OTP email cannot be delivered."""


@contextmanager
def _open_smtp_connection() -> Iterator[smtplib.SMTP]:
    """Open and initialize an SMTP or SMTP_SSL connection based on port/TLS settings."""
    if settings.SMTP_PORT == 465:
        with smtplib.SMTP_SSL(settings.SMTP_HOST, settings.SMTP_PORT, timeout=15) as server:
            server.ehlo()
            yield server
        return

    with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=15) as server:
        server.ehlo()
        if settings.SMTP_USE_TLS:
            server.starttls()
            server.ehlo()
        yield server


def send_otp_email(to_email: str, otp: str) -> None:
    """
    Send a branded ShareBite 6-digit OTP verification email via SMTP.
    Never logs passwords or OTP codes.
    """
    if not settings.SMTP_HOST or not settings.SMTP_USERNAME or not settings.SMTP_PASSWORD:
        logger.error("SMTP credentials are not configured; cannot send OTP email.")
        raise EmailDeliveryError(
            "Email service is not configured. Please set SMTP_USERNAME and SMTP_PASSWORD."
        )

    sender = settings.SMTP_FROM_EMAIL or settings.SMTP_USERNAME
    msg = EmailMessage()
    msg["Subject"] = "ShareBite – Email Verification Code"
    msg["From"] = f"ShareBite <{sender}>"
    msg["To"] = to_email

    plain_body = (
        f"Welcome to ShareBite — Share Food. Spread Hope.\n\n"
        f"Your 6-digit email verification code is: {otp}\n\n"
        f"Enter this code in the ShareBite app to verify your account.\n"
        f"This code will expire in {settings.OTP_EXPIRE_MINUTES} minutes.\n\n"
        f"Security Warning: Never share this code with anyone. "
        f"ShareBite will never ask you for your verification code."
    )
    html_body = f"""
    <html>
      <body style="font-family: Arial, sans-serif; color: #202A26; padding: 20px;">
        <h2 style="color: #07865C; margin-bottom: 4px;">ShareBite</h2>
        <p style="color: #68756E; margin-top: 0; font-size: 13px;">Share Food. Spread Hope.</p>
        <p>Thank you for registering with <strong>ShareBite</strong>.</p>
        <p>Use the following 6-digit verification code to activate your account:</p>
        <div style="font-size: 28px; font-weight: bold; letter-spacing: 6px;
                    background: #E5F5ED; padding: 14px 20px; display: inline-block;
                    border-radius: 8px; color: #075B43; margin: 12px 0;">
          {otp}
        </div>
        <p>This code expires in <strong>{settings.OTP_EXPIRE_MINUTES} minutes</strong>.</p>
        <p style="color: #D94848; font-size: 13px;">
          <strong>Security Warning:</strong> Never share this code with anyone.
          ShareBite staff will never ask for your verification code.
        </p>
      </body>
    </html>
    """
    msg.set_content(plain_body)
    msg.add_alternative(html_body, subtype="html")

    try:
        with _open_smtp_connection() as server:
            try:
                server.login(settings.SMTP_USERNAME, settings.SMTP_PASSWORD)
                server.send_message(msg)
            except smtplib.SMTPServerDisconnected:
                with _open_smtp_connection() as retry_server:
                    retry_server.user = settings.SMTP_USERNAME
                    retry_server.password = settings.SMTP_PASSWORD
                    retry_server.auth("LOGIN", retry_server.auth_login, initial_response_ok=False)
                    retry_server.send_message(msg)
        logger.info("OTP verification email sent to %s", to_email)
    except smtplib.SMTPAuthenticationError as exc:
        logger.error("SMTP authentication failed when sending OTP email to %s", to_email)
        raise EmailDeliveryError(
            "SMTP authentication failed. Check SMTP_USERNAME and SMTP_PASSWORD "
            "(use a 16-character App Password for Gmail/Google Workspace)."
        ) from exc
    except (smtplib.SMTPException, OSError) as exc:
        logger.error("Failed to send OTP email to %s: %s", to_email, type(exc).__name__)
        raise EmailDeliveryError("Failed to deliver verification email via SMTP") from exc
