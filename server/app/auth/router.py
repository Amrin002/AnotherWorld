"""Endpoint REST untuk Register, Login, dan Cek Profil Akun (/api/v1/auth)."""

from fastapi import APIRouter, Depends, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.auth.dependencies import get_current_account
from app.auth.schemas import (
    AccountPublic,
    AuthResponse,
    LoginRequest,
    RegisterRequest,
)
from app.auth.security import create_access_token, hash_password, verify_password
from app.core.errors import AppError
from app.db.session import get_db
from app.models.account import Account

router = APIRouter(prefix="/api/v1/auth", tags=["Auth"])


@router.post(
    "/register",
    response_model=AuthResponse,
    status_code=status.HTTP_201_CREATED,
)
async def register_account(
    body: RegisterRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    """Mendaftarkan akun baru dengan password ter-hash Argon2 dan langsung memberi token JWT."""
    existing_email = await db.execute(
        select(Account.id).where(func.lower(Account.email) == body.email)
    )
    if existing_email.scalar_one_or_none() is not None:
        raise AppError(
            status_code=409,
            code="EMAIL_ALREADY_EXISTS",
            message="Email ini sudah terdaftar.",
        )

    existing_username = await db.execute(
        select(Account.id).where(func.lower(Account.username) == body.username.lower())
    )
    if existing_username.scalar_one_or_none() is not None:
        raise AppError(
            status_code=409,
            code="USERNAME_ALREADY_EXISTS",
            message="Username ini sudah digunakan pemain lain.",
        )

    account = Account(
        email=body.email,
        username=body.username,
        password_hash=hash_password(body.password),
    )
    db.add(account)
    await db.commit()
    await db.refresh(account)

    token = create_access_token(str(account.id))
    return AuthResponse(
        access_token=token,
        account=AccountPublic.model_validate(account),
    )


@router.post("/login", response_model=AuthResponse)
async def login_account(
    body: LoginRequest,
    db: AsyncSession = Depends(get_db),
) -> AuthResponse:
    """Memverifikasi email & password lalu mengembalikan token JWT."""
    result = await db.execute(
        select(Account).where(func.lower(Account.email) == body.email)
    )
    account = result.scalar_one_or_none()

    # Pesan error dibuat sama untuk email/password salah agar akun tidak bisa ditebak
    if account is None or not verify_password(body.password, account.password_hash):
        raise AppError(
            status_code=401,
            code="INVALID_CREDENTIALS",
            message="Email atau password salah.",
        )

    token = create_access_token(str(account.id))
    return AuthResponse(
        access_token=token,
        account=AccountPublic.model_validate(account),
    )


@router.get("/me", response_model=AccountPublic)
async def get_my_account(
    current_account: Account = Depends(get_current_account),
) -> AccountPublic:
    """Mengembalikan profil akun yang sedang login berdasarkan token JWT."""
    return AccountPublic.model_validate(current_account)
