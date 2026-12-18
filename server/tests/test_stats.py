"""Unit test untuk rumus statistik turunan, EXP/leveling, dan alokasi atribut (Tiket T-007)."""

from unittest.mock import AsyncMock, patch
import uuid
import pytest
from httpx import ASGITransport, AsyncClient

from app.auth.dependencies import get_current_account
from app.core.errors import AppError
from app.db.session import get_db
from app.main import app
from app.models.account import Account
from app.models.character import Character
from app.services import stats_service


def _make_character(**overrides) -> Character:
    defaults = dict(
        id=uuid.uuid4(),
        world_id=uuid.uuid4(),
        account_id=uuid.uuid4(),
        name="Aoi",
        customization={"hair_color": "#3b2f2f", "outfit": "tunic_green"},
        level=1,
        exp=0,
        stat_points=0,
        str=5,
        vit=5,
        agi=5,
        int_stat=5,
        luk=5,
        current_hp=170,
        personal_gold=100,
    )
    defaults.update(overrides)
    return Character(**defaults)


def test_derived_stats_matches_formulas_json() -> None:
    """Statistik turunan cocok 100% dengan formulas.json dan contoh API_SPEC.md."""
    char = _make_character(level=1, str=7, vit=7, agi=6, int_stat=5, luk=5)
    derived = stats_service.compute_derived_stats(char)
    assert derived["max_hp"] == 194
    assert derived["physical_atk"] == 27
    assert derived["magic_atk"] == 22
    assert derived["defense"] == 15
    assert derived["crit_chance"] == 0.075


def test_crit_chance_capped_at_max() -> None:
    """Crit chance tidak melebihi batas max_crit_chance (0.5)."""
    char = _make_character(luk=200)
    derived = stats_service.compute_derived_stats(char)
    assert derived["crit_chance"] == 0.5


def test_apply_exp_level_up_grants_five_stat_points_and_heals() -> None:
    """Naik level memberi +5 stat_points per level dan memulihkan HP penuh."""
    char = _make_character(level=1, exp=0, stat_points=0, current_hp=50)
    # Lv 1 -> 2 butuh 100 EXP, Lv 2 -> 3 butuh 300 EXP (total 400 EXP)
    result = stats_service.apply_exp(char, 450, use_mvp_cap=True)
    assert result["levels_gained"] == 2
    assert char.level == 3
    assert char.exp == 50
    assert char.stat_points == 10
    assert char.current_hp == stats_service.compute_derived_stats(char)["max_hp"]


def test_apply_exp_respects_mvp_level_cap() -> None:
    """Level berhenti di mvp_max_level (10) saat mode MVP aktif."""
    char = _make_character(level=9, exp=0, stat_points=0)
    result = stats_service.apply_exp(char, 999999, use_mvp_cap=True)
    assert result["levels_gained"] == 1
    assert char.level == 10
    assert char.exp == 0
    assert char.stat_points == 5


def test_allocate_stat_points_success() -> None:
    """Alokasi valid mengurangi stat_points dan memperbarui atribut + derived stats."""
    char = _make_character(stat_points=5, str=5, vit=5, agi=5, current_hp=170)
    result = stats_service.allocate_stat_points(char, str_add=2, vit_add=2, agi_add=1)
    assert result["stat_points_remaining"] == 0
    assert char.str == 7
    assert char.vit == 7
    assert char.agi == 6
    assert result["derived"]["max_hp"] == 194
    assert char.current_hp == 194


def test_allocate_stat_points_rejects_negative_and_overflow() -> None:
    """Alokasi negatif, nol, atau melebihi stat_points ditolak dengan AppError."""
    char = _make_character(stat_points=3)

    with pytest.raises(AppError) as err_neg:
        stats_service.allocate_stat_points(char, str_add=-1, vit_add=2)
    assert err_neg.value.code == "INVALID_STAT_ALLOCATION"

    with pytest.raises(AppError) as err_zero:
        stats_service.allocate_stat_points(char)
    assert err_zero.value.code == "INVALID_STAT_ALLOCATION"

    with pytest.raises(AppError) as err_over:
        stats_service.allocate_stat_points(char, str_add=4)
    assert err_over.value.code == "INSUFFICIENT_STAT_POINTS"


@pytest.mark.asyncio
async def test_allocate_stats_endpoint_integration() -> None:
    """Endpoint POST /api/v1/worlds/{world_id}/character/allocate-stats bekerja sesuai API_SPEC."""
    fake_account = Account(
        id=uuid.uuid4(),
        email="aoi@example.com",
        username="Aoi",
        password_hash="hashed",
    )
    fake_char = _make_character(account_id=fake_account.id, stat_points=5)

    fake_db = AsyncMock()
    app.dependency_overrides[get_current_account] = lambda: fake_account
    app.dependency_overrides[get_db] = lambda: fake_db

    try:
        with patch(
            "app.api.worlds_router.world_service.get_character",
            new=AsyncMock(return_value=fake_char),
        ):
            transport = ASGITransport(app=app)
            async with AsyncClient(transport=transport, base_url="http://test") as client:
                response = await client.post(
                    f"/api/v1/worlds/{fake_char.world_id}/character/allocate-stats",
                    json={"str": 2, "vit": 2, "agi": 1, "int_stat": 0, "luk": 0},
                )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert body["stat_points_remaining"] == 0
    assert body["stats"] == {"str": 7, "vit": 7, "agi": 6, "int_stat": 5, "luk": 5}
    assert body["derived"]["max_hp"] == 194
    assert body["derived"]["physical_atk"] == 27
    assert body["derived"]["defense"] == 15
    assert body["derived"]["crit_chance"] == 0.075
