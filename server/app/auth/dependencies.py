"""Dependency FastAPI untuk melindungi endpoint yang membutuhkan login (JWT)."""

import uuid
from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.security import decode_access_token
from app.core.errors import AppError
from app.db.session import get_db
from app.models.account import Account

bearer_scheme = HTTPBearer(auto_error=False)


async def get_current_account(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: AsyncSession = Depends(get_db),
) -> Account:
    """Membaca header Authorization: Bearer <token> dan mengembalikan akun yang sedang login."""
    if credentials is None or not credentials.credentials:
        raise AppError(
            status_code=401,
            code="UNAUTHORIZED",
            message="Token autentikasi diperlukan.",
        )

    account_id_str = decode_access_token(credentials.credentials)
    if not account_id_str:
        raise AppError(
            status_code=401,
            code="INVALID_TOKEN",
            message="Token tidak valid atau sudah kedaluwarsa.",
        )

    try:
        account_uuid = uuid.UUID(account_id_str)
    except ValueError as exc:
        raise AppError(
            status_code=401,
            code="INVALID_TOKEN",
            message="Format token tidak valid.",
        ) from exc

    result = await db.execute(select(Account).where(Account.id == account_uuid))
    account = result.scalar_one_or_none()
    if account is None:
        raise AppError(
            status_code=401,
            code="ACCOUNT_NOT_FOUND",
            message="Akun tidak ditemukan.",
        )

    return account
