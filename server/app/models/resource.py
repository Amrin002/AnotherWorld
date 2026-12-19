"""Model SQLAlchemy untuk `world_resource_nodes` (Regenerasi Timestamp UTC, Tiket T-013)."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import DateTime, ForeignKey, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class WorldResourceNode(Base):
    __tablename__ = "world_resource_nodes"
    __table_args__ = (
        UniqueConstraint("world_id", "region", "node_key", name="uq_resource_node_world_key"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    region: Mapped[str] = mapped_column(String(32), nullable=False)
    node_key: Mapped[str] = mapped_column(String(64), nullable=False)
    resource_code: Mapped[str] = mapped_column(String(64), nullable=False)
    last_harvested_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    respawn_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    def is_available(self, now_utc: datetime | None = None) -> bool:
        if self.respawn_at is None:
            return True
        now = now_utc or datetime.now(timezone.utc)
        return now >= self.respawn_at
