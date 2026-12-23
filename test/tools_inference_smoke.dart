import 'dart:io';

import 'package:local_llm_app/services/files.dart';
import 'package:local_llm_app/services/inference.dart';
import 'package:local_llm_app/services/local_tools.dart';

Future<void> main(List<String> args) async {
  final file = args.single;
  await validateModel(
    file,
    397808288,
    expectedHash:
        '0128e77564e43d40682f82d7ebe8a9abdf0c24c8f55fa85629f8cc156b1b6560',
  );
  final engine = LocalInference();
  try {
    await engine.load(file, 1024, 4);
    Future<String> run(String prompt) => engine
        .reply(
          [
            {'role': 'user', 'text': prompt},
          ],
          {
            'system': '',
            'output': 512,
            'temperature': 0.1,
            'topP': 0.9,
            'topK': 40,
            'penalty': 1.1,
          },
        )
        .join();
    final drawing = illustrationSvg(
      await run('$drawingInstruction\n\nA yellow sun in a blue sky'),
    );
    stdout.writeln(drawing);
    final sources = retrieve([
      'The station opened in 2012.',
      'The observatory telescope is named Juniper.',
    ], 'What is the telescope named?');
    final excerpts = sources
        .map((p) => 'Page ${p.page}: ${p.text}')
        .join('\n\n');
    final answer = await run(
      '$answerInstruction\n\n$excerpts\n\nQuestion: What is the telescope named?',
    );
    stdout.writeln(answer);
    if (!answer.toLowerCase().contains('juniper')) {
      throw StateError('Missing grounded answer');
    }
  } finally {
    await engine.unload();
  }
}
