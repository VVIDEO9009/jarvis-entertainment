from unittest.mock import Mock, patch

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app import push_delivery
from app.database import Base
from app.models import Notification, PushDeviceToken, User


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


def test_fcm_configuration_fails_closed_when_project_ids_do_not_match(monkeypatch):
    monkeypatch.setenv("FCM_PROJECT_ID", "production-project")
    monkeypatch.setenv(
        "FCM_SERVICE_ACCOUNT_JSON",
        '{"type":"service_account","project_id":"staging-project"}',
    )

    with patch.object(
        push_delivery.service_account.Credentials,
        "from_service_account_info",
    ) as create_credentials:
        assert push_delivery._fcm_configuration() is None

    create_credentials.assert_not_called()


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
