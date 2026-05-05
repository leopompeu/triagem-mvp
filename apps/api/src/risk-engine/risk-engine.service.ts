import { Injectable } from '@nestjs/common';
import { MEDICAL_DISCLAIMER } from '../common/constants';
import { ConsciousnessState, RiskLevel } from '../common/types';

export interface RiskFeatures {
  heartRate?: number;
  respiratoryRate?: number;
  consciousness?: ConsciousnessState;
  painLevel?: number;
  spo2LowEstimated?: boolean;
  skinPerfusionProxy?: number;
  oxygenationProxyPercent?: number;
  capillaryRefillSeconds?: number;
  vocalStress?: number;
  breathingDifficulty?: number;
  glucoseMgDl?: number;
  chiefComplaint?: string;
  evolutionTime?: string;
  relevantHistory?: string[];
  painLocation?: string;
  painLocations?: string[];
  audioTranscript?: string;
  audioSymptoms?: string[];
  audioSampleStatus?: string;
  featureConfidence?: number[];
}

export interface RiskEngineResult {
  riskLevel: RiskLevel;
  score: number;
  confidence: number;
  reasons: string[];
  scoreBreakdown: RiskScoreBreakdownItem[];
  classificationExplanation: string;
  disclaimer: string;
}

export interface RiskScoreBreakdownItem {
  label: string;
  points: number;
  triggered: boolean;
  observedValue?: string;
  explanation: string;
}

@Injectable()
export class RiskEngineService {
  evaluate(features: RiskFeatures): RiskEngineResult {
    const scoreBreakdown: RiskScoreBreakdownItem[] = [];
    const reasons: string[] = [];
    const patientContext = this.patientContext(features);

    if (features.heartRate !== undefined && features.heartRate > 120) {
      reasons.push('Frequência cardíaca estimada acima de 120 bpm.');
    }
    scoreBreakdown.push({
      label: 'Frequência cardíaca estimada',
      points: features.heartRate !== undefined && features.heartRate > 120 ? 3 : 0,
      triggered: features.heartRate !== undefined && features.heartRate > 120,
      observedValue: features.heartRate === undefined ? 'Não informado' : `${features.heartRate} bpm`,
      explanation: 'Acima de 120 bpm soma 3 pontos.',
    });

    if (features.respiratoryRate !== undefined && features.respiratoryRate > 24) {
      reasons.push('Frequência respiratória estimada acima de 24 irpm.');
    }
    scoreBreakdown.push({
      label: 'Frequência respiratória estimada',
      points: features.respiratoryRate !== undefined && features.respiratoryRate > 24 ? 3 : 0,
      triggered: features.respiratoryRate !== undefined && features.respiratoryRate > 24,
      observedValue: features.respiratoryRate === undefined ? 'Não informado' : `${features.respiratoryRate} irpm`,
      explanation: 'Acima de 24 irpm soma 3 pontos.',
    });

    if (features.consciousness === 'altered') {
      reasons.push('Estado de consciência relatado ou estimado como alterado.');
    }
    scoreBreakdown.push({
      label: 'Estado de consciência',
      points: features.consciousness === 'altered' ? 5 : 0,
      triggered: features.consciousness === 'altered',
      observedValue: features.consciousness ?? 'Não informado',
      explanation: 'Consciência alterada soma 5 pontos.',
    });

    if (features.painLevel !== undefined && features.painLevel > 8) {
      reasons.push('Paciente relatou dor intensa.');
    }
    scoreBreakdown.push({
      label: 'Dor informada',
      points: features.painLevel !== undefined && features.painLevel > 8 ? 2 : 0,
      triggered: features.painLevel !== undefined && features.painLevel > 8,
      observedValue: features.painLevel === undefined ? 'Não informado' : `${features.painLevel}/10`,
      explanation: 'Dor acima de 8/10 soma 2 pontos.',
    });

    if (features.spo2LowEstimated) {
      reasons.push('Sinal indireto sugere possível baixa saturação de oxigênio.');
    }
    scoreBreakdown.push({
      label: 'Sinal indireto de baixa saturação',
      points: features.spo2LowEstimated ? 4 : 0,
      triggered: Boolean(features.spo2LowEstimated),
      observedValue: this.oxygenationObservedValue(features),
      explanation: 'Sinal indireto positivo soma 4 pontos.',
    });

    if (features.capillaryRefillSeconds !== undefined && features.capillaryRefillSeconds > 3) {
      reasons.push('Teste indireto de enchimento capilar sugere perfusão retardada.');
    }
    scoreBreakdown.push({
      label: 'Enchimento capilar estimado',
      points: features.capillaryRefillSeconds !== undefined && features.capillaryRefillSeconds > 3 ? 2 : 0,
      triggered: features.capillaryRefillSeconds !== undefined && features.capillaryRefillSeconds > 3,
      observedValue: features.capillaryRefillSeconds === undefined ? 'Não informado' : `${features.capillaryRefillSeconds}s`,
      explanation: 'Acima de 3 segundos soma 2 pontos.',
    });

    if (features.vocalStress !== undefined && features.vocalStress > 0.75) {
      reasons.push('Sinal de voz sugere estresse elevado.');
    }
    scoreBreakdown.push({
      label: 'Estresse vocal estimado',
      points: features.vocalStress !== undefined && features.vocalStress > 0.75 ? 1 : 0,
      triggered: features.vocalStress !== undefined && features.vocalStress > 0.75,
      observedValue: features.vocalStress === undefined ? 'Não informado' : `${Math.round(features.vocalStress * 100)}%`,
      explanation: 'Acima de 75% soma 1 ponto.',
    });

    if (features.breathingDifficulty !== undefined && features.breathingDifficulty > 0.7) {
      reasons.push('Sinal de áudio sugere possível dificuldade respiratória.');
    }
    scoreBreakdown.push({
      label: 'Dificuldade respiratória no áudio',
      points: features.breathingDifficulty !== undefined && features.breathingDifficulty > 0.7 ? 2 : 0,
      triggered: features.breathingDifficulty !== undefined && features.breathingDifficulty > 0.7,
      observedValue: features.breathingDifficulty === undefined ? 'Não informado' : `${Math.round(features.breathingDifficulty * 100)}%`,
      explanation: 'Acima de 70% soma 2 pontos.',
    });

    if (this.hasUnsafeGlucose(features.glucoseMgDl)) {
      reasons.push('Glicemia informada está fora de uma faixa comum de segurança.');
    }
    scoreBreakdown.push({
      label: 'Glicemia informada',
      points: this.hasUnsafeGlucose(features.glucoseMgDl) ? 2 : 0,
      triggered: this.hasUnsafeGlucose(features.glucoseMgDl),
      observedValue: Number.isFinite(features.glucoseMgDl) ? `${features.glucoseMgDl} mg/dL` : 'Não informado',
      explanation: 'Abaixo de 70 ou acima de 300 mg/dL soma 2 pontos.',
    });

    const score = scoreBreakdown.reduce((sum, item) => sum + item.points, 0);

    return {
      riskLevel: this.classify(score),
      score,
      confidence: this.calculateConfidence(features),
      reasons: [
        ...patientContext,
        ...(reasons.length > 0 ? reasons : ['Nenhuma regra de alto risco foi acionada com os sinais disponíveis.']),
      ],
      scoreBreakdown,
      classificationExplanation: this.classificationExplanation(score),
      disclaimer: MEDICAL_DISCLAIMER,
    };
  }

