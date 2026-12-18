"""Unit test untuk Manajemen Dunia, Invite Code, dan Batas Maks. 2 Pemain (Tiket T-003)."""

from datetime import datetime, timezone
from unittest.mock import AsyncMock, MagicMock
import uuid
import pytest

from app.core.errors import AppError
from app.models.account import Account
from app.models.world import World, WorldMembership
from app.services.world_service import (
    INVITE_ALPHABET,
    generate_invite_code,
    join_world_by_invite_code,
)


def _make_fake_account(username: str) -> Account:
    return Account(
        id=uuid.uuid4(),
        email=f"{username.lower()}@example.com",
        username=username,
        password_hash="hashed",
        created_at=datetime.now(timezone.utc),
    )


def _scalar_result(value):
    result = MagicMock()
    result.scalar_one_or_none.return_value = value
    result.scalar_one.return_value = value
    return result


def test_generate_invite_code_format() -> None:
    """Invite code harus berformat AW-XXXX dan tidak memakai huruf membingungkan."""
    code = generate_invite_code()
    assert code.startswith("AW-")
    suffix = code.split("-")[1]
    assert len(suffix) == 4
    assert all(ch in INVITE_ALPHABET for ch in suffix)


@pytest.mark.asyncio
async def test_join_world_succeeds_for_second_player() -> None:
    """Pemain ke-2 dapat bergabung ke dunia yang masih berisi 1 pemain."""
    world = World(
        id=uuid.uuid4(),
        name="Greenvale Co-op",
        invite_code="AW-7K9P",
        created_at=datetime.now(timezone.utc),
    )
    player2 = _make_fake_account("Ren")

    db = AsyncMock()
    db.execute.side_effect = [
        _scalar_result(world),  # Cari world dengan FOR UPDATE
        _scalar_result(None),   # Cek apakah player2 sudah jadi member
        _scalar_result(1),      # Jumlah member saat ini = 1 (< 2)
    ]

    joined_world, membership, member_count = await join_world_by_invite_code(
        db, player2, "aw-7k9p"
    )
    assert joined_world.id == world.id
    assert membership.role == "member"
    assert member_count == 2
    db.add.assert_called_once()
    db.commit.assert_awaited_once()


@pytest.mark.asyncio
async def test_join_world_rejects_third_player_with_world_full() -> None:
    """Pemain ke-3 wajib ditolak dengan kode error WORLD_FULL (HTTP 409)."""
    world = World(
        id=uuid.uuid4(),
        name="Greenvale Co-op",
        invite_code="AW-7K9P",
        created_at=datetime.now(timezone.utc),
    )
    player3 = _make_fake_account("Sora")

    db = AsyncMock()
    db.execute.side_effect = [
        _scalar_result(world),  # World ditemukan
        _scalar_result(None),   # Player 3 belum jadi member
        _scalar_result(2),      # Jumlah member sudah 2 (PENUH!)
    ]

    with pytest.raises(AppError) as exc_info:
        await join_world_by_invite_code(db, player3, "AW-7K9P")

    assert exc_info.value.status_code == 409
    assert exc_info.value.code == "WORLD_FULL"
    db.commit.assert_not_awaited()


@pytest.mark.asyncio
async def test_join_world_rejects_duplicate_member() -> None:
    """Akun yang sudah menjadi anggota dunia ditolak dengan ALREADY_MEMBER."""
    world = World(
        id=uuid.uuid4(),
        name="Greenvale Co-op",
        invite_code="AW-7K9P",
        created_at=datetime.now(timezone.utc),
    )
    player1 = _make_fake_account("Aoi")
    existing = WorldMembership(world_id=world.id, account_id=player1.id, role="owner")

    db = AsyncMock()
    db.execute.side_effect = [
        _scalar_result(world),
        _scalar_result(existing),
    ]

    with pytest.raises(AppError) as exc_info:
        await join_world_by_invite_code(db, player1, "AW-7K9P")

    assert exc_info.value.status_code == 409
    assert exc_info.value.code == "ALREADY_MEMBER"
