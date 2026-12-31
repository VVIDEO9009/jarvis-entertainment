"""Durable Firebase Cloud Messaging delivery with bounded retries.

The notification and its outbox row are committed together. Delivery is at-least-once:
successful device IDs are recorded before moving to the next device, so retries skip
devices already accepted by FCM. FCM credentials are optional and never logged.
"""
from __future__ import annotations

import json
import logging
import os
from datetime import datetime, timedelta, timezone
from typing import Any

import httpx
from google.auth.transport.requests import Request
from google.oauth2 import service_account
from sqlalchemy import or_
from sqlalchemy.orm import Session

from .database import SessionLocal
from .models import Notification, PushDeviceToken, PushNotificationOutbox

logger = logging.getLogger(__name__)

FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
MAX_ATTEMPTS = 8
LEASE_SECONDS = 120
BASE_RETRY_SECONDS = 30
MAX_RETRY_SECONDS = 6 * 60 * 60


class FCMAuthenticationError(Exception):
    """Temporary failure while obtaining an FCM OAuth access token."""


def _fcm_configuration() -> tuple[str, str] | None:
    raw_credentials = os.getenv("FCM_SERVICE_ACCOUNT_JSON")
    project_id = os.getenv("FCM_PROJECT_ID")
    if not raw_credentials or not project_id:
        return None
    try:
        info = json.loads(raw_credentials)
    except (ValueError, TypeError):
        return None
    credential_project_id = info.get("project_id") if isinstance(info, dict) else None
    project_id = project_id.strip()
    if not project_id or credential_project_id != project_id:
        return None
    try:
        credentials = service_account.Credentials.from_service_account_info(
            info, scopes=[FCM_SCOPE]
        )
    except (ValueError, TypeError, KeyError, AttributeError):
        return None
    try:
        credentials.refresh(Request())
    except Exception as exc:
        # OAuth/network failures are transient delivery failures, not disabled config.
        raise FCMAuthenticationError("fcm_oauth_refresh_failed") from exc
    if not credentials.token:
        raise FCMAuthenticationError("fcm_oauth_token_missing")
    return project_id, credentials.token


def send_fcm_message(
    device_token: str,
    *,
    title: str,
    body: str,
    data: dict[str, str],
    _config: tuple[str, str] | None = None,
) -> str:
    """Return sent, disabled, invalid_token, or failed; never log device tokens."""
    config = _config if _config is not None else _fcm_configuration()
    if config is None:
        return "disabled"
    project_id, access_token = config
    endpoint = f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send"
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


def _claim_outbox_item(db: Session, *, outbox_id: int | None = None):
    now = datetime.now(timezone.utc)
    expired_lease = now - timedelta(seconds=LEASE_SECONDS)
    query = db.query(PushNotificationOutbox).filter(
        or_(
            (
                (PushNotificationOutbox.status == "pending")
                & (PushNotificationOutbox.available_at <= now)
            ),
            (
                (PushNotificationOutbox.status == "processing")
                & (PushNotificationOutbox.locked_at <= expired_lease)
            ),
        )
    )
    if outbox_id is not None:
        query = query.filter(PushNotificationOutbox.id == outbox_id)
    item = query.order_by(PushNotificationOutbox.available_at, PushNotificationOutbox.id).with_for_update(
        skip_locked=True
    ).first()
    if item is None:
        return None
    item.status = "processing"
    item.locked_at = now
    item.attempts += 1
    item.updated_at = now
    db.commit()
    return item.id


def _schedule_outbox_retry(db: Session, item: PushNotificationOutbox, error_code: str) -> str:
    if item.attempts >= MAX_ATTEMPTS:
        item.status = "failed"
        item.last_error = "retry_limit_reached"
        item.locked_at = None
    else:
        delay = min(BASE_RETRY_SECONDS * (2 ** max(item.attempts - 1, 0)), MAX_RETRY_SECONDS)
        item.status = "pending"
        item.available_at = datetime.now(timezone.utc) + timedelta(seconds=delay)
        item.last_error = error_code
        item.locked_at = None
    item.updated_at = datetime.now(timezone.utc)
    db.commit()
    return "retry_scheduled" if item.status == "pending" else "failed"


