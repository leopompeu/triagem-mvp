# Real-Time Intelligent Triage MVP - Technical Specification

## 1. System Purpose

This system is an MVP for assisted real-time triage using patient interaction, camera video, audio capture, guided symptom input, and a capillary refill test.

The system does not produce medical diagnosis. It produces an indicative triage level with confidence and explanatory evidence so a human healthcare workflow can prioritize attention.

The triage levels are:

- Emergency
- Very urgent
- Urgent
- Less urgent
- Mild

Why this exists:

- Reduce friction in first-contact triage.
- Collect multimodal signals in less than one minute.
- Provide an explainable first risk estimate instead of a black-box result.
- Keep uncertainty visible through confidence scores and medical disclaimers.

## 2. High-Level Architecture

The system is implemented as a small distributed architecture:

```text
Flutter Web
  -> Socket.IO WebSocket
NestJS API Gateway / Orchestrator
  -> BullMQ / Redis for async analysis
  -> FastAPI AI service for image/audio/perfusion features
  -> AWS S3 for media storage
  -> AWS Rekognition for face identification
  -> AWS Transcribe for speech-to-text job orchestration
  -> PostgreSQL for triage persistence
```

Main components:

- `apps/web`: Flutter Web patient-facing kiosk UI.
- `apps/api`: NestJS API with Fastify, WebSocket gateway, risk engine, persistence, AWS integrations, and queue orchestration.
- `services/ai`: FastAPI service for computer vision, audio, and perfusion analysis.
- `infra/docker-compose.yml`: local orchestration for API, web, AI service, PostgreSQL, and Redis.

Why this architecture:

- WebSocket supports low-latency patient feedback.
- NestJS centralizes orchestration, persistence, AWS calls, and risk decisions.
- Python isolates AI/computer-vision dependencies such as OpenCV, MediaPipe-ready structure, and librosa.
- BullMQ decouples expensive analysis work from WebSocket request handling.
- Direct fallback paths prevent one slow subsystem from freezing the patient flow.

## 3. Patient Flow

The kiosk flow is intentionally step-by-step:

1. Start triage.
2. Capture face image.
3. Record guided audio.
4. Select symptoms and pain information.
5. Run guided perfusion test.
6. Analyze combined signals.
7. Show indicative result with score, confidence, biometrics, and explanation.

Why:

- Patients interact directly with the kiosk, without requiring a professional to operate the UI.
- Each step has one clear task to reduce cognitive load.
- The final result only appears after required patient input and perfusion are completed, preventing premature partial results.

## 4. Frontend Specification

Frontend stack:

- Flutter Web
- Riverpod state management
- `socket_io_client` for realtime communication
- Browser media APIs through `dart:html`
- Feature-first organization under `features/triage`

Important frontend modules:

- `triage_controller.dart`: orchestrates UI state transitions and repository calls.
- `triage_state.dart`: stores current step, session IDs, busy state, audio state, debug log, and current risk result.
- `triage_flow_screen.dart`: renders the guided triage flow and result screen.
- `media_capture_adapter.dart`: handles camera, microphone, MediaRecorder, perfusion samples, and speech-recognition based audio stop logic.
- `triage_socket_client.dart`: manages Socket.IO connection, acknowledgements, status events, errors, and risk updates.
- `camera_preview_panel.dart`: displays live camera preview.

Key UI decisions:

- Audio step does not show camera preview, because camera is not needed and distracts from speaking.
- Video/perfusion steps show a larger live camera preview because positioning is critical.
- Patient input uses dropdowns, chips, and clickable body selection instead of typed text.
- Debug panel is visible in the UI to help inspect stuck steps and backend messages.
- The result screen contains a "Why this verdict?" section with rule-by-rule score explanation.

## 5. Body Part Selector

The body part selector uses an embedded SVG adapted from the path-based body structure of the open-source `vue-body-part-selector` project.

It maps detailed SVG regions into product-level pain locations:

- Head
- Face
- Neck
- Chest
- Abdomen
- Back
- Left arm
- Right arm
- Left leg
- Right leg
- No localized pain

Why:

- A clickable body is faster and less error-prone than typing.
- The SVG path model gives more realistic anatomical segmentation than a hand-drawn widget.
- The selected region is converted into a simple triage feature: `painLocation`.

## 6. Audio Capture Specification

Audio is captured in the browser with `MediaRecorder`.

The patient can stop manually, and the system can auto-stop after 5 seconds without newly recognized words.

