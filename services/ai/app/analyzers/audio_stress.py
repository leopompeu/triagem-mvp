from app.analyzers.utils import clamp, decode_base64_bytes, signal_energy, stable_unit_interval
from app.models.requests import AudioAnalysisRequest
from app.models.responses import AudioAnalysisResponse


class AudioStressAnalyzer:
    def analyze(self, payload: AudioAnalysisRequest) -> AudioAnalysisResponse:
        raw = decode_base64_bytes(payload.audioBase64)
        energy = clamp(signal_energy(raw), 0.0, 1.0)
        seed = stable_unit_interval(payload.sessionId, payload.timestampMs, len(raw))

        try:
            import librosa  # type: ignore

            librosa_available = librosa is not None
        except Exception:
            librosa_available = False

        vocal_stress = clamp(energy * 0.55 + seed * 0.35, 0.05, 0.95)
        breathing_difficulty = clamp((1.0 - energy) * 0.2 + seed * 0.55, 0.05, 0.95)
        confidence = clamp(0.38 + min(len(raw) / 24000.0, 1.0) * 0.32 + (0.12 if librosa_available else 0), 0.25, 0.88)

        return AudioAnalysisResponse(
            transcript="A transcrição de fala é processada pelo provedor configurado no serviço principal.",
            vocalStress=round(vocal_stress, 2),
            breathingDifficulty=round(breathing_difficulty, 2),
            confidence=round(confidence, 2),
        )
