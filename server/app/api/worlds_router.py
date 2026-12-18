"""Endpoint REST untuk Dunia Bersama (Invite Code) dan Karakter (/api/v1/worlds)."""

import uuid
from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.worlds_schemas import (
    CharacterPublic,
    CreateCharacterRequest,
    CreateWorldRequest,
    JoinWorldRequest,
    WorldSummary,
)
from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.models.account import Account
from app.services import world_service

router = APIRouter(prefix="/api/v1/worlds", tags=["Worlds & Characters"])


@router.post("", response_model=WorldSummary, status_code=status.HTTP_201_CREATED)
async def create_world_endpoint(
    body: CreateWorldRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> WorldSummary:
    """Membuat dunia baru dan menghasilkan Invite Code unik untuk mengundang Pemain ke-2."""
    world, membership = await world_service.create_world(db, current_account, body.name)
    return WorldSummary(
        world_id=world.id,
        name=world.name,
        invite_code=world.invite_code,
        role=membership.role,
        member_count=1,
        household_gold=world.household_gold,
        house_level=world.house_level,
        farm_level=world.farm_level,
        day_length_minutes=world.day_length_minutes,
        has_character=False,
        created_at=world.created_at,
    )


@router.post("/join", response_model=WorldSummary)
async def join_world_endpoint(
    body: JoinWorldRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> WorldSummary:
    """Bergabung ke dunia bersama menggunakan Invite Code (maks. 2 pemain)."""
    world, membership, member_count = await world_service.join_world_by_invite_code(
        db, current_account, body.invite_code
    )
    return WorldSummary(
        world_id=world.id,
        name=world.name,
        invite_code=world.invite_code,
        role=membership.role,
        member_count=member_count,
        household_gold=world.household_gold,
        house_level=world.house_level,
        farm_level=world.farm_level,
        day_length_minutes=world.day_length_minutes,
        has_character=False,
        created_at=world.created_at,
    )


@router.get("", response_model=list[WorldSummary])
async def list_my_worlds_endpoint(
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> list[WorldSummary]:
    """Mengambil daftar dunia yang diikuti oleh akun yang sedang login."""
    items = await world_service.list_account_worlds(db, current_account)
    return [WorldSummary(**item) for item in items]


@router.post(
    "/{world_id}/character",
    response_model=CharacterPublic,
    status_code=status.HTTP_201_CREATED,
)
async def create_character_endpoint(
    world_id: uuid.UUID,
    body: CreateCharacterRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> CharacterPublic:
    """Membuat 1 karakter aktif untuk akun di dalam dunia tertentu."""
    character = await world_service.create_character(
        db=db,
        world_id=world_id,
        account=current_account,
        name=body.name,
        customization=body.customization.model_dump(),
    )
    return CharacterPublic.model_validate(character)


@router.get("/{world_id}/character", response_model=CharacterPublic)
async def get_character_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> CharacterPublic:
    """Mengambil detail karakter milik akun pada dunia tertentu."""
    character = await world_service.get_character(db, world_id, current_account)
    return CharacterPublic.model_validate(character)
