import { ConsciousnessState } from '../../common/types';

export interface AggregatedTriageFeatures {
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
  audioTranscriptionJobName?: string;
  featureConfidence: number[];
}
