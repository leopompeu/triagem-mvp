import 'dart:async';
import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:js_util' as js_util;

class MediaCaptureAdapter {
  html.MediaStream? _stream;
  html.MediaStream? _audioStream;
  html.MediaRecorder? _recorder;
  Object? _speechRecognition;
  Timer? _wordSilenceTimer;
  Completer<String>? _audioCompleter;
  final List<html.Blob> _audioChunks = [];
  DateTime? _lastWordAt;
  bool _heardWords = false;

  Future<void> requestCameraAndMic() async {
    _debug('Media: solicitando câmera e microfone.');
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) return;
    _stream = await mediaDevices.getUserMedia({'video': true, 'audio': true});
    _debug('Media: permissões concedidas. videoTracks=${_stream?.getVideoTracks().length} audioTracks=${_stream?.getAudioTracks().length}');
  }

  Future<String> captureFaceFrame() async {
    _debug('Media: iniciando captura de imagem facial.');
    await requestCameraAndMic();
    final stream = _stream;
    if (stream == null) {
      throw StateError('As permissões de câmera e microfone são obrigatórias.');
    }

    final video = html.VideoElement()
      ..autoplay = true
      ..muted = true
      ..srcObject = stream;

    await video.play();
    await Future<void>.delayed(const Duration(milliseconds: 700));

    final width = video.videoWidth == 0 ? 640 : video.videoWidth;
    final height = video.videoHeight == 0 ? 480 : video.videoHeight;
    final canvas = html.CanvasElement(width: width, height: height);
    canvas.context2D.drawImageScaled(video, 0, 0, width, height);
    video.pause();

    final dataUrl = canvas.toDataUrl('image/jpeg', 0.86);
    _debug('Media: imagem facial capturada. tamanho=${dataUrl.length}');
    return dataUrl;
  }

  Future<String> captureAudioPrompt() async {
    await startAudioRecording();
    return _audioCompleter!.future;
  }

  Future<String> startAudioRecording() async {
    _debug('Media: solicitando stream apenas de áudio.');
    if (_recorder?.state == 'recording' && _audioCompleter != null) {
      return _audioCompleter!.future;
    }
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw StateError('Este navegador não permite captura de áudio.');
    }

    final stream = await mediaDevices.getUserMedia({'audio': true, 'video': false});
    _audioStream = stream;
    _debug('Media: stream de áudio criado. audioTracks=${stream.getAudioTracks().length}');
    if (stream.getAudioTracks().isEmpty) {
      throw StateError('Nenhum microfone disponível foi encontrado.');
    }

    final mimeType = html.MediaRecorder.isTypeSupported('audio/webm') ? 'audio/webm' : '';
    _debug('MediaRecorder: mimeType=${mimeType.isEmpty ? 'browser-default' : mimeType}');
    final recorder = mimeType.isEmpty ? html.MediaRecorder(stream) : html.MediaRecorder(stream, {'mimeType': mimeType});
    _recorder = recorder;
    _audioChunks.clear();
    _audioCompleter = Completer<String>();
    _lastWordAt = null;
    _heardWords = false;

    recorder.addEventListener('dataavailable', (event) {
      final data = (event as dynamic).data as html.Blob?;
      _debug('MediaRecorder: dataavailable size=${data?.size}');
      if (data != null && data.size > 0) _audioChunks.add(data);
    });

    recorder.addEventListener('stop', (_) {
      _debug('MediaRecorder: stop chunks=${_audioChunks.length}');
      _stopSpeechWordDetection();
      if (_audioChunks.isEmpty) {
        if (!(_audioCompleter?.isCompleted ?? true)) {
          _audioCompleter?.completeError(StateError('Nenhum áudio foi capturado. Fale mais perto do microfone e tente novamente.'));
        }
        return;
      }

      final blob = html.Blob(_audioChunks, mimeType.isEmpty ? 'audio/webm' : mimeType);
      final reader = html.FileReader();
      reader.onLoadEnd.listen((_) {
        if (!(_audioCompleter?.isCompleted ?? true)) {
          final result = reader.result;
          if (result is String && result.isNotEmpty) {
            _debug('MediaRecorder: áudio convertido para dataUrl tamanho=${result.length}');
            _audioCompleter?.complete(result);
          } else {
            _audioCompleter?.completeError(StateError('Não foi possível capturar o áudio. Tente novamente.'));
          }
        }
      });
      reader.readAsDataUrl(blob);
    });

    recorder.addEventListener('error', (_) {
      _debug('MediaRecorder: evento de erro recebido.');
      if (!(_audioCompleter?.isCompleted ?? true)) {
        _audioCompleter?.completeError(StateError('Erro ao gravar áudio. Verifique a permissão do microfone.'));
      }
    });

    _startSpeechWordDetection();
    recorder.start(1000);
    _debug('MediaRecorder: gravação iniciada state=${recorder.state}');

    return _audioCompleter!.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        if (recorder.state == 'recording') recorder.stop();
        throw TimeoutException('Tempo máximo de gravação atingido. Tente novamente.');
      },
    ).whenComplete(() {
      _audioStream?.getTracks().forEach((track) => track.stop());
      _audioStream = null;
      _recorder = null;
    });
  }

  void stopAudioRecording() {
    final completer = _audioCompleter;
    final recorder = _recorder;
    if (completer == null || recorder == null) {
      throw StateError('Nenhuma gravação em andamento.');
    }

    if (recorder.state == 'recording') {
      _debug('MediaRecorder: solicitando dados e parando gravação.');
      recorder.requestData();
      recorder.stop();
    }
  }

  Future<List<Map<String, num>>> capturePerfusionSamples() async {
    _debug('Media: iniciando captura de amostras de perfusão pela câmera.');
    await requestCameraAndMic();
    final stream = _stream;
    if (stream == null) {
      throw StateError('A câmera é obrigatória para o teste de perfusão.');
    }

    final video = html.VideoElement()
      ..autoplay = true
      ..muted = true
      ..srcObject = stream;
    await video.play();
    await Future<void>.delayed(const Duration(milliseconds: 600));

    final width = video.videoWidth == 0 ? 320 : video.videoWidth;
    final height = video.videoHeight == 0 ? 240 : video.videoHeight;
    final canvas = html.CanvasElement(width: width, height: height);
    final samples = <Map<String, num>>[];
    final startedAt = DateTime.now().millisecondsSinceEpoch;

    for (var index = 0; index < 12; index++) {
      canvas.context2D.drawImageScaled(video, 0, 0, width, height);
      final image = canvas.context2D.getImageData(width ~/ 2, height ~/ 2, 1, 1).data;
      samples.add({
        'timestampMs': DateTime.now().millisecondsSinceEpoch - startedAt,
        'red': image[0],
        'green': image[1],
        'blue': image[2],
      });
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }

    video.pause();
    _debug('Media: amostras de perfusão capturadas=${samples.length}');
    return samples;
  }

  void _startSpeechWordDetection() {
    try {
      final speechRecognitionConstructor =
          js_util.getProperty<Object?>(html.window, 'SpeechRecognition') ?? js_util.getProperty<Object?>(html.window, 'webkitSpeechRecognition');
      if (speechRecognitionConstructor == null) {
        _debug('Audio: navegador sem SpeechRecognition; parada automática por palavras desativada.');
        return;
      }

      final recognition = js_util.callConstructor<Object>(speechRecognitionConstructor, const []);
      _speechRecognition = recognition;
      js_util.setProperty(recognition, 'lang', 'pt-BR');
      js_util.setProperty(recognition, 'continuous', true);
      js_util.setProperty(recognition, 'interimResults', true);

      js_util.callMethod(recognition, 'addEventListener', [
        'result',
        js.allowInterop((event) {
          final transcript = _extractSpeechTranscript(event);
          if (transcript.trim().isEmpty) return;
          _heardWords = true;
          _lastWordAt = DateTime.now();
          _debug('Audio: palavras detectadas; timer de 5s reiniciado. trecho="$transcript"');
        }),
      ]);

      js_util.callMethod(recognition, 'addEventListener', [
        'error',
        js.allowInterop((event) {
          final error = js_util.getProperty<Object?>(event, 'error');
          _debug('Audio: SpeechRecognition erro=$error; use o botão parar se necessário.');
        }),
      ]);

      js_util.callMethod(recognition, 'addEventListener', [
        'end',
        js.allowInterop((_) {
          if (_recorder?.state == 'recording') {
            try {
              js_util.callMethod(_speechRecognition as Object, 'start', const []);
              _debug('Audio: SpeechRecognition reiniciado durante gravação.');
            } catch (error) {
              _debug('Audio: SpeechRecognition terminou e não reiniciou: $error');
            }
          }
        }),
      ]);

      js_util.callMethod(recognition, 'start', const []);
      _debug('Audio: SpeechRecognition iniciado; parada automática depende de 5s sem novas palavras.');

      _wordSilenceTimer?.cancel();
      _wordSilenceTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!_heardWords) {
          return;
        }

        final withoutWordsMs = DateTime.now().difference(_lastWordAt ?? DateTime.now()).inMilliseconds;
        _debug('Audio: sem novas palavras há ${withoutWordsMs}ms');
        if (withoutWordsMs >= 5000 && _recorder?.state == 'recording') {
          _debug('Audio: 5s sem novas palavras, parando gravação automaticamente.');
          stopAudioRecording();
        }
      });
    } catch (error) {
      _debug('Audio: não foi possível ativar detecção por palavras: $error');
    }
  }

  String _extractSpeechTranscript(dynamic event) {
    try {
      final results = js_util.getProperty<Object?>(event, 'results');
      if (results == null) return '';
      final length = js_util.getProperty<int>(results, 'length');
      final parts = <String>[];
      for (var index = 0; index < length; index++) {
        final result = js_util.callMethod<Object?>(results, 'item', [index]);
        if (result == null) continue;
        final alternative = js_util.callMethod<Object?>(result, 'item', [0]);
        if (alternative == null) continue;
        final transcript = js_util.getProperty<String?>(alternative, 'transcript');
        if (transcript != null && transcript.trim().isNotEmpty) {
          parts.add(transcript.trim());
        }
      }
      return parts.join(' ');
    } catch (error) {
      _debug('Audio: falha ao ler palavras reconhecidas: $error');
      return '';
    }
  }

  void _stopSpeechWordDetection() {
    _wordSilenceTimer?.cancel();
    _wordSilenceTimer = null;
    final recognition = _speechRecognition;
    _speechRecognition = null;
    if (recognition != null) {
      try {
        js_util.callMethod(recognition, 'stop', const []);
      } catch (_) {
        // SpeechRecognition may already be stopped by the browser.
      }
    }
  }

  void stop() {
    _stream?.getTracks().forEach((track) => track.stop());
    _audioStream?.getTracks().forEach((track) => track.stop());
    _stopSpeechWordDetection();
    _stream = null;
    _audioStream = null;
    _recorder = null;
  }

  void _debug(String message) {
    print('[triage-debug] $message');
  }
}
