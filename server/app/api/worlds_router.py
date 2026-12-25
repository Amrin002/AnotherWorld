"""Endpoint REST untuk Dunia Bersama (Invite Code) dan Karakter (/api/v1/worlds)."""

import uuid
from fastapi import APIRouter, Depends, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.worlds_schemas import (
    AllocateStatsRequest,
    AllocateStatsResponse,
    CharacterCustomization,
    CharacterPublic,
    CreateCharacterRequest,
    CreateWorldRequest,
    DerivedStats,
    JoinWorldRequest,
    WorldSummary,
)
from app.auth.dependencies import get_current_account
from app.db.session import get_db
from app.game_server.room_manager import room_manager
from app.models.account import Account
from app.models.character import Character
from app.services import inventory_service, stats_service, world_service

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


async def _serialize_character(db: AsyncSession, character: Character) -> CharacterPublic:
    """Mengonversi model Character menjadi CharacterPublic lengkap dengan bonus equipment & EXP Lv.50."""
    bonuses = await inventory_service.get_equipment_bonuses(db, character.id)
    derived = stats_service.compute_derived_stats(
        character,
        weapon_atk=bonuses["weapon_atk"],
        weapon_matk=bonuses["weapon_matk"],
        armor_def=bonuses["armor_def"],
    )
    data = CharacterPublic.model_validate(character)
    data.max_hp = int(derived["max_hp"])
    data.exp_to_next_level = stats_service.exp_required_for_next_level(
        character.level, use_mvp_cap=False
    )
    data.derived = DerivedStats(**derived)
    return data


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
    return await _serialize_character(db, character)


@router.get("/{world_id}/character", response_model=CharacterPublic)
async def get_character_endpoint(
    world_id: uuid.UUID,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> CharacterPublic:
    """Mengambil detail karakter milik akun pada dunia tertentu."""
    character = await world_service.get_character(db, world_id, current_account)
    return await _serialize_character(db, character)


@router.post(
    "/{world_id}/character/allocate-stats",
    response_model=AllocateStatsResponse,
)
async def allocate_stats_endpoint(
    world_id: uuid.UUID,
    body: AllocateStatsRequest,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> AllocateStatsResponse:
    """Mengalokasikan stat_points ke 5 atribut utama (STR, VIT, AGI, INT, LUK)."""
    character = await world_service.get_character(db, world_id, current_account)
    result = stats_service.allocate_stat_points(
        character,
        str_add=body.str,
        vit_add=body.vit,
        agi_add=body.agi,
        int_add=body.int_stat,
        luk_add=body.luk,
    )
    bonuses = await inventory_service.get_equipment_bonuses(db, character.id)
    derived_full = stats_service.compute_derived_stats(
        character,
        weapon_atk=bonuses["weapon_atk"],
        weapon_matk=bonuses["weapon_matk"],
        armor_def=bonuses["armor_def"],
    )
    character.current_hp = min(int(character.current_hp), int(derived_full["max_hp"]))
    await db.commit()
    await db.refresh(character)

    room = room_manager.rooms.get(world_id)
    if room is not None:
        session = room.sessions.get(current_account.id)
        if session is not None:
            session.int_stat = int(character.int_stat)
            session.max_hp = int(derived_full["max_hp"])
            session.current_hp = min(session.max_hp, int(character.current_hp))
            session.max_mp = float(derived_full.get("max_mp", session.max_mp))
            session.current_mp = min(session.max_mp, session.current_mp)
            session.mp_regen_rate = float(derived_full.get("mp_regen", session.mp_regen_rate))

    return AllocateStatsResponse(
        stat_points_remaining=result["stat_points_remaining"],
        stats=result["stats"],
        derived=DerivedStats(**derived_full),
    )


@router.patch("/{world_id}/character/customization", response_model=CharacterPublic)
async def update_customization_endpoint(
    world_id: uuid.UUID,
    body: CharacterCustomization,
    current_account: Account = Depends(get_current_account),
    db: AsyncSession = Depends(get_db),
) -> CharacterPublic:
    """Memperbarui tampilan kustomisasi karakter dan menyiarkannya real-time ke rekan co-op."""
    character = await world_service.get_character(db, world_id, current_account)
    custom_payload = body.model_dump()
    character.customization = custom_payload
    await db.commit()
    await db.refresh(character)

    room = room_manager.rooms.get(world_id)
    if room is not None:
        session = room.sessions.get(current_account.id)
        if session is not None:
            session.customization = dict(custom_payload)
        await room.broadcast(
            {
                "type": "partner_appearance_updated",
                "payload": {
                    "character_id": str(character.id),
                    "name": character.name,
                    "customization": dict(custom_payload),
                },
            },
            exclude_account_id=current_account.id,
        )

    return await _serialize_character(db, character)
