import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/media_capture_adapter.dart';
import '../data/triage_repository.dart';
import '../data/triage_socket_client.dart';
import '../domain/triage_enums.dart';
import '../domain/triage_models.dart';
import '../domain/triage_state.dart';

final triageRepositoryProvider = Provider<TriageRepository>((ref) {
  final repository = TriageRepository(TriageSocketClient(), MediaCaptureAdapter());
  ref.onDispose(repository.dispose);
  return repository;
});

final triageControllerProvider = StateNotifierProvider<TriageController, TriageState>((ref) {
  return TriageController(ref.watch(triageRepositoryProvider));
});

class TriageController extends StateNotifier<TriageState> {
  TriageController(this._repository) : super(const TriageState()) {
    _riskSub = _repository.riskUpdates.listen((result) {
      _debug('Resultado recebido: ${result.riskLevel.label} | score=${result.score} | confiança=${result.confidence}');
      if (state.step != TriageStep.analyzing) {
        _debug('Resultado parcial guardado; fluxo ainda não chegou ao teste de perfusão.');
        state = state.copyWith(result: result);
        return;
      }

      state = state.copyWith(
        result: result,
        step: TriageStep.result,
        isBusy: false,
        statusMessage: 'Resultado indicativo da triagem pronto.',
        error: null,
      );
    });
    _statusSub = _repository.statuses.listen((status) {
      _debug('Status: $status');
      state = state.copyWith(statusMessage: status);
    });
  }

  final TriageRepository _repository;
  StreamSubscription<RiskResult>? _riskSub;
  StreamSubscription<String>? _statusSub;
  Future<String>? _audioRecording;

  Future<void> start() async {
    _debug('Iniciando triagem: solicitando câmera e identificação facial.');
    state = state.copyWith(step: TriageStep.faceCapture, isBusy: true, statusMessage: 'Solicitando câmera e identificando você...');
    try {
      final response = await _repository.startSession();
      _debug('Sessão criada: sessionId=${response['sessionId']} patientId=${response['patientId']}');
      state = state.copyWith(
        step: TriageStep.audioCapture,
        isBusy: false,
        sessionId: response['sessionId']?.toString(),
        patientId: response['patientId']?.toString(),
        statusMessage: 'Rosto capturado. Prossiga com o áudio guiado.',
        error: null,
      );
    } catch (error) {
      _debug('Erro ao iniciar triagem: ${error.toString()}');
      state = state.copyWith(
        isBusy: false,
        error: 'Não foi possível iniciar a triagem. Verifique a permissão da câmera e tente novamente.',
      );
    }
  }

  Future<void> startAudioRecording() async {
    final sessionId = state.sessionId;
    if (sessionId == null) return;
    if (state.isAudioRecording) return;
    _debug('Iniciando gravação de áudio: sessionId=$sessionId');
    state = state.copyWith(
      isBusy: false,
      isAudioRecording: true,
      statusMessage: 'Gravando sua voz. Toque em parar quando terminar, ou aguarde 5 segundos em silêncio.',
      error: null,
    );
    try {
      _audioRecording = _repository.startAudioRecording();
      final audioBase64 = await _audioRecording!;
      _debug('Áudio capturado. Enviando para análise...');
      state = state.copyWith(
        isBusy: true,
        isAudioRecording: false,
        statusMessage: 'Enviando seu áudio para análise...',
      );
      await _repository.sendAudio(sessionId, audioBase64);
      _debug('Áudio enviado com sucesso.');
      state = state.copyWith(
        step: TriageStep.patientInput,
        isBusy: false,
        isAudioRecording: false,
        audioSampleReady: true,
        statusMessage: 'Áudio capturado. Agora responda às perguntas rápidas.',
        error: null,
      );
    } catch (error) {
      _debug('Erro na etapa de áudio: ${error.toString()}');
      state = state.copyWith(
        isBusy: false,
        isAudioRecording: false,
        error: 'Não foi possível capturar ou enviar seu áudio. Detalhe: ${error.toString()}',
        statusMessage: 'Toque novamente em gravar quando estiver pronto.',
      );
    }
  }

  void stopAudioRecording() {
    if (!state.isAudioRecording) return;
    _debug('Parada manual da gravação solicitada.');
    try {
      _repository.stopAudioRecording();
      state = state.copyWith(statusMessage: 'Finalizando gravação e preparando envio...');
    } catch (error) {
      _debug('Erro ao parar gravação: ${error.toString()}');
      state = state.copyWith(
        isAudioRecording: false,
        error: 'Não foi possível parar a gravação. Detalhe: ${error.toString()}',
      );
    }
  }

  Future<void> submitPatientInput(PatientInput input) async {
    final sessionId = state.sessionId;
    if (sessionId == null) return;
    _debug('Enviando respostas do paciente: sessionId=$sessionId dor=${input.painLevel}');
    state = state.copyWith(isBusy: true, statusMessage: 'Enviando suas respostas...');
    try {
      await _repository.sendPatientInput(input, sessionId);
      _debug('Respostas enviadas com sucesso.');
      state = state.copyWith(
        step: TriageStep.perfusionTest,
        isBusy: false,
        statusMessage: 'Respostas recebidas. Prepare o teste de perfusão.',
        error: null,
      );
    } catch (error) {
      _debug('Erro ao enviar respostas: ${error.toString()}');
      state = state.copyWith(
        isBusy: false,
        error: 'Não foi possível enviar suas respostas. Tente novamente.',
        statusMessage: 'Confira suas respostas e toque em continuar novamente.',
      );
    }
  }

  Future<void> runPerfusionTest() async {
    final sessionId = state.sessionId;
    if (sessionId == null) return;
    _debug('Executando teste de perfusão: sessionId=$sessionId');
    state = state.copyWith(step: TriageStep.analyzing, isBusy: true, statusMessage: 'Analisando perfusão e sinais combinados...');
    try {
      await _repository.sendPerfusionTest(sessionId);
      _debug('Teste de perfusão enviado com sucesso.');
    } catch (error) {
      _debug('Erro no teste de perfusão: ${error.toString()}');
      state = state.copyWith(
        step: TriageStep.perfusionTest,
        isBusy: false,
        error: 'Não foi possível executar o teste de perfusão. Tente novamente.',
        statusMessage: 'Reposicione o dedo diante da câmera e tente novamente.',
      );
    }
  }

  void reset() {
    state = const TriageState();
  }

  void _debug(String message) {
    final timestamp = DateTime.now().toIso8601String().substring(11, 19);
    final entry = '[$timestamp] $message';
    // Visible in browser DevTools and mirrored in the on-screen debug panel.
    print('[triage-debug] $entry');
    final next = [...state.debugLog, entry];
    state = state.copyWith(debugLog: next.length > 80 ? next.sublist(next.length - 80) : next);
  }

  @override
  void dispose() {
    _riskSub?.cancel();
    _statusSub?.cancel();
    super.dispose();
  }
}
