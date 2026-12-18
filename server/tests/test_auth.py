"""Unit test untuk hashing password, JWT, dan endpoint autentikasi (Tiket T-002)."""

from datetime import datetime, timezone
import uuid
import pytest
from httpx import ASGITransport, AsyncClient

from app.auth.dependencies import get_current_account
from app.auth.security import (
    create_access_token,
    decode_access_token,
    hash_password,
    verify_password,
)
from app.main import app
from app.models.account import Account


def test_password_hashing_and_verification() -> None:
    """Password ter-hash tidak sama dengan teks polos dan hanya cocok dengan password asli."""
    hashed = hash_password("rahasia_isekai_123")
    assert hashed != "rahasia_isekai_123"
    assert verify_password("rahasia_isekai_123", hashed) is True
    assert verify_password("password_salah", hashed) is False


def test_jwt_create_and_decode() -> None:
    """Token JWT mengembalikan account_id asli dan menolak token rusak."""
    account_id = str(uuid.uuid4())
    token = create_access_token(account_id)
    assert decode_access_token(token) == account_id
    assert decode_access_token("token.tidak.valid") is None


@pytest.mark.asyncio
async def test_me_requires_token() -> None:
    """Endpoint /api/v1/auth/me menolak request tanpa token dengan format error standar."""
    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as client:
        response = await client.get("/api/v1/auth/me")

    assert response.status_code == 401
    body = response.json()
    assert body["error"]["code"] == "UNAUTHORIZED"


@pytest.mark.asyncio
async def test_me_returns_account_when_authenticated() -> None:
    """Endpoint /api/v1/auth/me mengembalikan profil akun jika autentikasi berhasil."""
    fake_account = Account(
        id=uuid.uuid4(),
        email="aoi@example.com",
        username="Aoi",
        password_hash="hashed",
        created_at=datetime.now(timezone.utc),
    )

    app.dependency_overrides[get_current_account] = lambda: fake_account
    try:
        transport = ASGITransport(app=app)
        async with AsyncClient(transport=transport, base_url="http://test") as client:
            response = await client.get("/api/v1/auth/me")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    body = response.json()
    assert body["username"] == "Aoi"
    assert body["email"] == "aoi@example.com"
    assert "password_hash" not in body
