import os

from fastapi import Depends, HTTPException, status

from .dependencies import get_current_user
from .models import User


def get_admin_user(user: User = Depends(get_current_user)) -> User:
    """Fail-closed admin allowlist configured by server operators.

    Set ADMIN_USER_IDS to comma-separated, already-created account IDs.
    There is intentionally no public admin registration or promotion endpoint.
    """
    raw_ids = os.getenv("ADMIN_USER_IDS", "")
    try:
        allowed_ids = {
            int(value.strip())
            for value in raw_ids.split(",")
            if value.strip()
        }
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Admin allowlist configuration is invalid.",
        )
    if not allowed_ids or user.id not in allowed_ids:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin access required.",
        )
    return user
