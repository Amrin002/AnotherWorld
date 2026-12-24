"""Migrasi 0010: menambahkan kolom `happiness` & `last_fed_at` pada `world_animals` (Tiket I-005)."""

from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = "0010_animal_care_fields"
down_revision: Union[str, None] = "0009_world_quests"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.add_column(
        "world_animals",
        sa.Column("happiness", sa.Integer(), server_default="70", nullable=False),
    )
    op.add_column(
        "world_animals",
        sa.Column("last_fed_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_check_constraint(
        "ck_animal_happiness_range",
        "world_animals",
        "happiness >= 0 AND happiness <= 100",
    )


def downgrade() -> None:
    op.drop_constraint("ck_animal_happiness_range", "world_animals", type_="check")
    op.drop_column("world_animals", "last_fed_at")
    op.drop_column("world_animals", "happiness")
