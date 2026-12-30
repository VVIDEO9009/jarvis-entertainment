"""Optional Firebase Cloud Messaging delivery for persisted in-app notifications.

Delivery is disabled unless both FCM_PROJECT_ID and FCM_SERVICE_ACCOUNT_JSON are
configured by the backend operator. Credentials must be supplied through the
runtime secret manager, never committed to the repository.
"""
from __future__ import annotations

import json
import os
from typing import Any

import httpx
from google.auth.transport.requests import Request
from google.oauth2 import service_account
from sqlalchemy.orm import Session

from .database import SessionLocal
from .models import Notification, PushDeviceToken

FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"


def _fcm_configuration() -> tuple[str, str] | None:
    raw_credentials = os.getenv("FCM_SERVICE_ACCOUNT_JSON")
    project_id = os.getenv("FCM_PROJECT_ID")
    if not raw_credentials or not project_id:
        return None
    try:
        info = json.loads(raw_credentials)
        # Fail closed when the runtime target and service-account project differ.
        # This prevents accidentally sending through credentials for another Firebase project.
        credential_project_id = info.get("project_id") if isinstance(info, dict) else None
        project_id = project_id.strip()
        if not project_id or credential_project_id != project_id:
            return None
        credentials = service_account.Credentials.from_service_account_info(
            info, scopes=[FCM_SCOPE]
        )
        credentials.refresh(Request())
        if not credentials.token:
            return None
        return project_id, credentials.token
    except (ValueError, TypeError, KeyError, AttributeError):
        return None
    except Exception:
        # A temporary OAuth/credential failure must not break in-app notifications.
        return None


def send_fcm_message(
    device_token: str,
    *,
    title: str,
    body: str,
    data: dict[str, str],
) -> str:
    """Return sent, disabled, invalid_token, or failed; never log device tokens."""
    config = _fcm_configuration()
    if config is None:
        return "disabled"
    project_id, access_token = config
    endpoint = (
        f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send"
    )
    payload: dict[str, Any] = {
        "message": {
            "token": device_token,
            "notification": {"title": title, "body": body},
            "data": data,
        }
    }
    try:
        response = httpx.post(
            endpoint,
            headers={"Authorization": f"Bearer {access_token}"},
            json=payload,
            timeout=8.0,
        )
    except httpx.HTTPError:
        return "failed"

    if 200 <= response.status_code < 300:
        return "sent"
    if response.status_code == 404:
        try:
            details = response.json().get("error", {}).get("details", [])
            if any(item.get("errorCode") == "UNREGISTERED" for item in details):
                return "invalid_token"
        except (ValueError, AttributeError, TypeError):
            pass
    return "failed"


def dispatch_notification(notification_id: int) -> None:
    """Send one persisted notification to its active devices after API commit."""
    db: Session = SessionLocal()
    try:
        notification = db.query(Notification).filter_by(id=notification_id).first()
        if notification is None:
            return
        devices = (
            db.query(PushDeviceToken)
            .filter_by(user_id=notification.user_id, is_active=True)
            .all()
        )
        data = {
            "notification_id": str(notification.id),
            "kind": notification.kind,
            "related_type": notification.related_type or "",
            "related_id": str(notification.related_id or ""),
        }
        for device in devices:
            result = send_fcm_message(
                device.token,
                title=notification.title,
                body=notification.body,
                data=data,
            )
            if result == "invalid_token":
                device.is_active = False
        db.commit()
    except Exception:
        db.rollback()
        # Push delivery is best-effort; the in-app notification remains persisted.
    finally:
        db.close()