def _deliver_claimed_item(db: Session, outbox_id: int) -> str:
    item = db.query(PushNotificationOutbox).filter_by(id=outbox_id).first()
    if item is None or item.status != "processing":
        return "missing"
    notification = db.query(Notification).filter_by(id=item.notification_id).first()
    if notification is None:
        item.status = "failed"
        item.last_error = "notification_missing"
        item.locked_at = None
        db.commit()
        return "failed"

    # Missing or mismatched static configuration is intentionally disabled.
    # Temporary OAuth failures are retried through the normal outbox backoff.
    try:
        fcm_config = _fcm_configuration()
    except FCMAuthenticationError:
        return _schedule_outbox_retry(db, item, "fcm_oauth_refresh_failed")
    if fcm_config is None:
        item.status = "disabled"
        item.locked_at = None
        item.last_error = "fcm_not_configured"
        db.commit()
        return "disabled"

    try:
        delivered_ids = set(json.loads(item.sent_device_ids or "[]"))
    except (TypeError, ValueError):
        delivered_ids = set()

    devices = (
        db.query(PushDeviceToken)
        .filter_by(user_id=notification.user_id, is_active=True)
        .order_by(PushDeviceToken.id)
        .all()
    )
    data = {
        "notification_id": str(notification.id),
        "kind": notification.kind,
        "related_type": notification.related_type or "",
        "related_id": str(notification.related_id or ""),
    }
    failed = False
    for device in devices:
        if device.id in delivered_ids:
            continue
        # Refresh the lease before each bounded network request so a large
        # device fan-out is not reclaimed by another worker mid-delivery.
        item.locked_at = datetime.now(timezone.utc)
        db.commit()
        result = send_fcm_message(
            device.token,
            title=notification.title,
            body=notification.body,
            data=data,
            _config=fcm_config,
        )
        if result in {"sent", "invalid_token"}:
            if result == "invalid_token":
                device.is_active = False
            delivered_ids.add(device.id)
            item.sent_device_ids = json.dumps(sorted(delivered_ids))
            item.updated_at = datetime.now(timezone.utc)
            db.commit()
        elif result == "disabled":
            item.status = "disabled"
            item.locked_at = None
            item.last_error = "fcm_not_configured"
            db.commit()
            return "disabled"
        else:
            failed = True
            break

    item = db.query(PushNotificationOutbox).filter_by(id=outbox_id).first()
    if not failed and not devices:
        item.status = "no_devices"
        item.last_error = None
        item.locked_at = None
        item.updated_at = datetime.now(timezone.utc)
        db.commit()
        return "no_devices"

    if not failed:
        item.status = "delivered"
        item.last_error = None
        item.locked_at = None
        item.updated_at = datetime.now(timezone.utc)
        db.commit()
        return "delivered"

    return _schedule_outbox_retry(db, item, "provider_delivery_failed")


def _fcm_static_configuration_available() -> bool:
    """Check static FCM configuration without refreshing OAuth credentials."""
    raw_credentials = os.getenv("FCM_SERVICE_ACCOUNT_JSON")
    project_id = (os.getenv("FCM_PROJECT_ID") or "").strip()
    if not raw_credentials or not project_id:
        return False
    try:
        info = json.loads(raw_credentials)
    except (ValueError, TypeError):
        return False
    return isinstance(info, dict) and info.get("project_id") == project_id


def _reactivate_disabled_outbox_items(db: Session) -> int:
    """Requeue items disabled only because FCM was not configured yet."""
    if not _fcm_static_configuration_available():
        return 0
    now = datetime.now(timezone.utc)
    count = (
        db.query(PushNotificationOutbox)
        .filter(
            PushNotificationOutbox.status == "disabled",
            PushNotificationOutbox.last_error == "fcm_not_configured",
        )
        .update(
            {
                PushNotificationOutbox.status: "pending",
                PushNotificationOutbox.available_at: now,
                PushNotificationOutbox.last_error: None,
                PushNotificationOutbox.updated_at: now,
            },
            synchronize_session=False,
        )
    )
    db.commit()
    return count

def process_outbox_batch(limit: int = 25) -> dict[str, int]:
    """Claim and process a bounded batch; safe to run in multiple worker processes."""
    counts = {"delivered": 0, "no_devices": 0, "disabled": 0, "retry_scheduled": 0, "failed": 0}
    bootstrap_db: Session = SessionLocal()
    try:
        _reactivate_disabled_outbox_items(bootstrap_db)
    finally:
        bootstrap_db.close()

    for _ in range(max(1, min(limit, 100))):
        db: Session = SessionLocal()
        try:
            outbox_id = _claim_outbox_item(db)
            if outbox_id is None:
                break
            result = _deliver_claimed_item(db, outbox_id)
            if result in counts:
                counts[result] += 1
        except Exception:
            db.rollback()
            # Keep the lease for crash recovery, but make operational failures visible.
            logger.exception("Push outbox item processing failed")
        finally:
            db.close()
    return counts


def dispatch_notification(notification_id: int) -> None:
    """Compatibility hook for API BackgroundTasks; durable worker remains source of truth."""
    db: Session = SessionLocal()
    try:
        item = db.query(PushNotificationOutbox).filter_by(
            notification_id=notification_id
        ).first()
        if item is None:
            return
        outbox_id = _claim_outbox_item(db, outbox_id=item.id)
        if outbox_id is not None:
            _deliver_claimed_item(db, outbox_id)
    except Exception:
        db.rollback()
        logger.exception("Immediate push dispatch failed; durable worker will retry")
    finally:
        db.close()
