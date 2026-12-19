"""Migrasi 0009: membuat tabel `world_quests` (Tiket T-019)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0009_world_quests"
down_revision: Union[str, None] = "0008_animals_and_housing"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "world_quests",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("quest_code", sa.String(length=64), nullable=False),
        sa.Column("status", sa.String(length=16), server_default="active", nullable=False),
        sa.Column(
            "started_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("world_id", "quest_code", name="uq_world_quest_code"),
        sa.CheckConstraint("status IN ('active', 'completed')", name="ck_world_quest_status"),
    )
    op.create_index("ix_world_quests_world_id", "world_quests", ["world_id"])


def downgrade() -> None:
    op.drop_index("ix_world_quests_world_id", table_name="world_quests")
    op.drop_table("world_quests")
