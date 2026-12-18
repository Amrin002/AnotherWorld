"""Migrasi 0006: membuat tabel `dungeon_progress` dan `dungeon_boss_cooldowns` (Tiket T-017)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0006_dungeon_progress"
down_revision: Union[str, None] = "0005_currency_transactions"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "dungeon_progress",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("dungeon_code", sa.String(length=32), server_default="ancient_depths", nullable=False),
        sa.Column("highest_floor_unlocked", sa.Integer(), server_default="1", nullable=False),
        sa.Column("checkpoint_floor", sa.Integer(), server_default="1", nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.UniqueConstraint("world_id", "dungeon_code", name="uq_dungeon_progress_world_code"),
        sa.CheckConstraint("highest_floor_unlocked >= 1", name="ck_dungeon_highest_floor_pos"),
        sa.CheckConstraint("checkpoint_floor >= 1", name="ck_dungeon_checkpoint_pos"),
    )
    op.create_index("ix_dungeon_progress_world_id", "dungeon_progress", ["world_id"])

    op.create_table(
        "dungeon_boss_cooldowns",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("boss_code", sa.String(length=64), nullable=False),
        sa.Column("last_defeated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("available_at", sa.DateTime(timezone=True), nullable=False),
        sa.UniqueConstraint("world_id", "boss_code", name="uq_dungeon_boss_cooldown_world_boss"),
    )
    op.create_index("ix_dungeon_boss_cooldowns_world_id", "dungeon_boss_cooldowns", ["world_id"])


def downgrade() -> None:
    op.drop_index("ix_dungeon_boss_cooldowns_world_id", table_name="dungeon_boss_cooldowns")
    op.drop_table("dungeon_boss_cooldowns")
    op.drop_index("ix_dungeon_progress_world_id", table_name="dungeon_progress")
    op.drop_table("dungeon_progress")
