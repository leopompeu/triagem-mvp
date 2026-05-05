from statistics import mean

from app.analyzers.utils import clamp
from app.models.requests import PerfusionAnalysisRequest
from app.models.responses import PerfusionAnalysisResponse


class PerfusionAnalyzer:
    def analyze(self, payload: PerfusionAnalysisRequest) -> PerfusionAnalysisResponse:
        if len(payload.samples) < 2:
            return PerfusionAnalysisResponse(capillaryRefillSeconds=3.5, perfusionQuality=0.2, confidence=0.25)

        brightness = [sample.red * 0.299 + sample.green * 0.587 + sample.blue * 0.114 for sample in payload.samples]
        baseline = max(mean(brightness[: max(1, len(brightness) // 3)]), 1.0)
        target = baseline * 0.92

        refill_timestamp = payload.samples[-1].timestampMs
        for sample, value in zip(payload.samples, brightness):
            if value >= target:
                refill_timestamp = sample.timestampMs
                break

        duration_ms = max(payload.samples[-1].timestampMs - payload.samples[0].timestampMs, 1)
        refill_seconds = clamp((refill_timestamp - payload.samples[0].timestampMs) / 1000.0, 0.2, 8.0)
        variability = (max(brightness) - min(brightness)) / 255.0
        perfusion_quality = clamp(0.35 + variability * 1.8, 0.1, 0.95)
        confidence = clamp(0.3 + min(len(payload.samples) / 12.0, 1.0) * 0.35 + min(duration_ms / 5000.0, 1.0) * 0.15, 0.25, 0.88)

        return PerfusionAnalysisResponse(
            capillaryRefillSeconds=round(refill_seconds, 2),
            perfusionQuality=round(perfusion_quality, 2),
            confidence=round(confidence, 2),
        )
