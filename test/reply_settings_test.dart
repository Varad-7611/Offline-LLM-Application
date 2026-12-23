import 'package:flutter_test/flutter_test.dart';
import 'package:local_llm_app/services/reply_settings.dart';

void main() {
  const model = 'SmolLM2-135M-Instruct';
  const saved = {'system': '', 'output': 256, 'temperature': 0.7};

  test('a standalone SmolLM2 greeting gets a short generated turn', () {
    for (final text in ['Hi', 'HELLO!', 'Hey there 👋']) {
      final turn = settingsForReply(model, text, saved);
      expect(turn['system'], isNotEmpty);
      expect(turn['output'], 32);
      expect(turn['temperature'], saved['temperature']);
    }
    expect(saved['system'], isEmpty);
  });

  test('questions and explicit system prompts keep their settings', () {
    for (final text in [
      'Hi, give me hello world code in Python',
      'What is hello world?',
    ]) {
      expect(settingsForReply(model, text, saved), saved);
    }
    final custom = {...saved, 'system': 'Answer in Hindi.'};
    expect(settingsForReply(model, 'Hi', custom), custom);
    expect(settingsForReply('other-model', 'Hi', saved), saved);
  });
}