  private classify(score: number): RiskLevel {
    if (score >= 8) return 'EMERGENCY';
    if (score >= 6) return 'VERY_URGENT';
    if (score >= 4) return 'URGENT';
    if (score >= 2) return 'LESS_URGENT';
    return 'MILD';
  }

  private hasUnsafeGlucose(value: number | undefined) {
    return Number.isFinite(value) && (value! < 70 || value! > 300);
  }

  private oxygenationObservedValue(features: RiskFeatures) {
    if (features.oxygenationProxyPercent !== undefined) {
      return `${features.oxygenationProxyPercent}% estimado por imagem; baixa saturação: ${features.spo2LowEstimated ? 'Sim' : 'Não'}`;
    }

    if (features.spo2LowEstimated !== undefined) {
      return features.spo2LowEstimated ? 'Sim' : 'Não';
    }

    return 'Não informado';
  }

  private classificationExplanation(score: number): string {
    if (score >= 8) return `Pontuação ${score}: classificada como Emergência porque o score foi maior ou igual a 8.`;
    if (score >= 6) return `Pontuação ${score}: classificada como Muito Urgente porque o score ficou entre 6 e 7.`;
    if (score >= 4) return `Pontuação ${score}: classificada como Urgente porque o score ficou entre 4 e 5.`;
    if (score >= 2) return `Pontuação ${score}: classificada como Pouco Urgente porque o score ficou entre 2 e 3.`;
    return `Pontuação ${score}: classificada como Leve porque o score ficou abaixo de 2.`;
  }

  private calculateConfidence(features: RiskFeatures): number {
    const explicit = features.featureConfidence?.filter((value) => Number.isFinite(value));
    const signalCount = [
      features.heartRate,
      features.respiratoryRate,
      features.consciousness,
      features.painLevel,
      features.capillaryRefillSeconds,
      features.vocalStress,
      features.breathingDifficulty,
      features.glucoseMgDl,
    ].filter((value) => value !== undefined && value !== 'unknown').length;

    const signalCoverage = Math.min(signalCount / 8, 1);
    const explicitConfidence = explicit?.length
      ? explicit.reduce((sum, value) => sum + value, 0) / explicit.length
      : 0.55;

    return Number(Math.max(0.25, Math.min(0.95, explicitConfidence * 0.7 + signalCoverage * 0.3)).toFixed(2));
  }

  private patientContext(features: RiskFeatures): string[] {
    const context: string[] = [];

    if (features.chiefComplaint?.trim()) {
      context.push(`Sintoma principal informado: ${features.chiefComplaint.trim()}.`);
    }

    if (features.evolutionTime?.trim()) {
      context.push(`Tempo de evolução informado: ${features.evolutionTime.trim()}.`);
    }

    const painLocations = features.painLocations?.map((item) => item.trim()).filter(Boolean);
    if (painLocations?.length) {
      context.push(`Locais de dor informados: ${painLocations.join(', ')}.`);
    } else if (features.painLocation?.trim()) {
      context.push(`Local principal da dor informado: ${features.painLocation.trim()}.`);
    }

    const history = features.relevantHistory?.map((item) => item.trim()).filter(Boolean);
    if (history?.length) {
      context.push(`Histórico relevante informado: ${history.join(', ')}.`);
    }

    const audioSymptoms = features.audioSymptoms?.map((item) => item.trim()).filter(Boolean);
    if (audioSymptoms?.length) {
      context.push(`Sintomas citados no áudio: ${audioSymptoms.join(', ')}.`);
    }

    if (features.audioSampleStatus?.trim()) {
      context.push(features.audioSampleStatus.trim());
    }

    if (features.audioTranscript?.trim()) {
      context.push(`Resumo/transcrição do áudio: ${features.audioTranscript.trim()}.`);
    }

    return context;
  }
}
