import 'package:llamadart/llamadart.dart';

import 'android_cpu.dart' if (dart.library.ui) 'android_cpu_flutter.dart';

class LocalInference {
  LlamaEngine? _engine;
  AndroidCpu? _androidCpu;
  int _context = 1024;
  bool _stopped = false;

  Future<void> load(String path, int context, int threads) async {
    await unload();
    _context = context;
    if (AndroidCpu.useForProcess) {
      _androidCpu = await AndroidCpu.load(path, context, threads);
      return;
    }
    _engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
      params: ModelParams(
        contextSize: context,
        numberOfThreads: threads,
        device: ComputeDevice.cpu,
        gpuLayers: 0,
      ),
    );
  }

  Stream<String> reply(
    List<Map<String, dynamic>> turns,
    Map<String, dynamic> settings,
  ) async* {
    final engine = _engine;
    _stopped = false;
    final fallback = _androidCpu;
    if (fallback != null) {
      yield* fallback.reply(turns, settings, _context, () => _stopped);
      return;
    }
    if (engine == null) throw StateError('Load a model first.');
    final system = (settings['system'] as String).trim();
    final messages = [
      if (system.isNotEmpty)
        LlamaChatMessage.fromText(role: LlamaChatRole.system, text: system),
      for (final turn in turns)
        LlamaChatMessage.fromText(
          role: turn['role'] == 'user'
              ? LlamaChatRole.user
              : LlamaChatRole.assistant,
          text: turn['text'],
        ),
    ];
    final first = system.isEmpty ? 0 : 1;
    final output = (settings['output'] as int).clamp(1, _context ~/ 2);
    while (true) {
      final template = await engine.chatTemplate(
        messages,
        includeTokenCount: true,
        enableThinking: false,
      );
      final count =
          template.tokenCount ?? await engine.getTokenCount(template.prompt);
      if (count + output + 4 <= _context) break;
      if (messages.length - first < 3) {
        throw StateError(
          'This message is too long for the loaded context. Shorten it or increase the context and reload.',
        );
      }
      messages.removeRange(first, first + 2);
    }
    if (_stopped) return;
    yield* engine
        .create(
          messages,
          enableThinking: false,
          params: GenerationParams(
            maxTokens: output,
            temp: settings['temperature'],
            topP: settings['topP'],
            topK: settings['topK'],
            penalty: settings['penalty'],
          ),
        )
        .textDeltas();
  }

  void stop() {
    _stopped = true;
    _engine?.cancelGeneration();
    _androidCpu?.stop();
  }

  Future<void> unload() async {
    final engine = _engine;
    stop();
    _engine = null;
    final cpu = _androidCpu;
    _androidCpu = null;
    await cpu?.dispose();
    await engine?.dispose();
  }
}
