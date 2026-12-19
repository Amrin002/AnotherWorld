"""Kalkulator Jam Dunia (World Clock) berbasis timestamp UTC server.

Tidak memerlukan loop simulasi terus-menerus saat pemain offline.
Rasio default: 1 Hari In-Game = 60 Menit Waktu Nyata (configurable per world).
"""

from datetime import datetime, timezone
from typing import Any


def calculate_world_clock(
    world_created_at: datetime,
    day_length_minutes: int = 60,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Menghitung hari ke-berapa, menit in-game, dan fase siang/malam dari selisih waktu UTC."""
    current = now_utc or datetime.now(timezone.utc)
    if world_created_at.tzinfo is None:
        created = world_created_at.replace(tzinfo=timezone.utc)
    else:
        created = world_created_at.astimezone(timezone.utc)

    elapsed_seconds = max(0.0, (current - created).total_seconds())
    day_length_seconds = max(60, day_length_minutes * 60)

    day_number = int(elapsed_seconds // day_length_seconds) + 1
    seconds_in_day = elapsed_seconds % day_length_seconds
    progress = seconds_in_day / day_length_seconds
    minute_of_day = int(seconds_in_day // 60)

    if progress < 0.25:
        phase = "morning"
    elif progress < 0.65:
        phase = "day"
    elif progress < 0.80:
        phase = "evening"
    else:
        phase = "night"

    weather = "rain" if (day_number % 4 == 0) else "sunny"
    npc_schedule = {
        "pak_budi": "rumah_budi" if phase == "night" else "toko_desa",
        "tetua_sari": "alun_alun" if phase in ("morning", "day") else "balai_desa",
    }

    return {
        "day": day_number,
        "minute_of_day": minute_of_day,
        "day_length_minutes": day_length_minutes,
        "progress": round(progress, 4),
        "phase": phase,
        "weather": weather,
        "npc_schedule": npc_schedule,
    }
