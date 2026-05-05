from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.analyzers.audio_stress import AudioStressAnalyzer
from app.analyzers.frame_analyzer import FrameAnalyzer
from app.analyzers.perfusion import PerfusionAnalyzer
from app.analyzers.symptoms import SymptomExtractor
from app.models.requests import AudioAnalysisRequest, FrameAnalysisRequest, PerfusionAnalysisRequest, SymptomExtractionRequest
from app.models.responses import (
    AudioAnalysisResponse,
    FrameAnalysisResponse,
    HealthResponse,
    PerfusionAnalysisResponse,
    SymptomExtractionResponse,
)

app = FastAPI(
    title="Serviço de IA para Triagem em Tempo Real",
    version="0.1.0",
    description="Serviço de análise de sinais para triagem indicativa, sem diagnóstico médico.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

frame_analyzer = FrameAnalyzer()
audio_analyzer = AudioStressAnalyzer()
perfusion_analyzer = PerfusionAnalyzer()
symptom_extractor = SymptomExtractor()


@app.get("/health", response_model=HealthResponse)
def health() -> HealthResponse:
    return HealthResponse(status="ok", service="triage-ai")


@app.post("/analyze/frame", response_model=FrameAnalysisResponse)
def analyze_frame(payload: FrameAnalysisRequest) -> FrameAnalysisResponse:
    return frame_analyzer.analyze(payload)


@app.post("/analyze/audio", response_model=AudioAnalysisResponse)
def analyze_audio(payload: AudioAnalysisRequest) -> AudioAnalysisResponse:
    return audio_analyzer.analyze(payload)


@app.post("/analyze/symptoms", response_model=SymptomExtractionResponse)
def analyze_symptoms(payload: SymptomExtractionRequest) -> SymptomExtractionResponse:
    return symptom_extractor.extract(payload)


@app.post("/analyze/perfusion", response_model=PerfusionAnalysisResponse)
def analyze_perfusion(payload: PerfusionAnalysisRequest) -> PerfusionAnalysisResponse:
    return perfusion_analyzer.analyze(payload)
