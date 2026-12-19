"""Endpoint REST untuk Woodcutting, Gathering, Fishing (Silverlake) & Mining (Ironpeak) (Tiket T-013)."""

from typing import Any
import uuid
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.models.account import Account
from app.services import resource_service, world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Resources & Gathering"])


class HarvestResourceRequest(BaseModel):
    region: str = Field(..., min_length=2, max_length=32)
    node_key: str = Field(..., min_length=1, max_length=64)
    resource_code: str = Field(..., min_length=1, max_length=64)


@router.post("/{world_id}/resources/harvest")
async def harvest_resource_endpoint(
    world_id: uuid.UUID,
    body: HarvestResourceRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> dict[str, Any]:
    character = await world_service.get_character(db, world_id, current_account)
    return await resource_service.harvest_resource_node(
        db=db,
        world_id=world_id,
        character=character,
        region=body.region,
        node_key=body.node_key,
        resource_code=body.resource_code,
    )
