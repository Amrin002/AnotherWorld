"""Model SQLAlchemy untuk `world_animals` (produksi ternak UTC) dan `house_furniture` (Tiket T-015)."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class WorldAnimal(Base):
    __tablename__ = "world_animals"
    __table_args__ = (
        CheckConstraint("species IN ('chicken', 'cow', 'sheep')", name="ck_animal_species_valid"),
        CheckConstraint("happiness >= 0 AND happiness <= 100", name="ck_animal_happiness_range"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    species: Mapped[str] = mapped_column(String(24), nullable=False)  # chicken | cow | sheep
    name: Mapped[str] = mapped_column(String(32), nullable=False)
    happiness: Mapped[int] = mapped_column(Integer, nullable=False, default=70, server_default="70")
    last_fed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    next_product_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )


class HouseFurniture(Base):
    __tablename__ = "house_furniture"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    furniture_code: Mapped[str] = mapped_column(String(64), nullable=False)
    pos_x: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    pos_y: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    placed_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )
