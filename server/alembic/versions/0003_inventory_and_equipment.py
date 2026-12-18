"""Migrasi 0003: membuat tabel `inventory_items`, `shared_storage_items`, dan `character_equipment` (Tiket T-008)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0003_inventory_and_equipment"
down_revision: Union[str, None] = "0002_create_worlds_and_characters"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "inventory_items",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "character_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("characters.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("item_code", sa.String(length=64), nullable=False),
        sa.Column("quantity", sa.Integer(), server_default="1", nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.UniqueConstraint("character_id", "item_code", name="uq_inventory_char_item"),
        sa.CheckConstraint("quantity > 0", name="ck_inventory_quantity_pos"),
    )
    op.create_index("ix_inventory_items_character_id", "inventory_items", ["character_id"])

    op.create_table(
        "shared_storage_items",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("item_code", sa.String(length=64), nullable=False),
        sa.Column("quantity", sa.Integer(), server_default="1", nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.UniqueConstraint("world_id", "item_code", name="uq_shared_storage_world_item"),
        sa.CheckConstraint("quantity > 0", name="ck_shared_storage_quantity_pos"),
    )
    op.create_index("ix_shared_storage_items_world_id", "shared_storage_items", ["world_id"])

    op.create_table(
        "character_equipment",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "character_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("characters.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("slot", sa.String(length=16), nullable=False),
        sa.Column("item_code", sa.String(length=64), nullable=False),
        sa.Column(
            "equipped_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.UniqueConstraint("character_id", "slot", name="uq_equipment_char_slot"),
        sa.CheckConstraint("slot IN ('weapon', 'armor')", name="ck_equipment_slot_valid"),
    )
    op.create_index("ix_character_equipment_character_id", "character_equipment", ["character_id"])


def downgrade() -> None:
    op.drop_index("ix_character_equipment_character_id", table_name="character_equipment")
    op.drop_table("character_equipment")
    op.drop_index("ix_shared_storage_items_world_id", table_name="shared_storage_items")
    op.drop_table("shared_storage_items")
    op.drop_index("ix_inventory_items_character_id", table_name="inventory_items")
    op.drop_table("inventory_items")
