import '../domain/triage_enums.dart';
import '../domain/triage_models.dart';

const _unset = Object();

class TriageState {
  const TriageState({
    this.step = TriageStep.start,
    this.sessionId,
    this.patientId,
    this.statusMessage = 'Pronto para iniciar a triagem guiada.',
    this.isBusy = false,
    this.isAudioRecording = false,
    this.audioSampleReady = false,
    this.result,
    this.error,
    this.debugLog = const [],
  });

  final TriageStep step;
  final String? sessionId;
  final String? patientId;
  final String statusMessage;
  final bool isBusy;
  final bool isAudioRecording;
  final bool audioSampleReady;
  final RiskResult? result;
  final String? error;
  final List<String> debugLog;

  TriageState copyWith({
    TriageStep? step,
    String? sessionId,
    String? patientId,
    String? statusMessage,
    bool? isBusy,
    bool? isAudioRecording,
    bool? audioSampleReady,
    RiskResult? result,
    Object? error = _unset,
    List<String>? debugLog,
  }) {
    return TriageState(
      step: step ?? this.step,
      sessionId: sessionId ?? this.sessionId,
      patientId: patientId ?? this.patientId,
      statusMessage: statusMessage ?? this.statusMessage,
      isBusy: isBusy ?? this.isBusy,
      isAudioRecording: isAudioRecording ?? this.isAudioRecording,
      audioSampleReady: audioSampleReady ?? this.audioSampleReady,
      result: result ?? this.result,
      error: identical(error, _unset) ? this.error : error as String?,
      debugLog: debugLog ?? this.debugLog,
    );
  }
}
