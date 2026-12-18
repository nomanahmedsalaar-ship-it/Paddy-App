"""HTTP application entry point for Paddy App."""
from __future__ import annotations

from fastapi import FastAPI, HTTPException

from paddy_app import __version__
from paddy_app.database import check_database

app = FastAPI(
    title="Paddy App API",
    version=__version__,
    description="Backend foundation for Paddy App — Digital Munshi.",
)


@app.get("/healthz", tags=["operations"])
def health() -> dict[str, str]:
    """Process liveness only; does not imply database readiness."""
    return {"status": "ok", "service": "paddy-app-api", "version": __version__}


@app.get("/readyz", tags=["operations"])
def readiness() -> dict[str, str]:
    """Report ready only when the configured PostgreSQL database responds."""
    try:
        check_database()
    except Exception as exc:
        # Do not leak connection strings, hostnames, or database error details.
        raise HTTPException(
            status_code=503,
            detail="Database is not ready",
        ) from exc
    return {"status": "ready", "database": "connected"}
