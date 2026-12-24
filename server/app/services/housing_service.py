"""Layanan Animal Raising (produksi ternak UTC offline, kondisi/pakan) & Housing/Farm Upgrades (T-015 + I-005)."""

from datetime import datetime, timedelta, timezone
import re
from typing import Any
import uuid
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.errors import AppError
from app.models.character import Character
from app.models.economy import CurrencyTransaction
from app.models.housing import HouseFurniture, WorldAnimal
from app.models.inventory import InventoryItem
from app.models.world import World
from app.services import inventory_service

MAX_UPGRADE_LEVEL: int = 5
FEED_FULL_HOURS: int = 6
FEED_COOLDOWN_MINUTES: int = 10
MAX_OFFLINE_PRODUCT_STACK: int = 3

ANIMAL_SPECIES_CONFIG: dict[str, dict[str, Any]] = {
    "chicken": {
        "name_id": "Ayam",
        "cost": 100,
        "product": "egg",
        "product_name_id": "Telur Segar",
        "interval_minutes": 30,
        "daily_rate_label": "Telur tiap 30 menit",
    },
    "sheep": {
        "name_id": "Domba",
        "cost": 200,
        "product": "wool",
        "product_name_id": "Wol Domba",
        "interval_minutes": 45,
        "daily_rate_label": "Wol tiap 45 menit",
    },
    "cow": {
        "name_id": "Sapi",
        "cost": 250,
        "product": "milk",
        "product_name_id": "Susu Sapi",
        "interval_minutes": 60,
        "daily_rate_label": "Susu tiap 60 menit",
    },
}

HOUSE_LEVEL_CATALOG: dict[int, dict[str, Any]] = {
    1: {
        "title": "Pondok Awal",
        "barn_capacity": 4,
        "facility_code": "shared_storage",
        "facility_name": "Gudang Bersama & Dapur Dasar",
        "facility_desc": "Menyimpan item bersama & memasak resep dasar.",
    },
    2: {
        "title": "Rumah Hangat",
        "barn_capacity": 6,
        "facility_code": "cozy_bed",
        "facility_name": "Ranjang Istirahat",
        "facility_desc": "Pulihkan HP, MP, & Stamina 100% di dalam rumah + Kandang 6 ternak.",
    },
    3: {
        "title": "Rumah Pengrajin",
        "barn_capacity": 8,
        "facility_code": "alchemy_bench",
        "facility_name": "Meja Alkimia",
        "facility_desc": "Racik ramuan penyegar di dalam rumah + Kandang 8 ternak.",
    },
    4: {
        "title": "Villa Greenvale",
        "barn_capacity": 10,
        "facility_code": "warm_hearth",
        "facility_name": "Perapian Hangat",
        "facility_desc": "Aktifkan Buff +6 ATK / +4 DEF sebelum berpetualang + Kandang 10 ternak.",
    },
    5: {
        "title": "Sanctuary Bersama",
        "barn_capacity": 12,
        "facility_code": "prosperity_shrine",
        "facility_name": "Altar Kemakmuran",
        "facility_desc": "Buff +10 ATK / +6 DEF + Kandang maksimal 12 ternak!",
    },
}

FARM_LEVEL_CATALOG: dict[int, dict[str, Any]] = {
    1: {
        "title": "Kebun Pemula",
        "plot_capacity": 18,
        "grid_rows": 3,
        "growth_speed_mult": 1.0,
        "bonus_yield": 0,
        "perk_desc": "18 petak kebun aktif (6x3).",
    },
    2: {
        "title": "Kebun Luas",
        "plot_capacity": 24,
        "grid_rows": 4,
        "growth_speed_mult": 1.15,
        "bonus_yield": 0,
        "perk_desc": "Buka 6 petak ekspansi (total 24 petak) + tumbuh 15% lebih cepat.",
    },
    3: {
        "title": "Kebun Subur",
        "plot_capacity": 30,
        "grid_rows": 4,
        "growth_speed_mult": 1.25,
        "bonus_yield": 1,
        "perk_desc": "Kapasitas panen +1 hasil per petak + tumbuh 25% lebih cepat.",
    },
    4: {
        "title": "Kebun Makmur",
        "plot_capacity": 36,
        "grid_rows": 4,
        "growth_speed_mult": 1.35,
        "bonus_yield": 2,
        "perk_desc": "Kapasitas panen +2 hasil per petak + tumbuh 35% lebih cepat.",
    },
    5: {
        "title": "Kebun Agung Greenvale",
        "plot_capacity": 42,
        "grid_rows": 4,
        "growth_speed_mult": 1.50,
        "bonus_yield": 3,
        "perk_desc": "Kapasitas maksimal (+3 hasil per petak) + tumbuh 50% lebih cepat!",
    },
}


