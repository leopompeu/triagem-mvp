import 'triage_enums.dart';

class PatientInput {
  const PatientInput({
    required this.painLevel,
    required this.chiefComplaint,
    required this.evolutionTime,
    required this.relevantHistory,
    required this.painLocation,
    required this.painLocations,
    this.glucoseMgDl,
    this.consciousness = 'alert',
  });

  final int painLevel;
  final String chiefComplaint;
  final String evolutionTime;
  final List<String> relevantHistory;
  final String painLocation;
  final List<String> painLocations;
  final int? glucoseMgDl;
  final String consciousness;

  Map<String, dynamic> toJson(String sessionId) => {
        'sessionId': sessionId,
        'painLevel': painLevel,
        'chiefComplaint': chiefComplaint,
        'evolutionTime': evolutionTime,
        'relevantHistory': relevantHistory,
        'painLocation': painLocation,
        'painLocations': painLocations,
        'glucoseMgDl': glucoseMgDl,
        'consciousness': consciousness,
      };
}

class RiskResult {
  const RiskResult({
    required this.riskLevel,
    required this.score,
    required this.confidence,
    required this.reasons,
    required this.scoreBreakdown,
    required this.classificationExplanation,
    required this.disclaimer,
    required this.features,
  });

  final RiskLevel riskLevel;
  final int score;
  final double confidence;
  final List<String> reasons;
  final List<RiskScoreBreakdownItem> scoreBreakdown;
  final String classificationExplanation;
  final String disclaimer;
  final Map<String, dynamic> features;

  factory RiskResult.fromJson(Map<String, dynamic> json) {
    return RiskResult(
      riskLevel: _parseRiskLevel(json['riskLevel'] as String? ?? 'MILD'),
      score: (json['score'] as num? ?? 0).toInt(),
      confidence: (json['confidence'] as num? ?? 0.25).toDouble(),
      reasons: (json['reasons'] as List<dynamic>? ?? const [])
          .map((reason) => reason.toString())
          .toList(),
      scoreBreakdown: (json['scoreBreakdown'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => RiskScoreBreakdownItem.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      classificationExplanation: json['classificationExplanation'] as String? ?? 'Classificação calculada pelas regras de score disponíveis.',
      disclaimer: json['disclaimer'] as String? ??
          'Resultado apenas indicativo de triagem. Este sistema não fornece diagnóstico médico.',
      features: Map<String, dynamic>.from(json['features'] as Map? ?? const {}),
    );
  }

  static RiskLevel _parseRiskLevel(String value) => switch (value) {
        'EMERGENCY' => RiskLevel.emergency,
        'VERY_URGENT' => RiskLevel.veryUrgent,
        'URGENT' => RiskLevel.urgent,
        'LESS_URGENT' => RiskLevel.lessUrgent,
        _ => RiskLevel.mild,
      };
}

class RiskScoreBreakdownItem {
  const RiskScoreBreakdownItem({
    required this.label,
    required this.points,
    required this.triggered,
    required this.observedValue,
    required this.explanation,
  });

  final String label;
  final int points;
  final bool triggered;
  final String observedValue;
  final String explanation;

  factory RiskScoreBreakdownItem.fromJson(Map<String, dynamic> json) {
    return RiskScoreBreakdownItem(
      label: json['label']?.toString() ?? 'Regra',
      points: (json['points'] as num? ?? 0).toInt(),
      triggered: json['triggered'] == true,
      observedValue: json['observedValue']?.toString() ?? 'Não informado',
      explanation: json['explanation']?.toString() ?? '',
    );
  }
}
