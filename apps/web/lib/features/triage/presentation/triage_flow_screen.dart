import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/risk_color.dart';
import '../../../shared/media/camera_preview_panel.dart';
import '../domain/triage_enums.dart';
import '../domain/triage_models.dart';
import 'triage_controller.dart';

const _consciousnessOptions = [
  'Alerta',
  'Sonolento',
  'Confuso ou desorientado',
];

class TriageFlowScreen extends ConsumerStatefulWidget {
  const TriageFlowScreen({super.key});

  @override
  ConsumerState<TriageFlowScreen> createState() => _TriageFlowScreenState();
}

class _TriageFlowScreenState extends ConsumerState<TriageFlowScreen> {
  int _painLevel = 5;
  final Set<String> _painLocations = {'Peito'};
  String _consciousness = 'Alerta';

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(triageControllerProvider);
    final controller = ref.read(triageControllerProvider.notifier);
    final audioSymptoms = _audioSymptomsFromResult(state.result);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(step: state.step, status: state.statusMessage),
                  const SizedBox(height: 24),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: switch (state.step) {
                        TriageStep.start => state.isBusy ? _BusyStep(message: state.statusMessage) : _StartStep(onStart: controller.start),
                        TriageStep.faceCapture => _BusyStep(message: state.statusMessage),
                        TriageStep.audioCapture => state.isBusy
                            ? _BusyStep(message: state.statusMessage)
                            : _AudioStep(
                                isRecording: state.isAudioRecording,
                                onStart: controller.startAudioRecording,
                                onStop: controller.stopAudioRecording,
                              ),
                        TriageStep.patientInput => state.isBusy
                            ? _BusyStep(message: state.statusMessage)
                            : _PatientInputStep(
                                audioSampleReady: state.audioSampleReady,
                                audioSymptoms: audioSymptoms,
                                painLevel: _painLevel,
                                onPainChanged: (value) => setState(() => _painLevel = value),
                                painLocations: _painLocations,
                                onPainLocationToggled: _togglePainLocation,
                                consciousness: _consciousness,
                                onConsciousnessChanged: (value) => setState(() => _consciousness = value),
                                onSubmit: () => controller.submitPatientInput(_buildPatientInput()),
                              ),
                        TriageStep.perfusionTest => _VideoGuidedStep(child: _PerfusionStep(onRun: controller.runPerfusionTest)),
                        TriageStep.analyzing => _VideoGuidedStep(
                            child: _BusyStep(message: state.statusMessage),
                          ),
                        TriageStep.result => _ResultStep(result: state.result, onReset: controller.reset),
                      },
                    ),
                  ),
                  if (state.error != null) ...[
                    const SizedBox(height: 16),
                    Text(state.error!, style: const TextStyle(color: Colors.red)),
                  ],
                  if (state.debugLog.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _DebugPanel(entries: state.debugLog),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Triagem apenas indicativa. Este MVP não fornece diagnóstico e não substitui avaliação clínica.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PatientInput _buildPatientInput() {
    final painLocations = _painLocations.where((item) => item != 'Sem dor localizada').toList();
    return PatientInput(
      painLevel: _painLevel,
      chiefComplaint: _chiefComplaintFromAudio(),
      evolutionTime: 'Não questionado nesta etapa',
      relevantHistory: const [],
      painLocation: painLocations.isEmpty ? 'Sem dor localizada' : painLocations.join(', '),
      painLocations: painLocations.isEmpty ? const ['Sem dor localizada'] : painLocations,
      glucoseMgDl: null,
      consciousness: _consciousnessValue(),
    );
  }

  void _togglePainLocation(String value) {
    setState(() {
      if (value == 'Sem dor localizada') {
        _painLocations
          ..clear()
          ..add(value);
        return;
      }

      _painLocations.remove('Sem dor localizada');
      if (!_painLocations.add(value)) _painLocations.remove(value);
      if (_painLocations.isEmpty) _painLocations.add('Sem dor localizada');
    });
  }

  List<String> _audioSymptomsFromResult(RiskResult? result) {
    final symptoms = result?.features['audioSymptoms'];
    if (symptoms is! List) return const [];
    return symptoms.map((item) => item.toString().trim()).where((item) => item.isNotEmpty).toList();
  }

  String _chiefComplaintFromAudio() {
    final symptoms = _audioSymptomsFromResult(ref.read(triageControllerProvider).result);
    return symptoms.isEmpty ? 'Não identificado no áudio' : symptoms.join(', ');
  }

  String _consciousnessValue() => switch (_consciousness) {
        'Sonolento' => 'drowsy',
        'Confuso ou desorientado' => 'altered',
        _ => 'alert',
      };
}

class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.entries});

  final List<String> entries;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF0F172A),
      child: ExpansionTile(
        initiallyExpanded: true,
        collapsedIconColor: Colors.white,
        iconColor: Colors.white,
        title: Text(
          'Debug da triagem (${entries.length})',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 180),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: entries.reversed
                  .take(20)
                  .map(
                    (entry) => SelectableText(
                      entry,
                      style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 12, fontFamily: 'monospace'),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.step, required this.status});

  final TriageStep step;
  final String status;

  @override
  Widget build(BuildContext context) {
    final index = TriageStep.values.indexOf(step) + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('MVP de Triagem em Tempo Real', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: index / TriageStep.values.length),
        const SizedBox(height: 8),
        Text(status),
      ],
    );
  }
}

