# Accountent Python API

FastAPI service for the Android and Windows clients. The Kotlin Multiplatform client remains the app; this folder is the separately deployable Python API.

## Run locally

```bash
cd backend
python -m venv .venv
# Windows: .venv\\Scripts\\activate
# Linux/macOS: source .venv/bin/activate
pip install -e ".[dev]"
uvicorn app.main:app --reload
```

Open `http://127.0.0.1:8000/docs` or check `/health`.

## Run with Docker

From the repository root:

```bash
docker compose up --build -d
docker compose ps
docker compose logs -f api
```

The container runs as a non-root user and includes a health check. Stop it with `docker compose down`.

## Current scope

This first backend milestone provides the service skeleton and liveness endpoints only. It does **not** yet connect to Supabase, authenticate users, read/write accounting records, or perform synchronization. Database credentials must stay in server-side environment variables and must never be embedded in Android/Windows builds or committed to Git.
