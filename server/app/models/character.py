"""Model SQLAlchemy untuk tabel `characters` sesuai DATABASE.md."""

from datetime import datetime, timezone
from typing import Any
import uuid
from sqlalchemy import (
    CheckConstraint,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    String,
    UniqueConstraint,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class Character(Base):
    __tablename__ = "characters"
    __table_args__ = (
        UniqueConstraint("world_id", "account_id", name="uq_characters_world_account"),
        CheckConstraint("level BETWEEN 1 AND 50", name="ck_characters_level_range"),
        CheckConstraint("exp >= 0", name="ck_characters_exp_non_neg"),
        CheckConstraint("stat_points >= 0", name="ck_characters_stat_points_non_neg"),
        CheckConstraint("current_hp >= 0", name="ck_characters_hp_non_neg"),
        CheckConstraint("personal_gold >= 0", name="ck_characters_gold_non_neg"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    account_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("accounts.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    name: Mapped[str] = mapped_column(String(32), nullable=False)
    customization: Mapped[dict[str, Any]] = mapped_column(
        JSONB,
        nullable=False,
        default=dict,
    )

    level: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    exp: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    stat_points: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    str: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    vit: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    agi: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    int_stat: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    luk: Mapped[int] = mapped_column(Integer, nullable=False, default=5)

    current_hp: Mapped[int] = mapped_column(Integer, nullable=False, default=170)
    personal_gold: Mapped[int] = mapped_column(Integer, nullable=False, default=100)

    current_region: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="greenvale_village",
    )
    pos_x: Mapped[float] = mapped_column(Float, nullable=False, default=120.0)
    pos_y: Mapped[float] = mapped_column(Float, nullable=False, default=120.0)

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )

    @property
    def max_hp(self) -> int:
        """Rumus dasar Max HP sesuai GDD.md & formulas.json: 100 + Level*10 + VIT*12."""
        return 100 + (self.level * 10) + (self.vit * 12)