class _StartStep extends StatelessWidget {
  const _StartStep({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      title: 'Vamos iniciar sua triagem',
      body: 'Você seguirá etapas simples no totem: rosto, voz, sintomas e um teste rápido com o dedo. Leva menos de 60 segundos.',
      actionLabel: 'Iniciar triagem',
      onPressed: onStart,
    );
  }
}

class _VideoGuidedStep extends StatelessWidget {
  const _VideoGuidedStep({required this.child, this.previewHeight = 420});

  final Widget child;
  final double previewHeight;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        CameraPreviewPanel(height: previewHeight),
        const SizedBox(height: 16),
        child,
      ],
    );
  }
}

class _AudioStep extends StatelessWidget {
  const _AudioStep({
    required this.isRecording,
    required this.onStart,
    required this.onStop,
  });

  final bool isRecording;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      title: 'Gravação de áudio guiada',
      body: isRecording
          ? 'Estamos gravando. Fale sua queixa principal. Toque em parar quando terminar, ou fique 5 segundos em silêncio para encerrar automaticamente.'
          : 'Quando tocar no botão, diga em voz alta qual é sua principal queixa em uma frase. Exemplo: "Estou com falta de ar".',
      actionLabel: isRecording ? 'Parar gravação' : 'Gravar minha voz',
      onPressed: isRecording ? onStop : onStart,
    );
  }
}

class _PerfusionStep extends StatefulWidget {
  const _PerfusionStep({required this.onRun});

  final Future<void> Function() onRun;

  @override
  State<_PerfusionStep> createState() => _PerfusionStepState();
}

class _PerfusionStepState extends State<_PerfusionStep> {
  String _phase = 'prepare';
  int _seconds = 0;
  bool _running = false;

  Future<void> _startGuidedTest() async {
    if (_running) return;
    setState(() {
      _running = true;
      _phase = 'hold';
      _seconds = 3;
    });

    for (var second = 3; second >= 1; second--) {
      if (!mounted) return;
      setState(() => _seconds = second);
      await Future<void>.delayed(const Duration(seconds: 1));
    }

    if (!mounted) return;
    setState(() {
      _phase = 'release';
      _seconds = 5;
    });

    for (var second = 5; second >= 1; second--) {
      if (!mounted) return;
      setState(() => _seconds = second);
      await Future<void>.delayed(const Duration(seconds: 1));
    }

    if (!mounted) return;
    setState(() {
      _phase = 'capture';
      _seconds = 0;
    });
    await widget.onRun();
    if (mounted) {
      setState(() {
        _running = false;
        _phase = 'prepare';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_phase) {
      'hold' => 'Pressione o dedo agora',
      'release' => 'Solte o dedo agora',
      'capture' => 'Analisando o retorno da cor',
      _ => 'Teste guiado de enchimento capilar',
    };
    final body = switch (_phase) {
      'hold' => 'Mantenha a ponta do dedo pressionada por $_seconds segundo(s), olhando para a imagem da câmera acima.',
      'release' => 'Solte o dedo e mantenha-o parado no centro da câmera por $_seconds segundo(s).',
      'capture' => 'Continue com o dedo parado. Estamos capturando as amostras pela câmera ao vivo.',
      _ => 'Posicione a ponta do dedo no centro da imagem ao vivo. Quando iniciar, pressione por 3 segundos, solte e mantenha parado.',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            Text(body, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (_running) ...[
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(value: _phase == 'hold' ? _seconds / 3 : _phase == 'release' ? _seconds / 5 : null),
                    Center(
                      child: Text(
                        _seconds > 0 ? '$_seconds' : '...',
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              FilledButton(onPressed: _startGuidedTest, child: const Text('Iniciar teste do dedo')),
            ],
          ],
        ),
      ),
    );
  }
}

class _BusyStep extends StatelessWidget {
  const _BusyStep({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _PatientInputStep extends StatelessWidget {
  const _PatientInputStep({
    required this.audioSampleReady,
    required this.audioSymptoms,
    required this.painLevel,
    required this.onPainChanged,
    required this.painLocations,
    required this.onPainLocationToggled,
    required this.consciousness,
    required this.onConsciousnessChanged,
    required this.onSubmit,
  });

  final bool audioSampleReady;
  final List<String> audioSymptoms;
  final int painLevel;
  final ValueChanged<int> onPainChanged;
  final Set<String> painLocations;
  final ValueChanged<String> onPainLocationToggled;
  final String consciousness;
  final ValueChanged<String> onConsciousnessChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Text('Responda às perguntas rápidas', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('A fala já foi enviada para IA listar sintomas. Agora confirme apenas consciência e dor no corpo.'),
        if (audioSampleReady) ...[
          const SizedBox(height: 12),
          _AudioSampleCard(symptoms: audioSymptoms),
        ],
        const SizedBox(height: 16),
        _DropdownField(
          label: 'Como você está se sentindo agora?',
          value: consciousness,
          options: _consciousnessOptions,
          onChanged: onConsciousnessChanged,
        ),
        const SizedBox(height: 20),
        _PainBodySelector(
          selectedLocations: painLocations,
          painLevel: painLevel,
          onLocationToggled: onPainLocationToggled,
          onPainChanged: onPainChanged,
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: onSubmit, child: const Text('Continuar')),
      ],
    );
  }
}

class _AudioSampleCard extends StatelessWidget {
  const _AudioSampleCard({required this.symptoms});

  final List<String> symptoms;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFE8F5E9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.graphic_eq, color: Colors.green.shade800),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Amostra de áudio recebida. A transcrição é enviada para IA listar sintomas sem perguntar isso novamente.'),
            ),
            if (symptoms.isNotEmpty) ...[
              const SizedBox(width: 12),
              Flexible(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: symptoms.map((symptom) => Chip(label: Text(symptom))).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DropdownField extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: options.map((option) => DropdownMenuItem(value: option, child: Text(option))).toList(),
        onChanged: (next) {
          if (next != null) onChanged(next);
        },
      ),
    );
  }
}

