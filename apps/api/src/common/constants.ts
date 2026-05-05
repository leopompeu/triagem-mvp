export const TRIAGE_QUEUE = 'triage-analysis';

export const TRIAGE_EVENTS = {
  START: 'triage:start',
  FRAME: 'triage:frame',
  AUDIO: 'triage:audio',
  PATIENT_INPUT: 'triage:patient-input',
  PERFUSION_TEST: 'triage:perfusion-test',
  RISK_UPDATE: 'triage:risk-update',
  STATUS: 'triage:status',
  ERROR: 'triage:error',
} as const;

export const MEDICAL_DISCLAIMER =
  'Resultado apenas indicativo de triagem. Este sistema não fornece diagnóstico médico e não substitui avaliação profissional de saúde.';