Important behavior:

- Auto-stop is not based on microphone volume.
- Auto-stop uses browser `SpeechRecognition` / `webkitSpeechRecognition` when available.
- If speech recognition is unavailable, the flow relies on manual stop or a maximum timeout.
- Audio is sent to the backend as base64 WebM.

Why:

- Raw audio level is unreliable. A quiet speaker or poor microphone can look like silence.
- Word-based detection better matches the actual requirement: stop only when the patient stops saying new words.
- Manual stop remains available for deterministic patient control.

Backend audio processing:

- Audio is uploaded to S3.
- AWS Transcribe job is started.
- The AI service analyzes vocal stress and breathing difficulty.
- Transcript resolution is best-effort and never blocks the final triage indefinitely.

## 7. Video and Image Analysis

The camera is used for:

- Face capture for identification.
- Frame analysis for heart-rate proxy, respiratory-rate proxy, facial stress, skin perfusion proxy, and indirect oxygenation proxy.
- Perfusion test sample capture.

AI frame output:

- `heartRate`
- `respiratoryRate`
- `spo2LowEstimated`
- `skinPerfusionProxy`
- `facialStress`
- `confidence`

Oxygenation estimate:

- The system exposes `oxygenationProxyPercent`.
- This is not a medical SpO2 reading.
- It is derived from image/perfusion color proxy and respiratory signals.
- It is displayed as an image-based estimate.

Why:

- Standard webcams cannot provide clinically reliable oxygen saturation.
- The MVP can still surface indirect signals that may indicate concern.
- The UI labels it as a proxy to avoid false clinical certainty.

## 8. Perfusion Test Specification

The perfusion test is guided in phases:

1. Position fingertip in the live camera preview.
2. Press and hold for 3 seconds.
3. Release.
4. Keep the finger still for 5 seconds.
5. Capture color-return samples.

Frontend captures RGB samples from the center of the camera frame.

Backend processing:

- The API receives sample arrays through WebSocket.
- The API saves a perfusion observation.
- The API now processes perfusion directly instead of waiting behind the BullMQ queue.
- The final risk result is published immediately after perfusion analysis.

Why:

- The user should not be stuck waiting after the last required step.
- Queue backlog or a stuck worker should not block final UI feedback.
- Direct processing is acceptable here because perfusion payloads are small.

## 9. Backend Specification

Backend stack:

- NestJS
- Fastify
- Socket.IO WebSocket gateway
- TypeORM
- PostgreSQL
- BullMQ
- Redis
- AWS SDK v3

Important backend modules:

- `triage.gateway.ts`: WebSocket gateway and acknowledgements.
- `triage.service.ts`: orchestration for session start, frame/audio/input/perfusion ingestion, feature aggregation, and final risk publishing.
- `risk-engine.service.ts`: rule-based risk scoring.
- `ai-client.service.ts`: HTTP client to FastAPI AI service with timeout fallback.
- `s3-storage.service.ts`: media upload to S3.
- `rekognition.service.ts`: face collection search/index flow.
- `transcription.service.ts`: AWS Transcribe job start and best-effort transcript retrieval.
- `patients.service.ts`: patient identity persistence.
- `triage-analysis.processor.ts`: async BullMQ worker for background analysis jobs.

Why:

- The gateway keeps WebSocket payload handling thin.
- The service layer centralizes orchestration and feature aggregation.
- The risk engine remains deterministic and explainable.
- External providers are isolated behind services for future replacement.

## 10. Persistence Model

PostgreSQL entities:

- `patients`
- `triage_sessions`
- `observations`
- `risk_results`

Stored concepts:

- Patient identity from Rekognition external face ID.
- Triage session state and socket ID.
- Raw observations metadata from video, audio, patient input, and perfusion.
- Final or updated risk results with reasons, features, score, confidence, and disclaimer.

Why:

- Observations preserve an audit trail of which signals contributed.
- Risk results can be updated as new evidence arrives.
- Patient/session separation supports future longitudinal triage history.

## 11. AWS Integration

AWS services used:

- S3: stores captured face frames, video frames, and audio payloads.
- Rekognition: identifies or indexes patients in a face collection.
- Transcribe: starts speech-to-text jobs for recorded audio.

Important behavior:

- Local mocks were removed.
- AWS failures return detailed errors to frontend/debug logs.
- Transcribe is best-effort for final result. The result should not freeze while waiting for transcription.

Why:

