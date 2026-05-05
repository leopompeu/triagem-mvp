import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../domain/triage_models.dart';

class TriageSocketClient {
  TriageSocketClient({this.baseUrl = 'http://localhost:3000/triage'});

  final String baseUrl;
  io.Socket? _socket;

  final _riskController = StreamController<RiskResult>.broadcast();
  final _statusController = StreamController<String>.broadcast();

  Stream<RiskResult> get riskUpdates => _riskController.stream;
  Stream<String> get statuses => _statusController.stream;

  void connect() {
    if (_socket?.connected ?? false) return;
    _debug('Socket: conectando em $baseUrl');

    _socket = io.io(
      baseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    _socket!
      ..onConnect((_) {
        _debug('Socket: conectado id=${_socket?.id}');
        _statusController.add('Conectado ao gateway de triagem.');
      })
      ..onDisconnect((reason) => _debug('Socket: desconectado reason=$reason'))
      ..onConnectError((error) => _debug('Socket: erro de conexão $error'))
      ..onError((error) => _debug('Socket: erro $error'))
      ..on('triage:status', (data) {
        _debug('Socket evento triage:status payload=$data');
        _statusController.add(_statusText(data));
      })
      ..on('triage:risk-update', (data) {
        _debug('Socket evento triage:risk-update payload=$data');
        if (data is Map) {
          _riskController.add(RiskResult.fromJson(Map<String, dynamic>.from(data)));
        }
      })
      ..on('triage:error', (data) {
        _debug('Socket evento triage:error payload=$data');
        _statusController.add(_statusText(data));
      })
      ..connect();
  }

  Future<Map<String, dynamic>> start({required String faceImageBase64}) {
    return _emitWithAck('triage:start', {'faceImageBase64': faceImageBase64});
  }

  Future<void> sendFrame({required String sessionId, required String frameBase64}) async {
    await _emitWithAck('triage:frame', {
      'sessionId': sessionId,
      'frameBase64': frameBase64,
      'timestampMs': DateTime.now().millisecondsSinceEpoch,
      'quality': 0.62,
    });
  }

  Future<void> sendAudio({required String sessionId, required String audioBase64}) async {
    await _emitWithAck('triage:audio', {
      'sessionId': sessionId,
      'audioBase64': audioBase64,
      'timestampMs': DateTime.now().millisecondsSinceEpoch,
      'mimeType': 'audio/webm',
    });
  }

  Future<void> sendPatientInput(Map<String, dynamic> payload) async {
    await _emitWithAck('triage:patient-input', payload);
  }

  Future<void> sendPerfusionTest({
    required String sessionId,
    required List<Map<String, num>> samples,
  }) async {
    await _emitWithAck('triage:perfusion-test', {
      'sessionId': sessionId,
      'samples': samples,
    });
  }

  Future<Map<String, dynamic>> _emitWithAck(String event, Map<String, dynamic> payload) async {
    final completer = Completer<Map<String, dynamic>>();
    await _ensureConnected();
    _debug('Socket emit $event payloadKeys=${payload.keys.toList()} payloadSizes=${_payloadSizes(payload)}');
    _socket?.emitWithAck(event, payload, ack: (data) {
      _debug('Socket ack $event payload=$data');
      if (data is Map) {
        final response = Map<String, dynamic>.from(data);
        if (response['accepted'] == false || response['error'] != null) {
          completer.completeError(_formatAckError(response));
          return;
        }
        completer.complete(response);
      } else {
        completer.complete(<String, dynamic>{});
      }
    });
    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw TimeoutException('Tempo esgotado ao comunicar com o servidor. Tente novamente.'),
    );
  }

  Future<void> _ensureConnected() async {
    connect();
    if (_socket?.connected ?? false) return;

    final completer = Completer<void>();
    _socket?.once('connect', (_) {
      if (!completer.isCompleted) completer.complete();
    });
    _socket?.once('connect_error', (error) {
      if (!completer.isCompleted) completer.completeError(error ?? 'Falha ao conectar ao gateway de triagem.');
    });

    return completer.future.timeout(
      const Duration(seconds: 8),
      onTimeout: () => throw TimeoutException('Tempo esgotado ao conectar ao gateway de triagem.'),
    );
  }

  String _statusText(dynamic data) {
    if (data is Map && data['status'] != null) return _translateStatus(data['status'].toString());
    if (data is Map && data['message'] != null) return _translateStatus(data['message'].toString());
    return data.toString();
  }

  String _translateStatus(String status) => switch (status) {
        'connected' => 'Conectado ao gateway de triagem.',
        'session_started' => 'Sessão iniciada.',
        'frame_received' => 'Imagem recebida para análise.',
        'audio_received' => 'Áudio recebido para análise.',
        'perfusion_received' => 'Teste de perfusão recebido para análise.',
        _ => status,
      };

  String _formatAckError(Map<String, dynamic> response) {
    final error = response['error']?.toString() ?? 'Não foi possível concluir esta etapa.';
    final detail = response['detail'];
    if (detail is Map) {
      final name = detail['name'];
      final status = detail['httpStatusCode'];
      final requestId = detail['requestId'];
      final message = detail['message'];
      return '$error | detalhe=$name status=$status requestId=$requestId mensagem=$message';
    }
    return error;
  }

  Map<String, int> _payloadSizes(Map<String, dynamic> payload) {
    final sizes = <String, int>{};
    for (final entry in payload.entries) {
      final value = entry.value;
      if (value is String) sizes[entry.key] = value.length;
      if (value is List) sizes[entry.key] = value.length;
    }
    return sizes;
  }

  void _debug(String message) {
    print('[triage-debug] $message');
  }

  void dispose() {
    _socket?.dispose();
    _riskController.close();
    _statusController.close();
  }
}
