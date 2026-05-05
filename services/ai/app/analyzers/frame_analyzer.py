from app.analyzers.utils import clamp, image_array_from_base64, stable_unit_interval
from app.models.requests import FrameAnalysisRequest
from app.models.responses import FrameAnalysisResponse


class RppgAnalyzer:
    def estimate_heart_rate(self, payload: FrameAnalysisRequest) -> int:
        # MVP proxy: deterministic estimate bounded to physiologic triage ranges.
        seed = stable_unit_interval(payload.sessionId, payload.timestampMs, len(payload.frameBase64))
        quality_penalty = 1.0 - (payload.quality if payload.quality is not None else 0.55)
        return int(round(68 + seed * 52 + quality_penalty * 12))


class RespirationAnalyzer:
    def estimate_respiratory_rate(self, payload: FrameAnalysisRequest) -> int:
        seed = stable_unit_interval("resp", payload.sessionId, payload.timestampMs)
        return int(round(14 + seed * 14))


class FacialStressAnalyzer:
    def estimate_stress(self, payload: FrameAnalysisRequest) -> float:
        seed = stable_unit_interval("face", payload.sessionId, len(payload.frameBase64))
        return round(clamp(seed * 0.9, 0.05, 0.95), 2)


class FrameAnalyzer:
    def __init__(self) -> None:
        self.rppg = RppgAnalyzer()
        self.respiration = RespirationAnalyzer()
        self.facial_stress = FacialStressAnalyzer()

    def analyze(self, payload: FrameAnalysisRequest) -> FrameAnalysisResponse:
        image = image_array_from_base64(payload.frameBase64)
        quality = payload.quality if payload.quality is not None else (0.65 if image is not None else 0.42)
        heart_rate = self.rppg.estimate_heart_rate(payload)
        respiratory_rate = self.respiration.estimate_respiratory_rate(payload)
        facial_stress = self.facial_stress.estimate_stress(payload)

        if image is not None and image.size > 0:
            mean_color = image.reshape(-1, image.shape[-1]).mean(axis=0)
            skin_perfusion_proxy = float(clamp((mean_color[1] + mean_color[2]) / 510.0, 0.0, 1.0))
        else:
            skin_perfusion_proxy = round(0.45 + stable_unit_interval("skin", payload.sessionId) * 0.35, 2)

        spo2_low_estimated = skin_perfusion_proxy < 0.35 or respiratory_rate > 28
        confidence = round(clamp(0.25 + quality * 0.55 + (0.1 if image is not None else 0), 0.25, 0.9), 2)

        return FrameAnalysisResponse(
            heartRate=heart_rate,
            respiratoryRate=respiratory_rate,
            spo2LowEstimated=spo2_low_estimated,
            skinPerfusionProxy=round(skin_perfusion_proxy, 2),
            facialStress=facial_stress,
            confidence=confidence,
        )
