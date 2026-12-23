import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:local_llm_app/services/inference.dart';
import 'package:local_llm_app/services/files.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('installed starter model generates text without network access', (
    tester,
  ) async {
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/models/SmolLM2-135M-Instruct.gguf';
    await validateModel(
      path,
      105454432,
      expectedHash:
          '2e8040ceae7815abe0dcb3540b9995eaa1fa0d2ca9e797d0a635ae4433c68c2d',
    );
    final engine = LocalInference();
    addTearDown(engine.unload);
    await engine.load(path, 1024, 2);
    final output = await engine
        .reply(
          [
            {'role': 'user', 'text': 'Write a short greeting.'},
          ],
          {
            'system': '',
            'output': 20,
            'temperature': 0.7,
            'topP': 0.9,
            'topK': 40,
            'penalty': 1.1,
          },
        )
        .join();
    expect(output.trim(), isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
