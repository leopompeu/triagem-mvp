enum TriageStep {
  start,
  faceCapture,
  audioCapture,
  patientInput,
  perfusionTest,
  analyzing,
  result,
}

enum RiskLevel {
  emergency,
  veryUrgent,
  urgent,
  lessUrgent,
  mild,
}

extension RiskLevelLabel on RiskLevel {
  String get label => switch (this) {
        RiskLevel.emergency => 'Emergência',
        RiskLevel.veryUrgent => 'Muito urgente',
        RiskLevel.urgent => 'Urgente',
        RiskLevel.lessUrgent => 'Pouco urgente',
        RiskLevel.mild => 'Leve',
      };
}