def get_barn_capacity(house_level: int) -> int:
    lvl = max(1, min(MAX_UPGRADE_LEVEL, int(house_level or 1)))
    return int(HOUSE_LEVEL_CATALOG[lvl]["barn_capacity"])


def get_farm_level_info(farm_level: int) -> dict[str, Any]:
    lvl = max(1, min(MAX_UPGRADE_LEVEL, int(farm_level or 1)))
    return dict(FARM_LEVEL_CATALOG[lvl])


def get_unlocked_facilities(house_level: int) -> list[dict[str, Any]]:
    lvl = max(1, min(MAX_UPGRADE_LEVEL, int(house_level or 1)))
    facilities: list[dict[str, Any]] = []
    for k in range(1, lvl + 1):
        entry = HOUSE_LEVEL_CATALOG[k]
        facilities.append(
            {
                "level": k,
                "code": entry["facility_code"],
                "name": entry["facility_name"],
                "description": entry["facility_desc"],
            }
        )
    return facilities


def _sanitize_animal_name(raw_name: str, fallback: str) -> str:
    cleaned = re.sub(r"[\x00-\x1f\x7f]", "", str(raw_name or "")).strip()
    if not cleaned:
        return fallback
    return cleaned[:32]


def _ensure_utc(dt: datetime | None) -> datetime | None:
    if dt is None:
        return None
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def compute_animal_state(animal: WorldAnimal, now_utc: datetime | None = None) -> dict[str, Any]:
    """Menghitung kondisi ternak, kesiapan produksi, dan akumulasi hasil offline UTC."""
    now = now_utc or datetime.now(timezone.utc)
    cfg = ANIMAL_SPECIES_CONFIG.get(animal.species, ANIMAL_SPECIES_CONFIG["chicken"])
    interval_sec = max(60, int(cfg["interval_minutes"]) * 60)
    next_prod = _ensure_utc(animal.next_product_at) or now
    last_fed = _ensure_utc(getattr(animal, "last_fed_at", None))
    raw_happiness = getattr(animal, "happiness", 70)
    happiness = max(0, min(100, int(70 if raw_happiness is None else raw_happiness)))

    is_fed = last_fed is not None and (now - last_fed) < timedelta(hours=FEED_FULL_HOURS)
    if is_fed and happiness >= 85:
        condition = "bahagia"
        condition_label = "Bahagia & Kenyang"
    elif is_fed:
        condition = "kenyang"
        condition_label = "Kenyang"
    else:
        condition = "lapar"
        condition_label = "Lapar (Beri Makan)"

    can_feed = last_fed is None or (now - last_fed) >= timedelta(minutes=FEED_COOLDOWN_MINUTES)
    feed_cooldown_sec = 0
    if not can_feed and last_fed is not None:
        feed_cooldown_sec = max(
            0, int((last_fed + timedelta(minutes=FEED_COOLDOWN_MINUTES) - now).total_seconds())
        )

    can_collect = now >= next_prod
    seconds_until_ready = 0 if can_collect else max(0, int((next_prod - now).total_seconds()))

    ready_quantity = 0
    if can_collect:
        elapsed_after_ready = max(0.0, (now - next_prod).total_seconds())
        cycles = 1 + int(elapsed_after_ready // interval_sec)
        ready_quantity = min(MAX_OFFLINE_PRODUCT_STACK, cycles)
        # Bonus +1 hasil produksi jika ternak diberi makan & sangat bahagia
        if is_fed and happiness >= 85:
            ready_quantity = min(MAX_OFFLINE_PRODUCT_STACK + 1, ready_quantity + 1)

    return {
        "id": str(animal.id),
        "species": animal.species,
        "species_label": str(cfg["name_id"]),
        "name": animal.name,
        "product_code": str(cfg["product"]),
        "product_name": str(cfg["product_name_id"]),
        "interval_minutes": int(cfg["interval_minutes"]),
        "daily_rate_label": str(cfg["daily_rate_label"]),
        "happiness": happiness,
        "is_fed": is_fed,
        "condition": condition,
        "condition_label": condition_label,
        "can_feed": can_feed,
        "feed_cooldown_seconds": feed_cooldown_sec,
        "last_fed_at": last_fed.isoformat() if last_fed else None,
        "next_product_at": next_prod.isoformat(),
        "seconds_until_ready": seconds_until_ready,
        "can_collect": can_collect,
        "ready_quantity": ready_quantity,
    }


async def list_animals(
    db: AsyncSession,
    world_id: uuid.UUID,
    house_level: int = 1,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mengembalikan daftar seluruh hewan ternak milik dunia beserta kondisi & hasil offline siap klaim."""
    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(WorldAnimal)
        .where(WorldAnimal.world_id == world_id)
        .order_by(WorldAnimal.created_at)
    )
    rows = res.scalars().all() if hasattr(res, "scalars") else []
    animals_public = [compute_animal_state(a, now) for a in rows]
    total_ready = sum(int(a["ready_quantity"]) for a in animals_public if a["can_collect"])
    return {
        "animals": animals_public,
        "count": len(animals_public),
        "barn_capacity": get_barn_capacity(house_level),
        "total_ready_products": total_ready,
        "catalog": ANIMAL_SPECIES_CONFIG,
    }


async def get_housing_status(
    db: AsyncSession,
    world: World,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mengembalikan ringkasan level rumah, kebun, fasilitas terbuka, biaya upgrade, & kapasitas kandang."""
    now = now_utc or datetime.now(timezone.utc)
    h_lvl = max(1, min(MAX_UPGRADE_LEVEL, int(world.house_level or 1)))
    f_lvl = max(1, min(MAX_UPGRADE_LEVEL, int(world.farm_level or 1)))
    animals_data = await list_animals(db, world.id, house_level=h_lvl, now_utc=now)
    house_info = HOUSE_LEVEL_CATALOG[h_lvl]
    farm_info = FARM_LEVEL_CATALOG[f_lvl]

    next_house = HOUSE_LEVEL_CATALOG.get(h_lvl + 1)
    next_farm = FARM_LEVEL_CATALOG.get(f_lvl + 1)

    return {
        "world_id": str(world.id),
        "household_gold": int(world.household_gold),
        "house_level": h_lvl,
        "farm_level": f_lvl,
        "max_level": MAX_UPGRADE_LEVEL,
        "house_title": house_info["title"],
        "farm_title": farm_info["title"],
        "barn_capacity": int(house_info["barn_capacity"]),
        "animal_count": int(animals_data["count"]),
        "total_ready_products": int(animals_data["total_ready_products"]),
        "farm_capacity": int(farm_info["plot_capacity"]),
        "farm_grid_rows": int(farm_info["grid_rows"]),
        "farm_growth_speed_mult": float(farm_info["growth_speed_mult"]),
        "farm_bonus_yield": int(farm_info["bonus_yield"]),
        "house_upgrade_cost": None if h_lvl >= MAX_UPGRADE_LEVEL else (200 * h_lvl),
        "farm_upgrade_cost": None if f_lvl >= MAX_UPGRADE_LEVEL else (200 * f_lvl),
        "unlocked_facilities": get_unlocked_facilities(h_lvl),
        "next_house_facility": (
            {
                "level": h_lvl + 1,
                "title": next_house["title"],
                "barn_capacity": next_house["barn_capacity"],
                "facility_name": next_house["facility_name"],
                "facility_desc": next_house["facility_desc"],
                "cost": 200 * h_lvl,
            }
            if next_house
            else None
        ),
        "next_farm_perk": (
            {
                "level": f_lvl + 1,
                "title": next_farm["title"],
                "plot_capacity": next_farm["plot_capacity"],
                "perk_desc": next_farm["perk_desc"],
                "cost": 200 * f_lvl,
            }
            if next_farm
            else None
        ),
    }


async def buy_animal(
    db: AsyncSession,
    world: World,
    character: Character,
    species: str,
    name: str,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Membeli hewan ternak memakai Household Gold & menetapkan jadwal produksi UTC."""
    cfg = ANIMAL_SPECIES_CONFIG.get(species)
    if not cfg:
        raise AppError(status_code=400, code="UNKNOWN_SPECIES", message="Jenis hewan tidak dikenali.")

    # Cek kapasitas kandang berdasarkan house_level
    barn_cap = get_barn_capacity(world.house_level)
    existing_res = await db.execute(select(WorldAnimal).where(WorldAnimal.world_id == world.id))
    existing_animals = existing_res.scalars().all() if hasattr(existing_res, "scalars") else []
    if len(existing_animals) >= barn_cap:
        raise AppError(
            status_code=400,
            code="BARN_FULL",
            message=f"Kandang penuh ({len(existing_animals)}/{barn_cap}). Upgrade Rumah Bersama untuk menambah kapasitas kandang.",
        )

    cost = int(cfg["cost"])
    if world.household_gold < cost:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_HOUSEHOLD_GOLD",
            message="Kas Rumah (Household Gold) tidak mencukupi untuk membeli ternak.",
        )

    now = now_utc or datetime.now(timezone.utc)
    next_prod = now + timedelta(minutes=int(cfg["interval_minutes"]))
    world.household_gold -= cost
    clean_name = _sanitize_animal_name(name, str(cfg["name_id"]))

    animal = WorldAnimal(
        world_id=world.id,
        species=species,
        name=clean_name,
        happiness=75,
        last_fed_at=now,
        next_product_at=next_prod,
        created_at=now,
    )
    db.add(animal)
    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="household",
            delta_gold=-cost,
            balance_after=world.household_gold,
            reason="buy_animal",
            reference_code=species,
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "animal_id": str(animal.id),
        "species": species,
        "name": animal.name,
        "next_product_at": next_prod.isoformat(),
        "household_gold": world.household_gold,
        "animal": compute_animal_state(animal, now),
    }


async def feed_animal(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    animal_id: uuid.UUID,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Memberi makan ternak secara atomik (FOR UPDATE) agar kondisi sehat & produksi dipercepat."""
    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(WorldAnimal)
        .where(WorldAnimal.id == animal_id, WorldAnimal.world_id == world_id)
        .with_for_update()
    )
    animal = res.scalar_one_or_none()
    if animal is None:
        raise AppError(status_code=404, code="ANIMAL_NOT_FOUND", message="Hewan ternak tidak ditemukan.")

    last_fed = _ensure_utc(getattr(animal, "last_fed_at", None))
    if last_fed is not None and (now - last_fed) < timedelta(minutes=FEED_COOLDOWN_MINUTES):
        wait_min = max(1, int(((last_fed + timedelta(minutes=FEED_COOLDOWN_MINUTES)) - now).total_seconds() // 60) + 1)
        raise AppError(
            status_code=400,
            code="ANIMAL_ALREADY_FED",
            message=f"{animal.name} masih kenyang. Coba beri makan lagi dalam {wait_min} menit.",
        )

    # Gunakan 1 animal_feed dari tas jika pemain memilikinya (bonus ekstra), atau jerami dasar gratis
    used_premium_feed = False
    inv_res = await db.execute(
        select(InventoryItem).where(
            InventoryItem.character_id == character.id,
            InventoryItem.item_code == "animal_feed",
        )
    )
    feed_row = inv_res.scalar_one_or_none()
    if feed_row is not None and int(feed_row.quantity) > 0:
        feed_row.quantity -= 1
        used_premium_feed = True

    cur_happy = getattr(animal, "happiness", 70)
    base_happy = 70 if cur_happy is None else int(cur_happy)
    happy_gain = 25 if used_premium_feed else 15
    animal.happiness = min(100, base_happy + happy_gain)
    animal.last_fed_at = now

    # Percepat sisa waktu tunggu produksi (30% dengan Pakan Ternak, 15% dengan Jerami Dasar)
    next_prod = _ensure_utc(animal.next_product_at) or now
    accelerated_seconds = 0
    if next_prod > now:
        remaining_sec = (next_prod - now).total_seconds()
        accel_ratio = 0.30 if used_premium_feed else 0.15
        accelerated_seconds = int(remaining_sec * accel_ratio)
        animal.next_product_at = next_prod - timedelta(seconds=accelerated_seconds)

    await db.commit()
    return {
        "status": "ok",
        "animal_id": str(animal.id),
        "used_premium_feed": used_premium_feed,
        "happiness": animal.happiness,
        "accelerated_seconds": accelerated_seconds,
        "animal": compute_animal_state(animal, now),
    }


async def collect_animal_product(
    db: AsyncSession,
    world_id: uuid.UUID,
    character: Character,
    animal_id: uuid.UUID,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Mengambil hasil ternak (telur/susu/wol) secara atomik (anti-duplikasi) termasuk akumulasi offline."""
    now = now_utc or datetime.now(timezone.utc)
    res = await db.execute(
        select(WorldAnimal)
        .where(WorldAnimal.id == animal_id, WorldAnimal.world_id == world_id)
        .with_for_update()
    )
    animal = res.scalar_one_or_none()
    if animal is None:
        raise AppError(status_code=404, code="ANIMAL_NOT_FOUND", message="Hewan ternak tidak ditemukan.")

    state_before = compute_animal_state(animal, now)
    if not state_before["can_collect"]:
        raise AppError(status_code=400, code="PRODUCT_NOT_READY", message="Hasil ternak belum siap diambil.")

    cfg = ANIMAL_SPECIES_CONFIG[animal.species]
    product_code = str(cfg["product"])
    quantity = max(1, int(state_before["ready_quantity"]))
    animal.next_product_at = now + timedelta(minutes=int(cfg["interval_minutes"]))

    await inventory_service._add_to_personal_inventory(db, character.id, product_code, quantity, now)
    await db.commit()
    return {
        "status": "ok",
        "animal_id": str(animal.id),
        "product_item_code": product_code,
        "product_name": str(cfg["product_name_id"]),
        "quantity": quantity,
        "next_product_at": animal.next_product_at.isoformat(),
        "animal": compute_animal_state(animal, now),
    }


async def upgrade_house_or_farm(
    db: AsyncSession,
    world: World,
    character: Character,
    target: str,  # "house" | "farm"
) -> dict[str, Any]:
    """Meningkatkan level rumah atau kapasitas kebun memakai Household Gold (maks. Lv.5)."""
    if target not in ("house", "farm"):
        raise AppError(status_code=400, code="INVALID_UPGRADE_TARGET", message="Target upgrade harus 'house' atau 'farm'.")

    current_lvl = int(world.house_level if target == "house" else world.farm_level)
    if current_lvl >= MAX_UPGRADE_LEVEL:
        raise AppError(
            status_code=400,
            code="MAX_LEVEL_REACHED",
            message=f"Level {'Rumah' if target == 'house' else 'Kebun'} sudah mencapai batas maksimal (Lv.{MAX_UPGRADE_LEVEL}).",
        )

    cost = 200 * current_lvl
    if world.household_gold < cost:
        raise AppError(
            status_code=400,
            code="INSUFFICIENT_HOUSEHOLD_GOLD",
            message=f"Butuh {cost} Household Gold untuk upgrade {target}.",
        )

    now = datetime.now(timezone.utc)
    world.household_gold -= cost
    if target == "house":
        world.house_level = current_lvl + 1
        new_level = world.house_level
        unlocked = HOUSE_LEVEL_CATALOG[new_level]
        unlock_summary = f"{unlocked['facility_name']} ({unlocked['title']})"
    else:
        world.farm_level = current_lvl + 1
        new_level = world.farm_level
        unlocked = FARM_LEVEL_CATALOG[new_level]
        unlock_summary = f"{unlocked['title']} ({unlocked['plot_capacity']} kapasitas kebun)"

    db.add(
        CurrencyTransaction(
            world_id=world.id,
            character_id=character.id,
            wallet_type="household",
            delta_gold=-cost,
            balance_after=world.household_gold,
            reason=f"upgrade_{target}",
            reference_code=f"level_{new_level}",
            created_at=now,
        )
    )
    await db.commit()
    return {
        "status": "ok",
        "target": target,
        "new_level": new_level,
        "house_level": world.house_level,
        "farm_level": world.farm_level,
        "cost": cost,
        "household_gold": world.household_gold,
        "barn_capacity": get_barn_capacity(world.house_level),
        "farm_capacity": int(get_farm_level_info(world.farm_level)["plot_capacity"]),
        "unlock_summary": unlock_summary,
        "unlocked_facilities": get_unlocked_facilities(world.house_level),
    }