class _PainBodySelector extends StatelessWidget {
  const _PainBodySelector({
    required this.selectedLocations,
    required this.painLevel,
    required this.onLocationToggled,
    required this.onPainChanged,
  });

  final Set<String> selectedLocations;
  final int painLevel;
  final ValueChanged<String> onLocationToggled;
  final ValueChanged<int> onPainChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Local e intensidade da dor', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const Text('Toque em uma ou mais regiões do corpo. Depois confirme a intensidade percebida.'),
            const SizedBox(height: 12),
            Center(
              child: _ClickableBodyDiagram(
                selectedLocations: selectedLocations,
                onLocationToggled: onLocationToggled,
              ),
            ),
            const SizedBox(height: 16),
            Text('Regiões selecionadas: ${selectedLocations.join(', ')}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Text('Intensidade da dor: $painLevel / 10', style: const TextStyle(fontWeight: FontWeight.w700)),
            Slider(
              value: painLevel.toDouble(),
              min: 0,
              max: 10,
              divisions: 10,
              label: '$painLevel / 10',
              onChanged: (value) => onPainChanged(value.round()),
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Sem dor'),
                Text('Dor intensa'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyHotspot {
  const _BodyHotspot(this.label, this.alignment, this.size);

  final String label;
  final Alignment alignment;
  final Size size;
}

const _bodyHotspots = [
  _BodyHotspot('Cabeça', Alignment(0, -0.84), Size(88, 76)),
  _BodyHotspot('Rosto', Alignment(0, -0.73), Size(70, 54)),
  _BodyHotspot('Pescoço', Alignment(0, -0.58), Size(64, 38)),
  _BodyHotspot('Peito', Alignment(0, -0.33), Size(132, 92)),
  _BodyHotspot('Abdômen', Alignment(0, -0.04), Size(122, 104)),
  _BodyHotspot('Costas', Alignment(0, 0.20), Size(112, 76)),
  _BodyHotspot('Braço esquerdo', Alignment(-0.54, -0.18), Size(74, 210)),
  _BodyHotspot('Braço direito', Alignment(0.54, -0.18), Size(74, 210)),
  _BodyHotspot('Perna esquerda', Alignment(-0.20, 0.58), Size(76, 200)),
  _BodyHotspot('Perna direita', Alignment(0.20, 0.58), Size(76, 200)),
];

class _ClickableBodyDiagram extends StatefulWidget {
  const _ClickableBodyDiagram({
    required this.selectedLocations,
    required this.onLocationToggled,
  });

  final Set<String> selectedLocations;
  final ValueChanged<String> onLocationToggled;

  @override
  State<_ClickableBodyDiagram> createState() => _ClickableBodyDiagramState();
}

class _ClickableBodyDiagramState extends State<_ClickableBodyDiagram> {
  late final String _viewType;
  late final html.DivElement _host;

  @override
  void initState() {
    super.initState();
    _viewType = 'triage-body-selector-${DateTime.now().microsecondsSinceEpoch}';
    _host = html.DivElement()
      ..style.width = '100%'
      ..style.height = '500px'
      ..style.display = 'flex'
      ..style.alignItems = 'center'
      ..style.justifyContent = 'center';
    _host.setInnerHtml(_bodySelectorSvg, treeSanitizer: html.NodeTreeSanitizer.trusted);
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) => _host);
    _wireBodyPartClicks();
    _syncSelection();
  }

  @override
  void didUpdateWidget(covariant _ClickableBodyDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedLocations.join('|') != widget.selectedLocations.join('|')) {
      _syncSelection();
    }
  }

  void _wireBodyPartClicks() {
    for (final element in _host.querySelectorAll('[data-region]')) {
      element.addEventListener('click', (event) {
        event.preventDefault();
        final region = (element as html.Element).dataset['region'];
        if (region != null && region.isNotEmpty) {
          widget.onLocationToggled(region);
        }
      });
    }
  }

  void _syncSelection() {
    for (final element in _host.querySelectorAll('[data-region]')) {
      final region = (element as html.Element).dataset['region'];
      if (region != null && widget.selectedLocations.contains(region)) {
        element.classes.add('selected');
      } else {
        element.classes.remove('selected');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 340,
          height: 500,
          child: HtmlElementView(viewType: _viewType),
        ),
        TextButton.icon(
          onPressed: () => widget.onLocationToggled('Sem dor localizada'),
          icon: const Icon(Icons.not_interested),
          label: const Text('Não tenho dor localizada'),
        ),
      ],
    );
  }
}

