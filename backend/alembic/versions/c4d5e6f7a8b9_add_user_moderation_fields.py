"""add_user_moderation_fields

Revision ID: c4d5e6f7a8b9
Revises: b3c4d5e6f7a8
Create Date: 2026-12-24 20:55:00.000000

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c4d5e6f7a8b9'
down_revision: Union[str, Sequence[str], None] = 'b3c4d5e6f7a8'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Add non-destructive account status, flagging, suspension, and soft-deletion fields to users."""
    op.add_column(
        'users',
        sa.Column(
            'account_status',
            sa.Enum('active', 'suspended', 'deleted', name='account_status_enum'),
            server_default='active',
            nullable=False,
        ),
    )
    op.add_column(
        'users',
        sa.Column('is_flagged', sa.Boolean(), server_default='0', nullable=False),
    )
    op.add_column('users', sa.Column('flag_reason', sa.Text(), nullable=True))
    op.add_column('users', sa.Column('flagged_at', sa.DateTime(), nullable=True))
    op.add_column('users', sa.Column('suspended_reason', sa.Text(), nullable=True))
    op.add_column('users', sa.Column('suspended_at', sa.DateTime(), nullable=True))
    op.add_column('users', sa.Column('deleted_at', sa.DateTime(), nullable=True))
    op.add_column('users', sa.Column('deletion_reason', sa.Text(), nullable=True))

    # Align account_status for any pre-existing inactive accounts without deleting data.
    op.execute(
        "UPDATE users SET account_status = 'suspended' WHERE is_active = 0"
    )


def downgrade() -> None:
    """Remove moderation columns while preserving all existing user records."""
    op.drop_column('users', 'deletion_reason')
    op.drop_column('users', 'deleted_at')
    op.drop_column('users', 'suspended_at')
    op.drop_column('users', 'suspended_reason')
    op.drop_column('users', 'flagged_at')
    op.drop_column('users', 'flag_reason')
    op.drop_column('users', 'is_flagged')
    op.drop_column('users', 'account_status')
