"""Model SQLAlchemy untuk progres bersama Dungeon & Cooldown Boss 60 menit (2A, Tiket T-017)."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class DungeonProgress(Base):
    __tablename__ = "dungeon_progress"
    __table_args__ = (
        UniqueConstraint("world_id", "dungeon_code", name="uq_dungeon_progress_world_code"),
        CheckConstraint("highest_floor_unlocked >= 1", name="ck_dungeon_highest_floor_pos"),
        CheckConstraint("checkpoint_floor >= 1", name="ck_dungeon_checkpoint_pos"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    dungeon_code: Mapped[str] = mapped_column(String(32), nullable=False, default="ancient_depths")
    highest_floor_unlocked: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    checkpoint_floor: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )


class DungeonBossCooldown(Base):
    __tablename__ = "dungeon_boss_cooldowns"
    __table_args__ = (
        UniqueConstraint("world_id", "boss_code", name="uq_dungeon_boss_cooldown_world_boss"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    boss_code: Mapped[str] = mapped_column(String(64), nullable=False)
    last_defeated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    available_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
