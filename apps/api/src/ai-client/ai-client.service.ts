import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { AudioPayloadDto } from '../triage/dto/audio-payload.dto';
import { FramePayloadDto } from '../triage/dto/frame-payload.dto';
import { PerfusionTestDto } from '../triage/dto/perfusion-test.dto';

export interface AiFrameFeatures {
  heartRate: number;
  respiratoryRate: number;
  spo2LowEstimated: boolean;
  skinPerfusionProxy: number;
  facialStress: number;
  confidence: number;
}

export interface AiAudioFeatures {
  transcript: string;
  vocalStress: number;
  breathingDifficulty: number;
  confidence: number;
}

export interface AiPerfusionFeatures {
  capillaryRefillSeconds: number;
  perfusionQuality: number;
  confidence: number;
}

export interface AiSymptomFeatures {
  symptoms: string[];
  primaryComplaint: string;
  confidence: number;
}

@Injectable()
export class AiClientService {
  private readonly logger = new Logger(AiClientService.name);

  constructor(private readonly config: ConfigService) {}

  async analyzeFrame(payload: FramePayloadDto): Promise<AiFrameFeatures> {
    return this.postToAi<AiFrameFeatures>('/analyze/frame', payload, {
      heartRate: 82,
      respiratoryRate: 18,
      spo2LowEstimated: false,
      skinPerfusionProxy: 0.76,
      facialStress: 0.32,
      confidence: 0.45,
    });
  }

  async analyzeAudio(payload: AudioPayloadDto): Promise<AiAudioFeatures> {
    return this.postToAi<AiAudioFeatures>('/analyze/audio', payload, {
      transcript: 'Serviço de IA indisponível; usando fallback local sem transcrição clínica.',
      vocalStress: 0.35,
      breathingDifficulty: 0.25,
      confidence: 0.3,
    });
  }

  async analyzePerfusion(payload: PerfusionTestDto): Promise<AiPerfusionFeatures> {
    return this.postToAi<AiPerfusionFeatures>('/analyze/perfusion', payload, {
      capillaryRefillSeconds: 2.1,
      perfusionQuality: 0.62,
      confidence: 0.35,
    });
  }

  async extractSymptoms(sessionId: string, transcript: string): Promise<AiSymptomFeatures> {
    return this.postToAi<AiSymptomFeatures>(
      '/analyze/symptoms',
      { sessionId, transcript },
      {
        symptoms: this.localSymptomFallback(transcript),
        primaryComplaint: 'Não identificado',
        confidence: 0.35,
      },
    );
  }

  private async postToAi<T>(path: string, body: unknown, fallback: T): Promise<T> {
    const baseUrl = this.config.get<string>('AI_SERVICE_URL', 'http://localhost:8000');
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 3500);
    try {
      const response = await fetch(`${baseUrl}${path}`, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(body),
        signal: controller.signal,
      });

      if (!response.ok) {
        throw new Error(`AI service returned ${response.status}`);
      }

      return (await response.json()) as T;
    } catch (error) {
      this.logger.warn({ message: 'AI service fallback used', path, error: String(error) });
      return fallback;
    } finally {
      clearTimeout(timeout);
    }
  }

  private localSymptomFallback(transcript: string) {
    const normalized = transcript
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .toLowerCase();
    const candidates = [
      ['falta de ar', 'falta de ar'],
      ['dor no peito', 'dor no peito'],
      ['dor de cabeca', 'dor de cabeça'],
      ['dor abdominal', 'dor abdominal'],
      ['tontura', 'tontura'],
      ['desmaio', 'desmaio'],
      ['febre', 'febre'],
      ['nausea', 'náusea'],
      ['vomito', 'vômito'],
      ['sangramento', 'sangramento'],
      ['fraqueza', 'fraqueza'],
      ['tosse', 'tosse'],
      ['palpitacao', 'palpitação'],
    ];
    return candidates.filter(([term]) => normalized.includes(term)).map(([, label]) => label);
  }
}
