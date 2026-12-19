"""Migrasi 0008: membuat tabel `world_animals` dan `house_furniture` (Tiket T-015)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0008_animals_and_housing"
down_revision: Union[str, None] = "0007_world_resource_nodes"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "world_animals",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("species", sa.String(length=24), nullable=False),
        sa.Column("name", sa.String(length=32), nullable=False),
        sa.Column("next_product_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.CheckConstraint("species IN ('chicken', 'cow', 'sheep')", name="ck_animal_species_valid"),
    )
    op.create_index("ix_world_animals_world_id", "world_animals", ["world_id"])

    op.create_table(
        "house_furniture",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("furniture_code", sa.String(length=64), nullable=False),
        sa.Column("pos_x", sa.Integer(), server_default="0", nullable=False),
        sa.Column("pos_y", sa.Integer(), server_default="0", nullable=False),
        sa.Column(
            "placed_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
    )
    op.create_index("ix_house_furniture_world_id", "house_furniture", ["world_id"])


def downgrade() -> None:
    op.drop_index("ix_house_furniture_world_id", table_name="house_furniture")
    op.drop_table("house_furniture")
    op.drop_index("ix_world_animals_world_id", table_name="world_animals")
    op.drop_table("world_animals")
