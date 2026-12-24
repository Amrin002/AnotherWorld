"""Schema Pydantic untuk endpoint Dunia Bersama dan Karakter (Tiket T-003)."""

import re
from datetime import datetime
from typing import Any
import uuid
from pydantic import BaseModel, ConfigDict, Field, field_validator

HEX_COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}$")
ALLOWED_OUTFITS = {"tunic_green", "tunic_blue", "tunic_red", "robe_purple"}
TOKEN_RE = re.compile(r"^[a-zA-Z0-9_-]{1,24}$")


class CreateWorldRequest(BaseModel):
    name: str = Field(..., min_length=2, max_length=64)

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 2:
            raise ValueError("Nama dunia minimal 2 karakter.")
        return cleaned


class JoinWorldRequest(BaseModel):
    invite_code: str = Field(..., min_length=4, max_length=16)

    @field_validator("invite_code")
    @classmethod
    def normalize_code(cls, value: str) -> str:
        return value.strip().upper()


class WorldSummary(BaseModel):
    world_id: uuid.UUID
    name: str
    invite_code: str
    role: str
    member_count: int
    household_gold: int
    house_level: int
    farm_level: int
    day_length_minutes: int
    has_character: bool
    created_at: datetime


class CharacterCustomization(BaseModel):
    gender: str = Field(default="neutral", max_length=24)
    skin: str = Field(default="warm_1", max_length=24)
    hair_style: str = Field(default="short_1", max_length=24)
    hair_color: str = Field(default="#3b2f2f", max_length=16)
    outfit: str = Field(default="tunic_green", max_length=24)

    @field_validator("hair_color")
    @classmethod
    def validate_hair_color(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if not HEX_COLOR_RE.match(cleaned):
            raise ValueError("Format warna rambut harus hex #RRGGBB (contoh: #3b2f2f).")
        return cleaned

    @field_validator("outfit")
    @classmethod
    def validate_outfit(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if cleaned not in ALLOWED_OUTFITS:
            raise ValueError("Pilihan pakaian tidak dikenal di katalog server.")
        return cleaned

    @field_validator("gender", "skin", "hair_style")
    @classmethod
    def validate_tokens(cls, value: str) -> str:
        cleaned = value.strip().lower()
        if not TOKEN_RE.match(cleaned):
            raise ValueError("Format opsi kustomisasi tidak valid.")
        return cleaned


class CreateCharacterRequest(BaseModel):
    name: str = Field(..., min_length=2, max_length=32)
    customization: CharacterCustomization = Field(
        default_factory=CharacterCustomization
    )

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        cleaned = value.strip()
        if len(cleaned) < 2:
            raise ValueError("Nama karakter minimal 2 karakter.")
        return cleaned


class DerivedStats(BaseModel):
    max_hp: int
    max_mp: int = 74
    mp_regen: float = 6.25
    physical_atk: int
    magic_atk: int
    defense: int
    crit_chance: float
    magic_min_int: int = 10
    can_use_magic: bool = False


class AllocateStatsRequest(BaseModel):
    str: int = Field(default=0)
    vit: int = Field(default=0)
    agi: int = Field(default=0)
    int_stat: int = Field(default=0)
    luk: int = Field(default=0)


class AllocateStatsResponse(BaseModel):
    stat_points_remaining: int
    stats: dict[str, int]
    derived: DerivedStats


class CharacterPublic(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    world_id: uuid.UUID
    account_id: uuid.UUID
    name: str
    customization: dict[str, Any]
    level: int
    exp: int
    exp_to_next_level: int = 0
    stat_points: int
    str: int
    vit: int
    agi: int
    int_stat: int
    luk: int
    current_hp: int
    max_hp: int
    derived: DerivedStats | None = None
    personal_gold: int
    current_region: str
    pos_x: float
    pos_y: float