const _bodySelectorSvg = r'''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 31.8 92.8" role="img" aria-label="Seletor de partes do corpo" style="height:100%;max-width:100%;">
  <style>
    .body-part{fill:#f0c7ad;stroke:#6f4a3c;stroke-width:.28;cursor:pointer;transition:fill .14s ease, opacity .14s ease, stroke-width .14s ease}
    .body-part:hover{fill:#f4a7a7;opacity:.94}
    .body-part.selected{fill:#d94f70;stroke:#7f1d36;stroke-width:.48}
  </style>
  <path class="body-part" data-region="Cabeça" d="m 11.671635,6.3585449 -0.0482,-2.59085 4.20648,-2.46806 4.42769,2.95361 -0.0405,1.94408 0.24197,-3.34467 -2.03129,-2.31103004 -2.84508,-0.51629 -2.20423,0.52915 -1.9363,2.63077004 z"/>
  <path class="body-part" data-region="Rosto" d="m 19.748825,6.7034949 0.0203,-2.20747 -3.96689,-2.7637 -3.74099,2.23559 -0.006,2.63528 -0.60741,0.0403 0.27408,1.82447 0.97635,0.33932 0.44244,2.1802901 1.82222,2.06556 2.03518,-0.0607 1.79223,-1.94408 0.35957,-2.2406601 0.97616,-0.33932 0.25159,-1.78416 z"/>
  <path class="body-part" data-region="Pescoço" d="m 13.304665,11.910505 1.64975,2.35202 0.74426,2.62159 -1.73486,-1.38354 -0.86649,-2.97104 z m 5.08047,0 -1.64975,2.35202 -0.74538,2.62234 1.73486,-1.38354 0.86649,-2.97104 z"/>
  <path class="body-part" data-region="Ombro esquerdo" d="m 19.047795,13.248365 3.55748,1.97916 0.72653,-0.35074 z m -0.107,0.43288 -0.37119,1.73073 2.1846,0.53561 1.40116,-0.49436 z m 3.98151,1.97595 0.75814,-0.41 2.40806,1.66799 1.17364,1.50707 0.62662,1.5626 -0.0464,3.70194 -1.3284,-1.72153 0.0407,-2.59376 -0.48842,-0.50049 c 0,0 -3.09778,-3.19058 -3.14371,-3.21401 z m -0.2409,0.10873 c -0.001,0.0525 3.32987,3.54733 3.32987,3.54733 l 0.10067,3.10396 -1.15426,-1.97782 -2.22547,-0.94804 -1.56576,-2.88481 z"/>
  <path class="body-part" data-region="Ombro direito" d="m 12.624785,13.248365 -3.5574599,1.97916 -0.72653,-0.35074 z m 0.107,0.43288 0.37119,1.73073 -2.18459,0.53561 -1.4011499,-0.49436 z m -3.9814899,1.97595 -0.75814,-0.41 -2.40806,1.66799 -1.17364,1.50707 -0.62662,1.56259 0.0464,3.70195 1.3284,-1.72153 -0.0407,-2.59376 0.48843,-0.5005 c 0,0 3.09777,-3.19057 3.1437,-3.214 z m 0.2409,0.10873 c 0.002,0.0525 -3.32987,3.54733 -3.32987,3.54733 l -0.10067,3.10396 1.15426,-1.97782 2.22547,-0.94804 1.5657499,-2.88481 z"/>
  <path class="body-part" data-region="Braço superior esquerdo" d="m 27.621665,30.814715 -0.33838,1.70499 -1.81932,-2.54418 -0.6629,-1.26895 z m -2.85271,-2.6096 c -0.0259,-0.0144 -0.0536,-0.0254 -0.0824,-0.0324 l -1.48333,-4.95503 1.00456,-2.08428 1.65511,1.74532 2.23034,6.67667 0.0415,0.93739 c -1.06528,-0.84215 -2.18962,-1.60679 -3.36434,-2.28803 z m 1.6945,-5.75654 1.64893,6.43421 -0.36469,-4.92266 z"/>
  <path class="body-part" data-region="Antebraço esquerdo" d="m 26.955425,32.969125 1.30083,10.28927 -1.10778,0.01 -1.89387,-7.99609 0.19174,-4.53719 z m 1.21978,-1.94971 -0.58729,2.58635 1.11876,9.15614 0.55849,-0.21663 0.2304,-6.77018 z"/>
  <path class="body-part" data-region="Braço superior direito" d="m 4.0746451,30.814715 0.33838,1.70499 1.81931,-2.54418 0.66289,-1.26895 z m 2.8527,-2.6096 c 0.0259,-0.0144 0.0536,-0.0254 0.0824,-0.0324 l 1.48332,-4.95503 -1.00455,-2.08428 -1.65509,1.74532 -2.23034,6.67667 -0.0415,0.93739 c 1.06528,-0.84215 2.18961,-1.60679 3.36433,-2.28803 z m -1.6945,-5.75654 -1.64891,6.43421 0.36468,-4.92266 z"/>
  <path class="body-part" data-region="Antebraço direito" d="m 4.5752651,32.969125 -1.30083,10.28927 1.10778,0.01 1.89387,-7.99609 -0.19174,-4.53719 z m -1.21978,-1.94971 0.58728,2.58635 -1.11875,9.15614 -0.55849,-0.21663 -0.2304,-6.77018 z"/>
  <path class="body-part" data-region="Peito" d="m 20.337455,17.085495 1.72942,3.09103 1.89346,0.94785 -1.15295,0.90662 -0.90604,2.63773 -2.09968,0.86537 -3.34524,-1.655 0.83425,-6.50527 z"/>
  <path class="body-part" data-region="Peito" d="m 11.351215,17.085495 -1.7294199,3.09103 -1.89346,0.94785 1.15295,0.90662 0.90586,2.63773 2.0996699,0.86537 3.34636,-1.655 -0.83462,-6.50527 z"/>
  <path class="body-part" data-region="Abdômen" d="m 19.641935,34.707615 1.81341,-1.36479 0.15748,1.83347 1.28642,2.37338 -1.98044,2.73652 -1.03109,0.16554 -0.37026,-3.88816 z"/>
  <path class="body-part" data-region="Abdômen" d="m 12.045985,34.707615 -1.81341,-1.36479 -0.15748,1.83347 -1.2856799,2.37432 1.9804499,2.73595 1.03109,0.16554 0.37119,-3.88721 z"/>
  <path class="body-part" data-region="Abdômen" d="m 15.636055,44.919735 -0.60647,-5.91209 -0.015,-3.84879 -2.18479,-1.07533 -0.24746,7.03017 z m 0.41581,-5.7e-4 0.60628,-5.91209 0.0154,-3.84915 2.18404,-1.07515 0.24746,7.03017 z"/>
  <path class="body-part" data-region="Costelas" d="m 12.399365,26.152365 3.11202,-1.40603 -0.0937,2.27965 -2.80138,1.4364 z m -1.93508,1.6685 1.29355,0.72139 -0.14997,-1.70899 z m 1.05303,-1.637 -2.4793099,-1.03259 0.93361,2.52148 z m -1.5316399,1.73729 1.6900499,1.03372 0.28871,2.06743 -1.64881,-1.07515 z m 2.9114199,1.10421 0.0623,1.62387 2.30327,-0.49961 0.12448,-2.21703 z m 0.15561,2.40432 -0.0309,1.99844 2.20973,0.59353 0.0311,-3.1227 z m -2.6546,-0.98516 1.48384,1.0339 0.20622,2.10905 -1.64975,-1.32355 z"/>
  <path class="body-part" data-region="Coxa esquerda" d="m 23.419015,50.399125 -0.15504,4.75091 -2.40263,6.60949 0.7362,1.90021 2.36401,-8.34435 z m -0.58154,-11.60825 -0.15485,4.00722 1.31793,7.93154 0.61977,-6.40308 z m -0.38731,5.12268 -2.75152,6.07258 -0.62015,4.87425 1.16232,6.85771 2.51886,-6.98144 0.15504,-7.18764 z"/>
  <path class="body-part" data-region="Panturrilha esquerda" d="m 18.251375,70.441125 0.29058,0.91486 0.6224,3.8681 0.0829,5.15733 -0.87136,5.03304 0.0412,-6.44714 -0.91242,-2.57848 -0.12561,-2.82837 z m 1.9915,2.32915 -0.20753,7.73637 -1.65949,6.23904 1.80478,-0.853 3.00816,-10.83583 -1.03727,-6.82095 z"/>
  <path class="body-part" data-region="Coxa direita" d="m 8.2694651,50.399125 0.15504,4.75053 2.4026299,6.60968 -0.73638,1.90021 -2.3640099,-8.34435 z m 0.58117,-11.60768 0.15503,4.00684 -1.31754,7.93154 -0.61978,-6.40308 z m 0.38769,5.1223 2.7515099,6.07239 0.61997,4.87425 -1.16232,6.85771 -2.5190499,-6.98163 -0.15504,-7.18801 z"/>
  <path class="body-part" data-region="Panturrilha direita" d="m 13.437675,70.440945 -0.29058,0.91486 -0.62241,3.86828 -0.0829,5.15733 0.87174,5.03304 -0.0418,-6.44714 0.91298,-2.57848 0.1243,-2.82837 z m -1.99151,2.32914 0.20735,7.73637 1.65968,6.23904 -1.80497,-0.85299 -3.0079799,-10.83584 1.03728,-6.82095 z"/>
  <path class="body-part" data-region="Joelho esquerdo" d="m 21.404635,64.784375 0.1243,1.12295 -0.87118,1.08171 -0.29058,1.70599 -0.58116,0.24933 -0.49774,-2.57866 -0.33182,-0.91486 0.29058,-0.58247 z m -3.85853,0.0832 0.6224,1.74685 1.3273,2.57867 -0.33182,2.37095 -0.95423,-2.66209 -0.78738,-1.49734 z m 4.97811,-2.37039 -0.95423,5.11609 0.62241,-0.33295 0.49773,1.66381 z"/>
  <path class="body-part" data-region="Joelho direito" d="m 10.284405,64.784375 -0.12448,1.12295 0.87118,1.08171 0.29058,1.70599 0.58116,0.24933 0.49774,-2.57866 0.33182,-0.91486 -0.29058,-0.58247 z m 3.85854,0.0832 -0.62241,1.74685 -1.32767,2.57867 0.33182,2.37095 0.95423,-2.66209 0.78832,-1.4964 z m -4.9786799,-2.37058 0.9542299,5.11609 -0.6223999,-0.33313 -0.49793,1.6638 z"/>
  <path class="body-part" data-region="Mão direita" d="m 4.3904451,43.563145 -1.5198,0.0506 -0.76631,-0.67112 -1.21261996,2.15767 -0.86245,3.32873 0.49386,0.22113 0.59814996,-2.20238 0.50016,0.25356 -0.35639,2.49422 0.62382,0.24345 0.41402,-2.49194 0.55839,0.17851 -0.2262,2.76603 0.76938,0.32268 0.25788,-2.86764 0.4578,-0.0181 0.16611,2.65239 0.65997,0.2633 0.0712,-4.56643 0.34158,-0.19428 1.35316,1.68367 0.32832,-0.34354 -0.72644,-2.0551 z"/>
  <path class="body-part" data-region="Mão esquerda" d="m 27.140245,43.563145 1.5198,0.0506 0.76631,-0.67111 1.21262,2.15766 0.86245,3.32873 -0.49386,0.22113 -0.59815,-2.20238 -0.50016,0.25356 0.35639,2.49422 -0.62382,0.24345 -0.41402,-2.49194 -0.55839,0.17851 0.2262,2.76603 -0.76938,0.32268 -0.25788,-2.86764 -0.4578,-0.0181 -0.16611,2.6524 -0.65997,0.26329 -0.0712,-4.56643 -0.34158,-0.19428 -1.35316,1.68368 -0.32832,-0.34355 0.72644,-2.0551 z"/>
  <path class="body-part" data-region="Pé esquerdo" d="m 17.255895,87.868445 0.1243,3.45228 0.28983,1.20638 h 0.87136 l 0.24897,-0.83181 0.29058,-0.0416 -0.0624,0.83181 1.09914,-0.33332 0.29058,-0.16629 1.24444,-0.27033 0.0416,-0.97748 -1.20319,-2.03743 -0.82974,-1.0399 -2.03294,-0.83181 z"/>
  <path class="body-part" data-region="Pé direito" d="m 14.433335,87.868265 -0.12448,3.45228 -0.29058,1.20637 h -0.87118 l -0.24877,-0.83181 -0.29059,-0.0416 0.0623,0.83181 -1.09934,-0.33333 -0.29058,-0.16629 -1.2448,-0.27033 -0.0412,-0.97747 1.2031899,-2.03781 0.82975,-1.04009 2.03294,-0.83181 z"/>
</svg>
''';

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.selectedLocation,
    required this.selectedColor,
  });

  final String selectedLocation;
  final Color selectedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyPaint = Paint()
      ..color = const Color(0xFFE9C3AA)
      ..style = PaintingStyle.fill;
    final outlinePaint = Paint()
      ..color = const Color(0xFF5F4638)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final selectedPaint = Paint()
      ..color = const Color(0xFFE85D75).withOpacity(0.58)
      ..style = PaintingStyle.fill;
    final detailPaint = Paint()
      ..color = const Color(0xFF9B6F5B).withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    Rect rect(double left, double top, double width, double height) =>
        Rect.fromLTWH(size.width * left, size.height * top, size.width * width, size.height * height);
    Offset point(double x, double y) => Offset(size.width * x, size.height * y);

    void drawOval(String label, Rect area) {
      canvas.drawOval(area, label == selectedLocation ? selectedPaint : bodyPaint);
      canvas.drawOval(area, outlinePaint);
    }

    void drawPath(String label, Path path) {
      canvas.drawPath(path, label == selectedLocation ? selectedPaint : bodyPaint);
      canvas.drawPath(path, outlinePaint);
    }

    final shadow = Paint()
      ..color = Colors.black.withOpacity(0.08)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    canvas.drawOval(rect(0.18, 0.93, 0.64, 0.05), shadow);

    drawOval('Cabeça', rect(0.39, 0.03, 0.22, 0.14));
    drawOval('Rosto', rect(0.405, 0.095, 0.19, 0.12));

    final neck = Path()
      ..moveTo(size.width * 0.44, size.height * 0.20)
      ..quadraticBezierTo(size.width * 0.50, size.height * 0.225, size.width * 0.56, size.height * 0.20)
      ..lineTo(size.width * 0.58, size.height * 0.285)
      ..quadraticBezierTo(size.width * 0.50, size.height * 0.315, size.width * 0.42, size.height * 0.285)
      ..close();
    drawPath('Pescoço', neck);

    final leftArm = Path()
      ..moveTo(size.width * 0.34, size.height * 0.27)
      ..cubicTo(size.width * 0.22, size.height * 0.30, size.width * 0.16, size.height * 0.46, size.width * 0.18, size.height * 0.64)
      ..cubicTo(size.width * 0.19, size.height * 0.78, size.width * 0.30, size.height * 0.78, size.width * 0.32, size.height * 0.64)
      ..cubicTo(size.width * 0.33, size.height * 0.52, size.width * 0.34, size.height * 0.40, size.width * 0.39, size.height * 0.31)
      ..close();
    final rightArm = Path()
      ..moveTo(size.width * 0.66, size.height * 0.27)
      ..cubicTo(size.width * 0.78, size.height * 0.30, size.width * 0.84, size.height * 0.46, size.width * 0.82, size.height * 0.64)
      ..cubicTo(size.width * 0.81, size.height * 0.78, size.width * 0.70, size.height * 0.78, size.width * 0.68, size.height * 0.64)
      ..cubicTo(size.width * 0.67, size.height * 0.52, size.width * 0.66, size.height * 0.40, size.width * 0.61, size.height * 0.31)
      ..close();
    drawPath('Braço esquerdo', leftArm);
    drawPath('Braço direito', rightArm);

    final chest = Path()
      ..moveTo(size.width * 0.35, size.height * 0.27)
      ..cubicTo(size.width * 0.28, size.height * 0.31, size.width * 0.29, size.height * 0.43, size.width * 0.35, size.height * 0.50)
      ..cubicTo(size.width * 0.42, size.height * 0.56, size.width * 0.58, size.height * 0.56, size.width * 0.65, size.height * 0.50)
      ..cubicTo(size.width * 0.71, size.height * 0.43, size.width * 0.72, size.height * 0.31, size.width * 0.65, size.height * 0.27)
      ..cubicTo(size.width * 0.59, size.height * 0.23, size.width * 0.41, size.height * 0.23, size.width * 0.35, size.height * 0.27)
      ..close();
    drawPath('Peito', chest);

    final abdomen = Path()
      ..moveTo(size.width * 0.37, size.height * 0.49)
      ..cubicTo(size.width * 0.35, size.height * 0.60, size.width * 0.38, size.height * 0.69, size.width * 0.43, size.height * 0.74)
      ..cubicTo(size.width * 0.47, size.height * 0.77, size.width * 0.53, size.height * 0.77, size.width * 0.57, size.height * 0.74)
      ..cubicTo(size.width * 0.62, size.height * 0.69, size.width * 0.65, size.height * 0.60, size.width * 0.63, size.height * 0.49)
      ..cubicTo(size.width * 0.56, size.height * 0.54, size.width * 0.44, size.height * 0.54, size.width * 0.37, size.height * 0.49)
      ..close();
    drawPath('Abdômen', abdomen);

    final backMarker = Path()
      ..moveTo(size.width * 0.42, size.height * 0.62)
      ..quadraticBezierTo(size.width * 0.50, size.height * 0.68, size.width * 0.58, size.height * 0.62)
      ..quadraticBezierTo(size.width * 0.56, size.height * 0.72, size.width * 0.50, size.height * 0.76)
      ..quadraticBezierTo(size.width * 0.44, size.height * 0.72, size.width * 0.42, size.height * 0.62)
      ..close();
    drawPath('Costas', backMarker);

    final leftLeg = Path()
      ..moveTo(size.width * 0.42, size.height * 0.72)
      ..cubicTo(size.width * 0.33, size.height * 0.82, size.width * 0.34, size.height * 0.96, size.width * 0.42, size.height * 0.98)
      ..cubicTo(size.width * 0.49, size.height * 0.99, size.width * 0.50, size.height * 0.84, size.width * 0.49, size.height * 0.73)
      ..close();
    final rightLeg = Path()
      ..moveTo(size.width * 0.58, size.height * 0.72)
      ..cubicTo(size.width * 0.67, size.height * 0.82, size.width * 0.66, size.height * 0.96, size.width * 0.58, size.height * 0.98)
      ..cubicTo(size.width * 0.51, size.height * 0.99, size.width * 0.50, size.height * 0.84, size.width * 0.51, size.height * 0.73)
      ..close();
    drawPath('Perna esquerda', leftLeg);
    drawPath('Perna direita', rightLeg);

    canvas.drawLine(point(0.50, 0.31), point(0.50, 0.71), detailPaint);
    canvas.drawLine(point(0.38, 0.39), point(0.62, 0.39), detailPaint);
    canvas.drawLine(point(0.40, 0.58), point(0.60, 0.58), detailPaint);
    canvas.drawLine(point(0.50, 0.74), point(0.50, 0.96), detailPaint);

    final markerPaint = Paint()..color = selectedColor;
    _BodyHotspot? selected;
    for (final spot in _bodyHotspots) {
      if (spot.label == selectedLocation) {
        selected = spot;
        break;
      }
    }
    if (selected != null) {
      final center = selected.alignment.alongSize(size);
      canvas.drawCircle(center, 8, markerPaint);
      canvas.drawCircle(center, 14, Paint()..color = selectedColor.withOpacity(0.18));
    }
  }

  @override
  bool shouldRepaint(covariant _BodyPainter oldDelegate) {
    return oldDelegate.selectedLocation != selectedLocation || oldDelegate.selectedColor != selectedColor;
  }
}

