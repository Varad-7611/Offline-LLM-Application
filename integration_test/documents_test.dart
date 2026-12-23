import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:local_llm_app/services/local_tools.dart';
import 'package:local_llm_app/services/inference.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dev.localdesk/documents');
  testWidgets('bundled recognizer reads a PNG and retrieves a real PDF page', (
    tester,
  ) async {
    final dir = await Directory.systemTemp.createTemp('document-smoke');
    addTearDown(() => dir.delete(recursive: true));
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
    final paragraph =
        (ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: 42))
              ..pushStyle(ui.TextStyle(color: const ui.Color(0xff000000)))
              ..addText('Juniper Observatory'))
            .build()
          ..layout(const ui.ParagraphConstraints(width: 600));
    canvas.drawParagraph(paragraph, const ui.Offset(20, 30));
    final img = await recorder.endRecording().toImage(600, 120);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final imageFile = await File('${dir.path}/sign.png')
        .writeAsBytes(png!.buffer.asUint8List());
    final analysis = await channel.invokeMapMethod<String, dynamic>('image', {
      'path': imageFile.path,
    });
    expect((analysis!['text'] as String).toLowerCase(), contains('juniper'));
    expect(analysis['labels'], isA<List>());
    final preview = analysis['preview'] as List<int>;
    expect(preview.take(3), [0xff, 0xd8, 0xff]);
    const stream = 'BT /F1 24 Tf 30 150 Td (Juniper Observatory) Tj ET';
    final objects = [
      '<< /Type /Catalog /Pages 2 0 R >>',
      '<< /Type /Pages /Count 1 /Kids [3 0 R] >>',
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 400 240] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    ];
    final pdf = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[];
    for (final (i, obj) in objects.indexed) {
      offsets.add(pdf.length);
      pdf.write('${i + 1} 0 obj\n$obj\nendobj\n');
    }
    final start = pdf.length;
    pdf.write('xref\n0 6\n0000000000 65535 f \n');
    for (final offset in offsets) {
      pdf.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    pdf.write('trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n$start\n%%EOF\n');
    final document = await File('${dir.path}/sample.pdf')
        .writeAsBytes(ascii.encode(pdf.toString()));
    final pages = await channel.invokeListMethod<String>('pdf', {
      'path': document.path,
    });
    expect(retrieve(pages!, 'Which observatory?').single.page, 1);
    expect(pages.first.toLowerCase(), contains('juniper'));
    const path = String.fromEnvironment('TOOL_MODEL_PATH');
    if (path.isNotEmpty) {
      final engine = LocalInference();
      addTearDown(engine.unload);
      await engine.load(path, 1024, 2);
      Future<String> run(String input) => engine
          .reply(
            [
              {'role': 'user', 'text': input},
            ],
            {
              'system': '',
              'output': 384,
              'temperature': 0.1,
              'topP': 0.9,
              'topK': 40,
              'penalty': 1.1,
            },
          )
          .join();
      final excerpt = retrieve(pages, 'Which observatory?').first;
      final answer = await run(
        '$answerInstruction\n\nPage ${excerpt.page}: ${excerpt.text}\n\nQuestion: Which observatory is named?',
      );
      expect(answer.toLowerCase(), contains('juniper'));
      final svg = illustrationSvg(
        await run('$drawingInstruction\n\nA red circle'),
      );
      expect(svg, contains('<svg'));
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
