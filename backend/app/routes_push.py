from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy.orm import Session

from .database import get_db
from .dependencies import get_current_user
from .models import PushDeviceToken, User

router = APIRouter(prefix="/api/v1/push", tags=["push notifications"])


class DeviceTokenRequest(BaseModel):
    token: str = Field(min_length=20, max_length=4096)
    platform: Literal["android", "ios"]


class DeviceTokenResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    registered: bool
    platform: Literal["android", "ios"]


@router.post("/devices", response_model=DeviceTokenResponse)
def register_device_token(
    payload: DeviceTokenRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    # A token identifies one installation. Re-registering it is idempotent and
    # transfers ownership to the account currently signed in on that device.
    device = db.query(PushDeviceToken).filter_by(token=payload.token).first()
    if device is None:
        device = PushDeviceToken(
            user_id=user.id,
            token=payload.token,
            platform=payload.platform,
            is_active=True,
        )
        db.add(device)
    else:
        device.user_id = user.id
        device.platform = payload.platform
        device.is_active = True
        device.updated_at = datetime.now(timezone.utc)
    db.commit()
    return {"registered": True, "platform": payload.platform}


@router.delete("/devices", response_model=DeviceTokenResponse)
def unregister_device_token(
    payload: DeviceTokenRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    device = db.query(PushDeviceToken).filter_by(
        user_id=user.id,
        token=payload.token,
    ).first()
    if device is not None and device.is_active:
        device.is_active = False
        device.updated_at = datetime.now(timezone.utc)
        db.commit()
    return {"registered": False, "platform": payload.platform}
