"""Logika bisnis & transaksi aman untuk Dunia Bersama (maks. 2 pemain) dan Karakter."""

import secrets
import uuid
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.account import Account
from app.models.character import Character
from app.models.world import World, WorldMembership

# Karakter untuk Invite Code (tanpa 0/O dan 1/I supaya tidak membingungkan saat diketik)
INVITE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
MAX_PLAYERS_PER_WORLD = 2


def generate_invite_code() -> str:
    """Menghasilkan kode undangan acak yang aman, contoh: 'AW-7K9P'."""
    suffix = "".join(secrets.choice(INVITE_ALPHABET) for _ in range(4))
    return f"AW-{suffix}"


async def _generate_unique_invite_code(db: AsyncSession) -> str:
    """Memastikan invite_code belum dipakai dunia lain."""
    for _ in range(10):
        code = generate_invite_code()
        exists = await db.execute(select(World.id).where(World.invite_code == code))
        if exists.scalar_one_or_none() is None:
            return code
    raise AppError(
        status_code=500,
        code="INVITE_CODE_GENERATION_FAILED",
        message="Gagal membuat kode undangan unik. Silakan coba lagi.",
    )


async def create_world(
    db: AsyncSession,
    account: Account,
    name: str,
) -> tuple[World, WorldMembership]:
    """Membuat dunia baru dan otomatis mendaftarkan pembuat sebagai 'owner'."""
    invite_code = await _generate_unique_invite_code(db)
    world = World(name=name, invite_code=invite_code)
    db.add(world)
    await db.flush()

    membership = WorldMembership(
        world_id=world.id,
        account_id=account.id,
        role="owner",
    )
    db.add(membership)
    await db.commit()
    await db.refresh(world)
    await db.refresh(membership)
    return world, membership


async def join_world_by_invite_code(
    db: AsyncSession,
    account: Account,
    invite_code: str,
) -> tuple[World, WorldMembership, int]:
    """Bergabung ke dunia lewat Invite Code dengan row locking agar kuota maks. 2 aman."""
    normalized_code = invite_code.strip().upper()

    # Kunci baris World (SELECT ... FOR UPDATE) agar 2 orang yang gabung bersamaan tetap antri
    world_result = await db.execute(
        select(World).where(World.invite_code == normalized_code).with_for_update()
    )
    world = world_result.scalar_one_or_none()
    if world is None:
        raise AppError(
            status_code=404,
            code="WORLD_NOT_FOUND",
            message="Kode undangan tidak ditemukan.",
        )

    existing_member = await db.execute(
        select(WorldMembership).where(
            WorldMembership.world_id == world.id,
            WorldMembership.account_id == account.id,
        )
    )
    if existing_member.scalar_one_or_none() is not None:
        raise AppError(
            status_code=409,
            code="ALREADY_MEMBER",
            message="Akunmu sudah terdaftar di dunia ini.",
        )

    count_result = await db.execute(
        select(func.count(WorldMembership.id)).where(
            WorldMembership.world_id == world.id
        )
    )
    current_count = int(count_result.scalar_one())
    if current_count >= MAX_PLAYERS_PER_WORLD:
        raise AppError(
            status_code=409,
            code="WORLD_FULL",
            message="Dunia ini sudah terisi 2 pemain.",
        )

    membership = WorldMembership(
        world_id=world.id,
        account_id=account.id,
        role="member",
    )
    db.add(membership)
    await db.commit()
    await db.refresh(membership)
    return world, membership, current_count + 1


async def list_account_worlds(
    db: AsyncSession,
    account: Account,
) -> list[dict]:
    """Mengambil semua dunia yang diikuti akun beserta jumlah anggota dan status karakter."""
    rows = await db.execute(
        select(World, WorldMembership.role)
        .join(WorldMembership, WorldMembership.world_id == World.id)
        .where(WorldMembership.account_id == account.id)
        .order_by(World.created_at.desc())
    )

    summaries: list[dict] = []
    for world, role in rows.all():
        count_res = await db.execute(
            select(func.count(WorldMembership.id)).where(
                WorldMembership.world_id == world.id
            )
        )
        char_res = await db.execute(
            select(Character.id).where(
                Character.world_id == world.id,
                Character.account_id == account.id,
            )
        )
        summaries.append(
            {
                "world_id": world.id,
                "name": world.name,
                "invite_code": world.invite_code,
                "role": role,
                "member_count": int(count_res.scalar_one()),
                "household_gold": world.household_gold,
                "house_level": world.house_level,
                "farm_level": world.farm_level,
                "day_length_minutes": world.day_length_minutes,
                "has_character": char_res.scalar_one_or_none() is not None,
                "created_at": world.created_at,
            }
        )
    return summaries


async def verify_world_membership(
    db: AsyncSession,
    world_id: uuid.UUID,
    account_id: uuid.UUID,
) -> WorldMembership:
    """Memastikan akun benar-benar anggota dunia sebelum mengakses data dunia tersebut."""
    res = await db.execute(
        select(WorldMembership).where(
            WorldMembership.world_id == world_id,
            WorldMembership.account_id == account_id,
        )
    )
    membership = res.scalar_one_or_none()
    if membership is None:
        raise AppError(
            status_code=403,
            code="NOT_WORLD_MEMBER",
            message="Kamu tidak memiliki akses ke dunia ini.",
        )
    return membership


async def create_character(
    db: AsyncSession,
    world_id: uuid.UUID,
    account: Account,
    name: str,
    customization: dict,
) -> Character:
    """Membuat 1 karakter aktif untuk akun di dalam dunia yang diikuti."""
    await verify_world_membership(db, world_id, account.id)

    existing_char = await db.execute(
        select(Character.id).where(
            Character.world_id == world_id,
            Character.account_id == account.id,
        )
    )
    if existing_char.scalar_one_or_none() is not None:
        raise AppError(
            status_code=409,
            code="CHARACTER_ALREADY_EXISTS",
            message="Akunmu sudah memiliki karakter di dunia ini.",
        )

    character = Character(
        world_id=world_id,
        account_id=account.id,
        name=name,
        customization=customization,
    )
    db.add(character)
    await db.commit()
    await db.refresh(character)
    return character


async def get_character(
    db: AsyncSession,
    world_id: uuid.UUID,
    account: Account,
) -> Character:
    """Mengambil karakter milik akun di dunia tertentu."""
    await verify_world_membership(db, world_id, account.id)

    res = await db.execute(
        select(Character).where(
            Character.world_id == world_id,
            Character.account_id == account.id,
        )
    )
    character = res.scalar_one_or_none()
    if character is None:
        raise AppError(
            status_code=404,
            code="CHARACTER_NOT_FOUND",
            message="Karakter belum dibuat di dunia ini.",
        )
    return character
