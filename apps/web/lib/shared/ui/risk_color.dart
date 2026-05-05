import 'package:flutter/material.dart';

import '../../features/triage/domain/triage_enums.dart';

class RiskColor {
  static Color forLevel(RiskLevel level) => switch (level) {
        RiskLevel.emergency => const Color(0xFFB91C1C),
        RiskLevel.veryUrgent => const Color(0xFFDC2626),
        RiskLevel.urgent => const Color(0xFFF59E0B),
        RiskLevel.lessUrgent => const Color(0xFF2563EB),
        RiskLevel.mild => const Color(0xFF16A34A),
      };
}
