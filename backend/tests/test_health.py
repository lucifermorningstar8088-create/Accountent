from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health_is_live_and_does_not_expose_secrets() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "accountent-api",
        "version": "0.1.0",
    }


def test_versioned_health_endpoint() -> None:
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "accountent-api",
        "api_version": "v1",
    }
