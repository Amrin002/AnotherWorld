"""Model SQLAlchemy untuk tabel `farm_plots` (Shared Farming UTC Offline, Tiket T-011)."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class FarmPlot(Base):
    __tablename__ = "farm_plots"
    __table_args__ = (
        UniqueConstraint("world_id", "grid_x", "grid_y", name="uq_farm_plot_world_grid"),
        CheckConstraint("grid_x >= 0 AND grid_x < 6", name="ck_farm_grid_x_range"),
        CheckConstraint("grid_y >= 0 AND grid_y < 3", name="ck_farm_grid_y_range"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    grid_x: Mapped[int] = mapped_column(Integer, nullable=False)
    grid_y: Mapped[int] = mapped_column(Integer, nullable=False)
    crop_code: Mapped[str | None] = mapped_column(String(32), nullable=True, default=None)
    planted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    watered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    ready_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )

    def compute_status(self, now_utc: datetime | None = None) -> str:
        """Menghitung status petak berbasis jam UTC server: empty | planted | growing | ready."""
        if not self.crop_code:
            return "empty"
        if self.watered_at is None or self.ready_at is None:
            return "planted"
        now = now_utc or datetime.now(timezone.utc)
        return "ready" if now >= self.ready_at else "growing"

    def to_public_dict(self, now_utc: datetime | None = None) -> dict:
        return {
            "grid_x": self.grid_x,
            "grid_y": self.grid_y,
            "crop_code": self.crop_code,
            "planted_at": self.planted_at.isoformat() if self.planted_at else None,
            "watered_at": self.watered_at.isoformat() if self.watered_at else None,
            "ready_at": self.ready_at.isoformat() if self.ready_at else None,
            "status": self.compute_status(now_utc),
        }
