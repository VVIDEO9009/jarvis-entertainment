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


def _outbox_test_db():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    testing_session = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = testing_session()
    user = User(
        full_name="Outbox Recipient",
        email="outbox-recipient@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(user)
    db.commit()
    notification = Notification(
        user_id=user.id,
        title="Casting update",
        body="A casting update is available.",
        kind="casting_completed",
    )
    db.add(notification)
    db.commit()
    db.refresh(notification)
    return engine, testing_session, notification.id


def test_notification_and_outbox_are_created_in_same_transaction():
    engine = create_engine(
        "sqlite://",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    TestingSession = sessionmaker(bind=engine, autoflush=False, autocommit=False)
    Base.metadata.create_all(bind=engine)
    db = TestingSession()
    user = User(
        full_name="Rollback Recipient",
        email="rollback-recipient@example.test",
        password_hash="test-hash",
        role="artist",
        is_active=True,
    )
    db.add(user)
    db.commit()
    notification = Notification(
        user_id=user.id,
        title="Casting update",
        body="This transaction will roll back.",
        kind="casting_completed",
    )
    db.add(notification)
    db.flush()
    from app.models import PushNotificationOutbox
    assert db.query(PushNotificationOutbox).filter_by(notification_id=notification.id).count() == 1
    db.rollback()
    assert db.query(Notification).filter_by(title="Casting update").count() == 0
    assert db.query(PushNotificationOutbox).count() == 0
    db.close()
    Base.metadata.drop_all(bind=engine)
    engine.dispose()


def test_failed_delivery_is_scheduled_for_bounded_retry():
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox
    db = TestingSession()
    user_id = db.query(Notification).filter_by(id=notification_id).one().user_id
    device = PushDeviceToken(
        user_id=user_id,
        token="retry-device-token-placeholder",
        platform="android",
        is_active=True,
    )
    db.add(device)
    db.commit()
    db.close()

    response = Mock(status_code=503)
    with patch.object(push_delivery, "SessionLocal", TestingSession):
        with patch.object(
            push_delivery, "_fcm_configuration",
            return_value=("demo-project", "oauth-token"),
        ):
            with patch.object(push_delivery.httpx, "post", return_value=response):
                push_delivery.dispatch_notification(notification_id)

    verify = TestingSession()
    try:
        outbox = verify.query(PushNotificationOutbox).filter_by(
            notification_id=notification_id
        ).one()
        assert outbox.status == "pending"
        assert outbox.attempts == 1
        assert outbox.available_at is not None
        assert outbox.last_error == "provider_delivery_failed"
    finally:
        verify.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_successful_device_is_recorded_and_outbox_completes():
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox
    db = TestingSession()
    user_id = db.query(Notification).filter_by(id=notification_id).one().user_id
    device = PushDeviceToken(
        user_id=user_id,
        token="successful-device-token-placeholder",
        platform="ios",
        is_active=True,
    )
    db.add(device)
    db.commit()
    device_id = device.id
    db.close()

    response = Mock(status_code=200)
    with patch.object(push_delivery, "SessionLocal", TestingSession):
        with patch.object(
            push_delivery, "_fcm_configuration",
            return_value=("demo-project", "oauth-token"),
        ):
            with patch.object(push_delivery.httpx, "post", return_value=response):
                push_delivery.dispatch_notification(notification_id)

    verify = TestingSession()
    try:
        outbox = verify.query(PushNotificationOutbox).filter_by(
            notification_id=notification_id
        ).one()
        assert outbox.status == "delivered"
        assert device_id in __import__("json").loads(outbox.sent_device_ids)
    finally:
        verify.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_fcm_oauth_refresh_failure_is_retried_not_disabled():
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox

    db = TestingSession()
    user_id = db.query(Notification).filter_by(id=notification_id).one().user_id
    db.add(PushDeviceToken(
        user_id=user_id,
        token="oauth-retry-device-placeholder",
        platform="android",
        is_active=True,
    ))
    db.commit()
    db.close()

    with patch.object(
        push_delivery.service_account.Credentials,
        "from_service_account_info",
    ) as create_credentials:
        credentials = Mock()
        credentials.refresh.side_effect = RuntimeError("temporary oauth endpoint failure")
        credentials.token = None
        create_credentials.return_value = credentials
        with patch.dict("os.environ", {
            "FCM_PROJECT_ID": "demo-project",
            "FCM_SERVICE_ACCOUNT_JSON": '{"type":"service_account","project_id":"demo-project"}',
        }):
            with patch.object(push_delivery, "SessionLocal", TestingSession):
                push_delivery.dispatch_notification(notification_id)

    verify = TestingSession()
    try:
        outbox = verify.query(PushNotificationOutbox).filter_by(
            notification_id=notification_id
        ).one()
        assert outbox.status == "pending"
        assert outbox.attempts == 1
        assert outbox.last_error == "fcm_oauth_refresh_failed"
        assert outbox.available_at is not None
    finally:
        verify.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_notification_with_no_active_devices_is_marked_no_devices():
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox

    with patch.object(push_delivery, "_fcm_configuration", return_value=("demo-project", "oauth-token")):
        with patch.object(push_delivery, "SessionLocal", TestingSession):
            push_delivery.dispatch_notification(notification_id)

    verify = TestingSession()
    try:
        outbox = verify.query(PushNotificationOutbox).filter_by(
            notification_id=notification_id
        ).one()
        assert outbox.status == "no_devices"
        assert outbox.last_error is None
    finally:
        verify.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()


def test_disabled_outbox_items_are_reactivated_after_fcm_is_configured():
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox
    db = TestingSession()
    outbox = db.query(PushNotificationOutbox).filter_by(notification_id=notification_id).one()
    outbox.status = "disabled"
    outbox.last_error = "fcm_not_configured"
    db.commit()
    db.close()
    with patch.dict("os.environ", {
        "FCM_PROJECT_ID": "demo-project",
        "FCM_SERVICE_ACCOUNT_JSON": '{"type":"service_account","project_id":"demo-project"}',
    }):
        verify = TestingSession()
        try:
            assert push_delivery._reactivate_disabled_outbox_items(verify) == 1
            outbox = verify.query(PushNotificationOutbox).filter_by(notification_id=notification_id).one()
            assert outbox.status == "pending"
            assert outbox.last_error is None
        finally:
            verify.close()
            Base.metadata.drop_all(bind=engine)
            engine.dispose()


def test_disabled_outbox_items_stay_disabled_without_fcm_configuration(monkeypatch):
    engine, TestingSession, notification_id = _outbox_test_db()
    from app.models import PushNotificationOutbox
    monkeypatch.delenv("FCM_PROJECT_ID", raising=False)
    monkeypatch.delenv("FCM_SERVICE_ACCOUNT_JSON", raising=False)
    db = TestingSession()
    outbox = db.query(PushNotificationOutbox).filter_by(notification_id=notification_id).one()
    outbox.status = "disabled"
    outbox.last_error = "fcm_not_configured"
    db.commit()
    try:
        assert push_delivery._reactivate_disabled_outbox_items(db) == 0
        db.refresh(outbox)
        assert outbox.status == "disabled"
    finally:
        db.close()
        Base.metadata.drop_all(bind=engine)
        engine.dispose()
