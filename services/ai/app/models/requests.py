from pydantic import BaseModel, Field
from typing import List, Optional


class FrameAnalysisRequest(BaseModel):
    sessionId: str
    frameBase64: str = Field(min_length=1)
    timestampMs: int
    quality: Optional[float] = Field(default=None, ge=0, le=1)


class AudioAnalysisRequest(BaseModel):
    sessionId: str
    audioBase64: str = Field(min_length=1)
    timestampMs: int
    mimeType: Optional[str] = None


class SymptomExtractionRequest(BaseModel):
    sessionId: str
    transcript: str = Field(min_length=1)


class PerfusionSample(BaseModel):
    timestampMs: int
    red: float = Field(ge=0, le=255)
    green: float = Field(ge=0, le=255)
    blue: float = Field(ge=0, le=255)


class PerfusionAnalysisRequest(BaseModel):
    sessionId: str
    samples: List[PerfusionSample]
