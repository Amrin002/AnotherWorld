"""Model SQLAlchemy untuk tabel `worlds` dan `world_memberships` sesuai DATABASE.md."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import (
    CheckConstraint,
    DateTime,
    ForeignKey,
    Integer,
    String,
    UniqueConstraint,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class World(Base):
    __tablename__ = "worlds"
    __table_args__ = (
        CheckConstraint("household_gold >= 0", name="ck_worlds_household_gold_non_neg"),
        CheckConstraint("day_length_minutes > 0", name="ck_worlds_day_length_pos"),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    name: Mapped[str] = mapped_column(String(64), nullable=False)
    invite_code: Mapped[str] = mapped_column(
        String(16),
        unique=True,
        index=True,
        nullable=False,
    )
    household_gold: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    house_level: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    farm_level: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    day_length_minutes: Mapped[int] = mapped_column(Integer, nullable=False, default=60)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )


class WorldMembership(Base):
    __tablename__ = "world_memberships"
    __table_args__ = (
        UniqueConstraint("world_id", "account_id", name="uq_world_memberships_world_account"),
        CheckConstraint("role IN ('owner', 'member')", name="ck_world_memberships_role"),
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
    role: Mapped[str] = mapped_column(String(16), nullable=False)
    joined_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )
