import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:local_llm_app/app.dart';

void main() {
  testWidgets('onboarding explains local storage and opens the app', (
    tester,
  ) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(home: Onboarding(() => finished = true)),
    );
    expect(find.text('Keep it on your device'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    expect(finished, isTrue);
  });
}
