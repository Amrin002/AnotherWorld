"""Format error standar sesuai API_SPEC.md agar konsisten dibaca klien Godot."""

from fastapi import Request
from fastapi.responses import JSONResponse


class AppError(Exception):
    """Exception aplikasi dengan HTTP status, kode mesin, dan pesan ramah pengguna."""

    def __init__(self, status_code: int, code: str, message: str) -> None:
        self.status_code = status_code
        self.code = code
        self.message = message
        super().__init__(message)


async def app_error_handler(_request: Request, exc: AppError) -> JSONResponse:
    """Mengubah AppError menjadi JSON standar: {"error": {"code": ..., "message": ...}}."""
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "error": {
                "code": exc.code,
                "message": exc.message,
            }
        },
    )
