"""Schema Pydantic untuk endpoint Dunia Bersama dan Karakter (Tiket T-003)."""

from datetime import datetime
from typing import Any
import uuid
from pydantic import BaseModel, ConfigDict, Field, field_validator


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


class CharacterPublic(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    world_id: uuid.UUID
    account_id: uuid.UUID
    name: str
    customization: dict[str, Any]
    level: int
    exp: int
    stat_points: int
    str: int
    vit: int
    agi: int
    int_stat: int
    luk: int
    current_hp: int
    max_hp: int
    personal_gold: int
    current_region: str
    pos_x: float
    pos_y: float
