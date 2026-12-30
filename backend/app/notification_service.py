from .models import Notification


def create_notification(
    db,
    *,
    user_id: int,
    title: str,
    body: str,
    kind: str,
    related_type: str | None = None,
    related_id: int | None = None,
) -> Notification:
    """Add an in-app notification to the caller's current transaction."""
    notification = Notification(
        user_id=user_id,
        title=title[:120],
        body=body[:500],
        kind=kind[:40],
        related_type=related_type[:40] if related_type else None,
        related_id=related_id,
    )
    db.add(notification)
    return notification
