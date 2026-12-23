import 'dart:io';

import 'package:local_llm_app/services/inference.dart';
import 'package:local_llm_app/services/files.dart';

Future<void> main(List<String> args) async {
  final path = args.single;
  await validateModel(
    path,
    105454432,
    expectedHash:
        '2e8040ceae7815abe0dcb3540b9995eaa1fa0d2ca9e797d0a635ae4433c68c2d',
  );
  final engine = LocalInference();
  try {
    await engine.load(path, 1024, 4);
    final output = await engine
        .reply(
          [
            {'role': 'user', 'text': 'Name the capital of France.'},
          ],
          {
            'system': '',
            'output': 32,
            'temperature': 0.7,
            'topP': 0.9,
            'topK': 40,
            'penalty': 1.1,
          },
        )
        .join();
    if (output.trim().isEmpty) throw StateError('Empty completion');
    stdout.writeln(output);
  } finally {
    await engine.unload();
  }
}
