"""Migrasi 0002: membuat tabel `worlds`, `world_memberships`, dan `characters` (Tiket T-003)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0002_create_worlds_and_characters"
down_revision: Union[str, None] = "0001_create_accounts"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "worlds",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column("name", sa.String(length=64), nullable=False),
        sa.Column("invite_code", sa.String(length=16), nullable=False),
        sa.Column("household_gold", sa.Integer(), server_default="0", nullable=False),
        sa.Column("house_level", sa.Integer(), server_default="1", nullable=False),
        sa.Column("farm_level", sa.Integer(), server_default="1", nullable=False),
        sa.Column("day_length_minutes", sa.Integer(), server_default="60", nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("NOW()"),
            nullable=False,
        ),
        sa.CheckConstraint("household_gold >= 0", name="ck_worlds_household_gold_non_neg"),
        sa.CheckConstraint("day_length_minutes > 0", name="ck_worlds_day_length_pos"),
    )
    op.create_index("ix_worlds_invite_code", "worlds", ["invite_code"], unique=True)

    op.create_table(
        "world_memberships",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "account_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("accounts.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("role", sa.String(length=16), nullable=False),
        sa.Column(
            "joined_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("NOW()"),
            nullable=False,
        ),
        sa.UniqueConstraint("world_id", "account_id", name="uq_world_memberships_world_account"),
        sa.CheckConstraint("role IN ('owner', 'member')", name="ck_world_memberships_role"),
    )
    op.create_index("ix_world_memberships_world_id", "world_memberships", ["world_id"])
    op.create_index("ix_world_memberships_account_id", "world_memberships", ["account_id"])

    op.create_table(
        "characters",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "account_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("accounts.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("name", sa.String(length=32), nullable=False),
        sa.Column(
            "customization",
            postgresql.JSONB(astext_type=sa.Text()),
            server_default=sa.text("'{}'::jsonb"),
            nullable=False,
        ),
        sa.Column("level", sa.Integer(), server_default="1", nullable=False),
        sa.Column("exp", sa.Integer(), server_default="0", nullable=False),
        sa.Column("stat_points", sa.Integer(), server_default="0", nullable=False),
        sa.Column("str", sa.Integer(), server_default="5", nullable=False),
        sa.Column("vit", sa.Integer(), server_default="5", nullable=False),
        sa.Column("agi", sa.Integer(), server_default="5", nullable=False),
        sa.Column("int_stat", sa.Integer(), server_default="5", nullable=False),
        sa.Column("luk", sa.Integer(), server_default="5", nullable=False),
        sa.Column("current_hp", sa.Integer(), server_default="170", nullable=False),
        sa.Column("personal_gold", sa.Integer(), server_default="100", nullable=False),
        sa.Column(
            "current_region",
            sa.String(length=32),
            server_default="greenvale_village",
            nullable=False,
        ),
        sa.Column("pos_x", sa.Float(), server_default="120.0", nullable=False),
        sa.Column("pos_y", sa.Float(), server_default="120.0", nullable=False),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("NOW()"),
            nullable=False,
        ),
        sa.UniqueConstraint("world_id", "account_id", name="uq_characters_world_account"),
        sa.CheckConstraint("level BETWEEN 1 AND 50", name="ck_characters_level_range"),
        sa.CheckConstraint("exp >= 0", name="ck_characters_exp_non_neg"),
        sa.CheckConstraint("stat_points >= 0", name="ck_characters_stat_points_non_neg"),
        sa.CheckConstraint("current_hp >= 0", name="ck_characters_hp_non_neg"),
        sa.CheckConstraint("personal_gold >= 0", name="ck_characters_gold_non_neg"),
    )
    op.create_index("ix_characters_world_id", "characters", ["world_id"])
    op.create_index("ix_characters_account_id", "characters", ["account_id"])


def downgrade() -> None:
    op.drop_index("ix_characters_account_id", table_name="characters")
    op.drop_index("ix_characters_world_id", table_name="characters")
    op.drop_table("characters")

    op.drop_index("ix_world_memberships_account_id", table_name="world_memberships")
    op.drop_index("ix_world_memberships_world_id", table_name="world_memberships")
    op.drop_table("world_memberships")

    op.drop_index("ix_worlds_invite_code", table_name="worlds")
    op.drop_table("worlds")
