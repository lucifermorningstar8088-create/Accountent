# Accountent Python services

This folder contains the Python/FastAPI backend for the planned all-Python Android and Windows system. The client migration is in progress; the current service is still a scaffold.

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

The container runs as non-root and includes a health check. Stop it with `docker compose down`.

## Current scope

The current milestone provides service and liveness endpoints only. Supabase authentication/database access, accounting APIs, worker, client apps and synchronization are not implemented yet.

## Security

Database credentials and Supabase server secrets must remain in server-side environment variables or deployment secrets. Never embed service-role keys in Android/Windows builds, logs, or Git. Tenant authorization and RLS must be implemented and tested before real business data is used.

See [../docs/PYTHON_MIGRATION.md](../docs/PYTHON_MIGRATION.md) for the phased migration and acceptance gates.
