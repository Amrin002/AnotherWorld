"""Pengujian dasar untuk endpoint /health (Tiket T-001)."""

from unittest.mock import AsyncMock, patch
import pytest
from httpx import ASGITransport, AsyncClient

from app.main import app


@pytest.mark.asyncio
async def test_health_endpoint_when_db_connected() -> None:
    """Memastikan /health mengembalikan status ok saat PostgreSQL terhubung."""
    with patch("app.main.check_db_connection", new=AsyncMock(return_value=True)):
        transport = ASGITransport(app=app)
        async with AsyncClient(transport=transport, base_url="http://test") as client:
            response = await client.get("/health")

    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["database"] == "connected"


@pytest.mark.asyncio
async def test_health_endpoint_when_db_disconnected() -> None:
    """Memastikan /health tetap merespons dengan status degraded jika DB mati."""
    with patch("app.main.check_db_connection", new=AsyncMock(return_value=False)):
        transport = ASGITransport(app=app)
        async with AsyncClient(transport=transport, base_url="http://test") as client:
            response = await client.get("/health")

    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "degraded"
    assert body["database"] == "disconnected"