class _MultiSelectChips extends StatelessWidget {
  const _MultiSelectChips({
    required this.options,
    required this.selected,
    required this.onToggled,
  });

  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggled;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options
          .map(
            (option) => FilterChip(
              label: Text(option),
              selected: selected.contains(option),
              onSelected: (_) => onToggled(option),
            ),
          )
          .toList(),
    );
  }
}

class _ResultStep extends StatelessWidget {
  const _ResultStep({required this.result, required this.onReset});

  final RiskResult? result;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final risk = result;
    if (risk == null) return const _BusyStep(message: 'Aguardando resultado de risco...');
    final color = RiskColor.forLevel(risk.riskLevel);

    return Card(
      color: color.withOpacity(0.12),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(risk.riskLevel.label, style: Theme.of(context).textTheme.displaySmall?.copyWith(color: color, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('Pontuação: ${risk.score} | Confiança: ${(risk.confidence * 100).round()}%'),
            const SizedBox(height: 16),
            _BiometricsPanel(features: risk.features),
            const SizedBox(height: 16),
            _VerdictExplanationPanel(result: risk),
            const SizedBox(height: 16),
            ...risk.reasons.map((reason) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('- $reason'),
                )),
            const SizedBox(height: 16),
            Text(risk.disclaimer, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onReset, child: const Text('Iniciar nova triagem')),
          ],
        ),
      ),
        ],
      ),
    );
  }
}

