"""Migrasi 0004: membuat tabel `farm_plots` (Shared Farming UTC Offline, Tiket T-011)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0004_farm_plots"
down_revision: Union[str, None] = "0003_inventory_and_equipment"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "farm_plots",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("grid_x", sa.Integer(), nullable=False),
        sa.Column("grid_y", sa.Integer(), nullable=False),
        sa.Column("crop_code", sa.String(length=32), nullable=True),
        sa.Column("planted_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("watered_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("ready_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.UniqueConstraint("world_id", "grid_x", "grid_y", name="uq_farm_plot_world_grid"),
        sa.CheckConstraint("grid_x >= 0 AND grid_x < 6", name="ck_farm_grid_x_range"),
        sa.CheckConstraint("grid_y >= 0 AND grid_y < 3", name="ck_farm_grid_y_range"),
    )
    op.create_index("ix_farm_plots_world_id", "farm_plots", ["world_id"])


def downgrade() -> None:
    op.drop_index("ix_farm_plots_world_id", table_name="farm_plots")
    op.drop_table("farm_plots")
