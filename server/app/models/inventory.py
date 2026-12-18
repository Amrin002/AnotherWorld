"""Model SQLAlchemy untuk Personal Inventory, Shared Storage, dan Character Equipment (Tiket T-008)."""

from datetime import datetime, timezone
import uuid
from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.session import Base


class InventoryItem(Base):
    __tablename__ = "inventory_items"
    __table_args__ = (
        UniqueConstraint("character_id", "item_code", name="uq_inventory_char_item"),
        CheckConstraint("quantity > 0", name="ck_inventory_quantity_pos"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    character_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("characters.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    item_code: Mapped[str] = mapped_column(String(64), nullable=False)
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )


class SharedStorageItem(Base):
    __tablename__ = "shared_storage_items"
    __table_args__ = (
        UniqueConstraint("world_id", "item_code", name="uq_shared_storage_world_item"),
        CheckConstraint("quantity > 0", name="ck_shared_storage_quantity_pos"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    world_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("worlds.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    item_code: Mapped[str] = mapped_column(String(64), nullable=False)
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )


class CharacterEquipment(Base):
    __tablename__ = "character_equipment"
    __table_args__ = (
        UniqueConstraint("character_id", "slot", name="uq_equipment_char_slot"),
        CheckConstraint("slot IN ('weapon', 'armor')", name="ck_equipment_slot_valid"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    character_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("characters.id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    slot: Mapped[str] = mapped_column(String(16), nullable=False)
    item_code: Mapped[str] = mapped_column(String(64), nullable=False)
    equipped_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
    )