class _VerdictExplanationPanel extends StatelessWidget {
  const _VerdictExplanationPanel({required this.result});

  final RiskResult result;

  @override
  Widget build(BuildContext context) {
    final triggered = result.scoreBreakdown.where((item) => item.triggered).toList();
    final notTriggered = result.scoreBreakdown.where((item) => !item.triggered && item.observedValue != 'Não informado').toList();

    return Card(
      color: Colors.white.withOpacity(0.88),
      elevation: 0,
      child: ExpansionTile(
        initiallyExpanded: true,
        title: const Text('Por que esse veredito?', style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(result.classificationExplanation),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (triggered.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Nenhuma regra de maior risco somou pontos com os sinais disponíveis.'),
            )
          else
            ...triggered.map((item) => _ScoreRuleRow(item: item)),
          if (notTriggered.isNotEmpty) ...[
            const Divider(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Sinais avaliados que não somaram pontos:', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 8),
            ...notTriggered.map((item) => _ScoreRuleRow(item: item)),
          ],
        ],
      ),
    );
  }
}

class _ScoreRuleRow extends StatelessWidget {
  const _ScoreRuleRow({required this.item});

  final RiskScoreBreakdownItem item;

  @override
  Widget build(BuildContext context) {
    final color = item.triggered ? Colors.orange.shade800 : Colors.blueGrey;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Chip(
            label: Text('+${item.points}'),
            labelStyle: TextStyle(color: item.triggered ? Colors.white : Colors.black87, fontWeight: FontWeight.w800),
            backgroundColor: item.triggered ? color : Colors.grey.shade200,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('Valor observado: ${item.observedValue}'),
                Text(item.explanation, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BiometricsPanel extends StatelessWidget {
  const _BiometricsPanel({required this.features});

  final Map<String, dynamic> features;

  @override
  Widget build(BuildContext context) {
    final items = <String, String>{
      'Sintoma principal': _text('chiefComplaint'),
      'Tempo de evolução': _text('evolutionTime'),
      'Histórico relevante': _history(),
      'Local principal da dor': _text('painLocation'),
      'Amostra de áudio': _text('audioSampleStatus'),
      'Sintomas citados no áudio': _list('audioSymptoms'),
      'Transcrição/resumo do áudio': _text('audioTranscript'),
      'Frequência cardíaca estimada': _value('heartRate', 'bpm'),
      'Frequência respiratória estimada': _value('respiratoryRate', 'irpm'),
      'Oxigenação estimada por imagem': _value('oxygenationProxyPercent', '%'),
      'Perfusão da pele por imagem': _percent('skinPerfusionProxy'),
      'Dor informada': _value('painLevel', '/10'),
      'Enchimento capilar estimado': _value('capillaryRefillSeconds', 's'),
      'Estresse vocal estimado': _percent('vocalStress'),
      'Dificuldade respiratória estimada': _percent('breathingDifficulty'),
      'Sinal indireto de baixa saturação': features['spo2LowEstimated'] == true ? 'Sim' : 'Não',
      'Glicemia informada': _value('glucoseMgDl', 'mg/dL'),
    }..removeWhere((_, value) => value == 'Não informado');

    if (items.isEmpty) {
      return const Text('Biomedidas: ainda não há sinais suficientes para exibir estimativas.');
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items.entries
          .map(
            (entry) => Chip(
              label: Text('${entry.key}: ${entry.value}'),
              backgroundColor: Colors.white,
            ),
          )
          .toList(),
    );
  }

  String _value(String key, String suffix) {
    final value = features[key];
    if (value == null) return 'Não informado';
    if (value is num) return '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} $suffix';
    return '$value $suffix';
  }

  String _percent(String key) {
    final value = features[key];
    if (value is! num) return 'Não informado';
    return '${(value * 100).round()}%';
  }

  String _text(String key) {
    final value = features[key];
    if (value is! String || value.trim().isEmpty) return 'Não informado';
    return value.trim();
  }

  String _history() {
    final value = features['relevantHistory'];
    if (value is! List || value.isEmpty) return 'Não informado';
    final items = value.map((item) => item.toString().trim()).where((item) => item.isNotEmpty).toList();
    return items.isEmpty ? 'Não informado' : items.join(', ');
  }

  String _list(String key) {
    final value = features[key];
    if (value is! List || value.isEmpty) {
      if (key == 'audioSymptoms' && features['audioTranscript'] != null) {
        return 'Nenhum sintoma reconhecido automaticamente';
      }
      return 'Não informado';
    }
    final items = value.map((item) => item.toString().trim()).where((item) => item.isNotEmpty).toList();
    return items.isEmpty ? 'Não informado' : items.join(', ');
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.title, required this.body, required this.actionLabel, required this.onPressed});

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            Text(body, textAlign: TextAlign.center),
            const SizedBox(height: 32),
            FilledButton(onPressed: onPressed, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
