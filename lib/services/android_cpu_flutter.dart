import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter_gguf/flutter_gguf.dart';

class AndroidCpu {
  AndroidCpu._(this.model);
  final LlamaModel model;

  static bool get useForProcess =>
      Platform.isAndroid &&
      (Abi.current() == Abi.androidArm || Abi.current() == Abi.androidX64);

  static Future<AndroidCpu> load(String path, int context, int threads) async =>
      AndroidCpu._(
        await LlamaModel.load(
          path,
          params: ModelParams(
            contextSize: context,
            threads: threads,
            gpuLayers: 0,
          ),
        ),
      );

  Stream<String> reply(
    List<Map<String, dynamic>> turns,
    Map<String, dynamic> settings,
    int context,
    bool Function() stopped,
  ) async* {
    final system = (settings['system'] as String).trim();
    final history = [
      if (system.isNotEmpty) ChatMessage.system(system),
      for (final turn in turns)
        ChatMessage(role: turn['role'], content: turn['text']),
    ];
    final first = system.isEmpty ? 0 : 1;
    final limit = (settings['output'] as int).clamp(1, context ~/ 2);
    late String prompt;
    while (!stopped()) {
      prompt = await model.applyChatTemplate(history);
      if (prompt.trim().isEmpty) {
        throw StateError(
          'This model cannot format conversations on this CPU. Choose another instruction model.',
        );
      }
      final tokens = await model.tokenize(prompt);
      if (tokens.isEmpty) {
        throw StateError('The model could not tokenize this prompt.');
      }
      if (tokens.length + limit + 4 <= context) break;
      if (history.length - first < 3) {
        throw StateError(
          'Shorten the message or system prompt to fit the context window.',
        );
      }
      history.removeRange(first, first + 2);
    }
    if (stopped()) return;
    await for (final token in model.generate(
      prompt,
      params: SamplingParams(
        maxTokens: limit,
        temperature: settings['temperature'],
        topP: settings['topP'],
        topK: settings['topK'],
        penaltyRepeat: settings['penalty'],
      ),
    )) {
      if (stopped()) return;
      yield token;
    }
  }

  void stop() => model.stop();
  Future<void> dispose() => model.dispose();
}