- The MVP is intended to validate a real end-to-end integration path.
- Media storage in S3 creates a durable reference for analysis and audit.
- Rekognition enables returning-patient matching.
- Transcribe provides real speech-to-text infrastructure, while the system remains resilient if transcription is delayed.

## 12. AI Service Specification

AI service stack:

- FastAPI
- OpenCV-ready image utilities
- MediaPipe-ready project structure
- librosa-ready audio analysis

Implemented analyzers:

- Frame analyzer:
  - heart-rate proxy
  - respiratory-rate proxy
  - facial stress proxy
  - skin perfusion proxy
  - indirect low oxygenation flag

- Audio analyzer:
  - vocal stress
  - breathing difficulty
  - transcript placeholder/fallback path

- Perfusion analyzer:
  - capillary refill seconds
  - perfusion quality
  - confidence

Why:

- Python is better suited for CV/audio libraries.
- The current implementation is deterministic and MVP-friendly.
- The module boundaries allow replacing proxy logic with trained ML models later.

## 13. Risk Engine Specification

The risk engine receives aggregated features and returns:

- `riskLevel`
- `score`
- `confidence`
- `reasons`
- `scoreBreakdown`
- `classificationExplanation`
- `disclaimer`

Current scoring rules:

| Signal | Rule | Points |
| --- | --- | --- |
| Heart rate | `heartRate > 120` | +3 |
| Respiratory rate | `respiratoryRate > 24` | +3 |
| Consciousness | `consciousness == altered` | +5 |
| Pain | `painLevel > 8` | +2 |
| Oxygenation proxy | `spo2LowEstimated == true` | +4 |
| Capillary refill | `capillaryRefillSeconds > 3` | +2 |
| Vocal stress | `vocalStress > 0.75` | +1 |
| Breathing difficulty | `breathingDifficulty > 0.7` | +2 |
| Glucose | `< 70` or `> 300` mg/dL | +2 |

Classification thresholds:

| Score | Classification |
| --- | --- |
| `>= 8` | Emergency |
| `>= 6` | Very urgent |
| `>= 4` | Urgent |
| `>= 2` | Less urgent |
| `< 2` | Mild |

Why:

- Deterministic rules are transparent and easy to validate.
- The score breakdown lets the UI explain exactly why the result was produced.
- Confidence is calculated from feature confidence and signal coverage.
- This avoids presenting the triage result as an opaque diagnosis.

## 14. Final Result UI

The final result displays:

- Triage level color and label.
- Score.
- Confidence.
- Biometrics and patient inputs.
- Audio evidence when available.
- Image-based oxygenation proxy.
- Perfusion measurement.
- Reasons and patient context.
- "Why this verdict?" expandable panel.
- Medical disclaimer.

Why:

- The patient and operator need to understand what happened.
- The system must explain whether risk came from measured signals, reported symptoms, or estimated proxies.
- Clear explanation helps debugging and clinical review.

## 15. Reliability and Debugging

Reliability measures:

- Socket acknowledgements for each triage event.
- Frontend debug panel mirrors important flow events.
- Backend structured logs include session IDs and operation context.
- AI client timeout prevents indefinite waits.
- Perfusion publishes final result directly.
- Partial risk updates are stored but do not end the flow before perfusion.

Why:

- A kiosk cannot silently fail.
- The patient flow must always show the next action or an actionable error.
- Debug traces are necessary while validating real AWS/browser/media behavior.

## 16. Current Known Limitations

Clinical limitations:

- No diagnosis is produced.
- Oxygenation is an image proxy, not a real SpO2 measurement.
- Blood pressure and temperature are not clinically measured.
- Web camera and browser microphone quality affect estimates.
- Audio transcription can lag behind the final triage result.

Technical limitations:

- Browser APIs such as `SpeechRecognition` are not uniformly supported.
- Flutter Web currently uses `dart:html`, so the app is not WebAssembly-compatible.
- AI algorithms are MVP proxies, not validated ML models.
- BullMQ is still used for background jobs, but perfusion is direct to avoid final-step blocking.

## 17. Evolution Path

Recommended next steps:

- Replace proxy analyzers with validated models or calibrated algorithms.
- Add explicit observation timestamps and model versions to persisted observations.
- Add admin/operator dashboard for triage queue review.
- Add retry and dead-letter handling for failed analysis jobs.
- Persist final score breakdown as structured JSON in `risk_results`.
- Add authentication and authorization around staff/admin views.
- Add formal clinical validation before any real medical usage.

