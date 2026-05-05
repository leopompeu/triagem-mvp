from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_frame_analysis_returns_bounded_values() -> None:
    response = client.post(
        "/analyze/frame",
        json={"sessionId": "s1", "frameBase64": "abc", "timestampMs": 1, "quality": 0.5},
    )
    assert response.status_code == 200
    body = response.json()
    assert 35 <= body["heartRate"] <= 180
    assert 0 <= body["confidence"] <= 1


def test_perfusion_analysis() -> None:
    response = client.post(
        "/analyze/perfusion",
        json={
            "sessionId": "s1",
            "samples": [
                {"timestampMs": 0, "red": 80, "green": 75, "blue": 70},
                {"timestampMs": 1000, "red": 160, "green": 145, "blue": 130},
            ],
        },
    )
    assert response.status_code == 200
    assert response.json()["capillaryRefillSeconds"] >= 0
