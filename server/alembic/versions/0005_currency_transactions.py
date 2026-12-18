"""Migrasi 0005: membuat tabel `currency_transactions` (Audit Log Ekonomi Hybrid, Tiket T-012)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision: str = "0005_currency_transactions"
down_revision: Union[str, None] = "0004_farm_plots"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.create_table(
        "currency_transactions",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True, nullable=False),
        sa.Column(
            "world_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("worlds.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "character_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("characters.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("wallet_type", sa.String(length=16), nullable=False),
        sa.Column("delta_gold", sa.Integer(), nullable=False),
        sa.Column("balance_after", sa.Integer(), nullable=False),
        sa.Column("reason", sa.String(length=64), nullable=False),
        sa.Column("reference_code", sa.String(length=64), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.func.now(),
            nullable=False,
        ),
        sa.CheckConstraint(
            "wallet_type IN ('personal', 'household')",
            name="ck_currency_tx_wallet_type",
        ),
    )
    op.create_index("ix_currency_transactions_world_id", "currency_transactions", ["world_id"])
    op.create_index("ix_currency_transactions_character_id", "currency_transactions", ["character_id"])


def downgrade() -> None:
    op.drop_index("ix_currency_transactions_character_id", table_name="currency_transactions")
    op.drop_index("ix_currency_transactions_world_id", table_name="currency_transactions")
    op.drop_table("currency_transactions")
