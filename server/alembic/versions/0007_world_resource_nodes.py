"""Migrasi 0007: membuat tabel `world_resource_nodes` (Tiket T-013)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0007_world_resource_nodes"
down_revision: Union[str, None] = "0006_dungeon_progress"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "world_resource_nodes",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("region", sa.String(length=32), nullable=False),
        sa.Column("node_key", sa.String(length=64), nullable=False),
        sa.Column("resource_code", sa.String(length=64), nullable=False),
        sa.Column("last_harvested_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("respawn_at", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("world_id", "region", "node_key", name="uq_resource_node_world_key"),
    )
    op.create_index("ix_world_resource_nodes_world_id", "world_resource_nodes", ["world_id"])


def downgrade() -> None:
    op.drop_index("ix_world_resource_nodes_world_id", table_name="world_resource_nodes")
    op.drop_table("world_resource_nodes")
