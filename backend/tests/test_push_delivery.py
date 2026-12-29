from unittest.mock import Mock, patch

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import push_delivery
from app.database import Base
from app.models import Notification, PushDeviceToken, User
from app.notification_service import create_notification
from fastapi import BackgroundTasks


def test_fcm_delivery_is_disabled_without_runtime_credentials(monkeypatch):
    monkeypatch.delenv("FCM_PROJECT_ID", raising=False)
    monkeypatch.delenv("FCM_SERVICE_ACCOUNT_JSON", raising=False)

    result = push_delivery.send_fcm_message(
        "device-token-placeholder",
        title="Casting update",
        body="A casting update is available.",
        data={"kind": "casting_completed"},
    )

    assert result == "disabled"


def test_fcm_delivery_uses_http_v1_and_returns_sent():
    response = Mock(status_code=200)
    with patch.object(push_delivery, "_fcm_configuration", return_value=("demo-project", "oauth-token")):
        with patch.object(push_delivery.httpx, "post", return_value=response) as post:
            result = push_delivery.send_fcm_message(
                "device-token-placeholder",
                title="Casting update",
                body="A casting update is available.",
                data={"kind": "casting_completed"},
            )

    assert result == "sent"
    args, kwargs = post.call_args
    assert args[0] == "https://fcm.googleapis.com/v1/projects/demo-project/messages:send"
    assert kwargs["headers"]["Authorization"] == "Bearer oauth-token"
    assert kwargs["json"]["message"]["token"] == "device-token-placeholder"
    assert kwargs["timeout"] == 8.0


def test_unregistered_fcm_token_is_deactivated():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    user = User(
        full_name="Push Recipient",
        email="push-recipient@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    notification = Notification(
        user_id=user.id,
        title="Casting update",
        body="A casting update is available.",
        kind="casting_completed",
    )
    device = PushDeviceToken(
        user_id=user.id,
        token="device-token-placeholder",
        platform="android",
        is_active=True,
    )
    db.add_all([notification, device])
    db.commit()
    db.refresh(notification)
    db.refresh(device)
    notification_id = notification.id
    device_id = device.id
    db.close()

    response = Mock(status_code=404)
    response.json.return_value = {
        "error": {
            "details": [{"errorCode": "UNREGISTERED"}],
        }
    }
    with patch.object(push_delivery, "SessionLocal", TestingSession):
        with patch.object(push_delivery, "_fcm_configuration", return_value=("demo-project", "oauth-token")):
            with patch.object(push_delivery.httpx, "post", return_value=response):
                push_delivery.dispatch_notification(notification_id)

    verify = TestingSession()
    try:
        saved_device = verify.query(PushDeviceToken).filter_by(id=device_id).one()
        assert saved_device.is_active is False
    finally:
        verify.close()
        Base.metadata.drop_all(bind=engine)



def test_notification_service_schedules_push_only_when_background_tasks_are_provided():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    try:
        user = User(
            full_name="Background Push Recipient",
            email="background-push@example.test",
            password_hash="test-hash",
            role="artist",
            is_active=True,
        )
        db.add(user)
        db.commit()
        db.refresh(user)

        tasks = BackgroundTasks()
        notification = create_notification(
            db,
            user_id=user.id,
            title="New casting message",
            body="A message is waiting.",
            kind="message",
            background_tasks=tasks,
        )
        db.commit()

        assert notification.id is not None
        assert len(tasks.tasks) == 1
        assert tasks.tasks[0].args == (notification.id,)
        assert tasks.tasks[0].func is push_delivery.dispatch_notification

        # Legacy callers can continue to persist inbox items without scheduling push.
        no_push = create_notification(
            db,
            user_id=user.id,
            title="In-app only",
            body="This remains available in the inbox.",
            kind="system",
        )
        db.commit()
        assert no_push.id is not None
        assert len(tasks.tasks) == 1
    finally:
        db.close()
        Base.metadata.drop_all(bind=engine)
