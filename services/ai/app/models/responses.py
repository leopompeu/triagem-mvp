from pydantic import BaseModel, Field
from typing import List


class HealthResponse(BaseModel):
    status: str
    service: str


class FrameAnalysisResponse(BaseModel):
    heartRate: int = Field(ge=35, le=180)
    respiratoryRate: int = Field(ge=8, le=40)
    spo2LowEstimated: bool
    skinPerfusionProxy: float = Field(ge=0, le=1)
    facialStress: float = Field(ge=0, le=1)
    confidence: float = Field(ge=0, le=1)


class AudioAnalysisResponse(BaseModel):
    transcript: str
    vocalStress: float = Field(ge=0, le=1)
    breathingDifficulty: float = Field(ge=0, le=1)
    confidence: float = Field(ge=0, le=1)


class SymptomExtractionResponse(BaseModel):
    symptoms: List[str]
    primaryComplaint: str
    confidence: float = Field(ge=0, le=1)


class PerfusionAnalysisResponse(BaseModel):
    capillaryRefillSeconds: float = Field(ge=0, le=10)
    perfusionQuality: float = Field(ge=0, le=1)
    confidence: float = Field(ge=0, le=1)
