from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(
    title="Accountent API",
    description="Private accounting API for Accountent Android and Windows clients.",
    version="0.1.0",
)

# Production deployments should set an explicit allow-list in a later security
# configuration step. No credentials or business data are returned here.
app.add_middleware(
    CORSMiddleware,
    allow_origins=[],
    allow_credentials=False,
    allow_methods=["GET"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.get("/health", tags=["system"])
def health() -> dict[str, str]:
    """Container liveness check; does not expose secrets or business data."""
    return {"status": "ok", "service": "accountent-api", "version": app.version}


@app.get("/api/v1/health", tags=["system"])
def api_health() -> dict[str, str]:
    """Versioned health endpoint for mobile and desktop clients."""
    return {"status": "ok", "service": "accountent-api", "api_version": "v1"}
