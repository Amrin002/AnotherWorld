"""Keamanan autentikasi: hashing password (Argon2) dan pembuatan/validasi token JWT."""

from datetime import datetime, timedelta, timezone
from typing import Any
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerifyMismatchError
import jwt

from app.config.settings import get_settings

password_hasher = PasswordHasher()


def hash_password(plain_password: str) -> str:
    """Mengubah password teks biasa menjadi hash Argon2 yang aman disimpan di database."""
    return password_hasher.hash(plain_password)


def verify_password(plain_password: str, password_hash: str) -> bool:
    """Memeriksa apakah password yang diketik cocok dengan hash Argon2 di database."""
    try:
        return password_hasher.verify(password_hash, plain_password)
    except (VerifyMismatchError, InvalidHashError):
        return False


def create_access_token(account_id: str) -> str:
    """Membuat token JWT berisi ID akun dan waktu kedaluwarsa (UTC)."""
    settings = get_settings()
    now = datetime.now(timezone.utc)
    expires_at = now + timedelta(minutes=settings.jwt_expire_minutes)

    payload: dict[str, Any] = {
        "sub": account_id,
        "iat": int(now.timestamp()),
        "exp": int(expires_at.timestamp()),
    }
    return jwt.encode(
        payload,
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )


def decode_access_token(token: str) -> str | None:
    """Memvalidasi token JWT dan mengembalikan account_id (`sub`), atau None jika tidak valid."""
    settings = get_settings()
    try:
        payload = jwt.decode(
            token,
            settings.jwt_secret_key,
            algorithms=[settings.jwt_algorithm],
        )
        subject = payload.get("sub")
        return str(subject) if subject else None
    except jwt.PyJWTError:
        return None
