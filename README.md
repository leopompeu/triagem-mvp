# Real-Time Triage MVP

Indicative, non-diagnostic triage MVP using Flutter Web, NestJS/Fastify, FastAPI, PostgreSQL, Redis/BullMQ, and local AWS mocks.

## Prerequisites

- Node.js 20+
- Python 3.11+
- Flutter 3.22+
- Docker Desktop

## Run locally

```bash
docker compose up -d
npm install
npm --workspace apps/api run start:dev
```

In another terminal:

```bash
cd services/ai
python -m venv .venv
. .venv/Scripts/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

In another terminal:

```bash
cd apps/web
flutter pub get
flutter run -d chrome --web-port 8080
```

Default endpoints:

- Flutter Web: http://localhost:8080
- NestJS API and Socket.IO: http://localhost:3000
- FastAPI AI service: http://localhost:8000
- FastAPI docs: http://localhost:8000/docs

All triage results are indicative only and are not medical diagnoses.
