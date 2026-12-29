from fastapi import BackgroundTasks

from .models import Notification
from .push_delivery import dispatch_notification


def create_notification(
    db,
    *,
    user_id: int,
    title: str,
    body: str,
    kind: str,
    related_type: str | None = None,
    related_id: int | None = None,
    background_tasks: BackgroundTasks | None = None,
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
    if background_tasks is not None:
        # Flush assigns the ID; FastAPI runs the task after the route commits.
        db.flush()
        background_tasks.add_task(dispatch_notification, notification.id)
    return notification
