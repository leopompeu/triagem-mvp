import 'dart:async';

import '../domain/triage_models.dart';
import 'media_capture_adapter.dart';
import 'triage_socket_client.dart';

class TriageRepository {
  TriageRepository(this._socket, this._media);

  final TriageSocketClient _socket;
  final MediaCaptureAdapter _media;

  Stream<RiskResult> get riskUpdates => _socket.riskUpdates;
  Stream<String> get statuses => _socket.statuses;

  Future<Map<String, dynamic>> startSession() async {
    _socket.connect();
    final face = await _media.captureFaceFrame();
    final response = await _socket.start(faceImageBase64: face);
    final sessionId = response['sessionId']?.toString();
    if (sessionId != null) {
      unawaited(_socket.sendFrame(sessionId: sessionId, frameBase64: face).catchError((_) {}));
    }
    return response;
  }

  Future<void> captureAudio(String sessionId) async {
    final audio = await _media.captureAudioPrompt();
    await _socket.sendAudio(sessionId: sessionId, audioBase64: audio);
  }

  Future<String> startAudioRecording() {
    return _media.startAudioRecording();
  }

  void stopAudioRecording() {
    _media.stopAudioRecording();
  }

  Future<void> sendAudio(String sessionId, String audioBase64) {
    return _socket.sendAudio(sessionId: sessionId, audioBase64: audioBase64);
  }

  Future<void> sendPatientInput(PatientInput input, String sessionId) {
    return _socket.sendPatientInput(input.toJson(sessionId));
  }

  Future<void> sendPerfusionTest(String sessionId) async {
    final samples = await _media.capturePerfusionSamples();
    return _socket.sendPerfusionTest(sessionId: sessionId, samples: samples);
  }

  void dispose() {
    _media.stop();
    _socket.dispose();
  }
}
