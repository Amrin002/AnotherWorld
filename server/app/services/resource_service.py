"""Layanan Woodcutting, Gathering, Fishing (Silverlake) & Mining (Ironpeak) berbasis UTC (Tiket T-013)."""

from datetime import datetime, timedelta, timezone
from functools import lru_cache
import json
from pathlib import Path
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.character import Character
from app.models.resource import WorldResourceNode
from app.services import inventory_service

RESOURCES_PATH = Path(__file__).resolve().parents[2] / "config" / "resources.json"


@lru_cache(maxsize=1)
def load_resources_catalog() -> dict[str, Any]:
    with RESOURCES_PATH.open("r", encoding="utf-8") as file:
        return json.load(file)


def get_resource_definition(resource_code: str) -> dict[str, Any]:
    nodes = load_resources_catalog().get("nodes", {})
    cfg = nodes.get(resource_code)
    if not cfg:
        raise AppError(
            status_code=400,
            code="UNKNOWN_RESOURCE",
            message=f"Sumber daya '{resource_code}' tidak terdaftar di server.",
        )
    return cfg


async def harvest_resource_node(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    region: str,
    node_key: str,
    resource_code: str,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mengambil sumber daya (tanpa stamina sesuai 4a-A) dan menjadwalkan respawn_at UTC."""
    cfg = get_resource_definition(resource_code)
    if cfg["region"] != region:
        raise AppError(
            status_code=400,
            code="RESOURCE_REGION_MISMATCH",
            message=f"Sumber daya '{resource_code}' tidak berada di wilayah '{region}'.",
        )

    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(WorldResourceNode)
        .where(
            WorldResourceNode.world_id == world_id,
            WorldResourceNode.region == region,
            WorldResourceNode.node_key == node_key,
        )
        .with_for_update()
    )
    node = res.scalar_one_or_none()
    if node is not None and not node.is_available(now):
        remaining_sec = int((node.respawn_at - now).total_seconds()) if node.respawn_at else 0
        raise AppError(
            status_code=409,
            code="RESOURCE_RESPAWNING",
            message=f"Sumber daya sedang tumbuh kembali ({remaining_sec} detik lagi).",
        )

    respawn_at = now + timedelta(minutes=int(cfg["respawn_minutes"]))
    if node is None:
        node = WorldResourceNode(
            world_id=world_id,
            region=region,
            node_key=node_key,
            resource_code=resource_code,
            last_harvested_at=now,
            respawn_at=respawn_at,
        )
        db.add(node)
    else:
        node.last_harvested_at = now
        node.respawn_at = respawn_at

    item_code = str(cfg["item_code"])
    qty = int(cfg["quantity"])
    await inventory_service._add_to_personal_inventory(db, character.id, item_code, qty, now)
    await db.commit()

    return {
        "status": "ok",
        "region": region,
        "node_key": node_key,
        "activity": cfg["activity"],
        "item_code": item_code,
        "quantity": qty,
        "respawn_at": respawn_at.isoformat(),
    }
