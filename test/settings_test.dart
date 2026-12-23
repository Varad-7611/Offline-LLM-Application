import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:local_llm_app/controllers/workspace.dart';
import 'package:local_llm_app/screens/settings.dart';

class _SettingsWorkspace extends ChangeNotifier implements Workspace {
  @override
  final settings = <String, dynamic>{
    'wifi': true,
    'parallel': 1,
    'notifications': true,
    'background': true,
    'scale': 1.0,
    'theme': 'system',
    'threads': 4,
    'context': 1024,
    'output': 256,
    'temperature': 0.7,
    'topP': 0.9,
    'topK': 40,
    'penalty': 1.1,
    'system': '',
    'text': 16,
  };

  @override
  AndroidDeviceInfo? get device => null;

  @override
  Map<String, Map<String, dynamic>> get local => {};

  @override
  bool get generating => false;

  @override
  Future<void> pref(String key, dynamic value) async {
    settings[key] = value;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _SettingsWorkspace workspace;

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workspaceProvider.overrideWith((ref) => workspace)],
        child: const MaterialApp(home: Scaffold(body: Settings())),
      ),
    );
  }

  setUp(() {
    workspace = _SettingsWorkspace();
  });

  testWidgets('a setting choice saves and updates its value immediately', (
    tester,
  ) async {
    await pumpSettings(tester);

    await tester.tap(find.text('system').first);
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog), findsOneWidget);
    await tester.tap(find.text('dark').last);
    await tester.pumpAndSettle();

    expect(workspace.settings['theme'], 'dark');
    expect(find.text('dark'), findsOneWidget);
  });

  testWidgets('shows the upcoming model message at the bottom of settings', (
    tester,
  ) async {
    await pumpSettings(tester);

    await tester.scrollUntilVisible(
      find.text('New Model Coming Soon'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('New Model Coming Soon'), findsOneWidget);
  });

  testWidgets('info button explains chat text size in plain language', (
    tester,
  ) async {
    await pumpSettings(tester);

    await tester.tap(find.byTooltip('About Chat text size'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Changes how large messages look on your screen. It does not change the AI’s answers.',
      ),
      findsOneWidget,
    );
  });
}
