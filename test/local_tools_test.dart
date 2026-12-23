import 'package:flutter_test/flutter_test.dart';
import 'package:local_llm_app/services/local_tools.dart';

void main() {
  test(
    'chat routes direct illustration requests and keeps explanations in text',
    () {
      expect(
        requestsIllustration(
          'can you create a image of bmw car with a driving a car',
        ),
        isTrue,
      );
      expect(requestsIllustration("I'd like an image of a BMW"), isTrue);
      expect(requestsIllustration('Show me a picture of a mountain'), isTrue);
      expect(requestsIllustration('Draw a car'), isTrue);
      expect(requestsIllustration('How do I generate an image?'), isFalse);
      expect(requestsIllustration('Explain this picture'), isFalse);
    },
  );
  test('retrieval preserves original page numbers across empty pages', () {
    final hits = retrieve([
      'The station opened in 2009.',
      '',
      'Juniper telescope opened in 2012.',
    ], 'When did the Juniper telescope open?');
    expect(hits.first.page, 3);
    expect(hits.first.text, contains('2012'));
    expect(retrieve(['The station opened.'], 'telescope'), isEmpty);
  });
  test(
    'illustration accepts fenced local geometry and rejects external images',
    () {
      expect(
        illustrationSvg(
          'Here is the drawing: <svg viewBox="0 0 10 10"><circle cx="5" cy="5" r="4"/></svg>',
        ),
        contains('<circle'),
      );
      expect(
        () => illustrationSvg(
          '<svg><image href="https://example.org/photo"/></svg>',
        ),
        throwsFormatException,
      );
      expect(() => illustrationSvg('<svg><circle'), throwsFormatException);
    },
  );
  test('illustrations rasterize to PNG bytes', () async {
    final png = await illustrationPng(
      illustrationSvg(
        '<svg viewBox="0 0 10 10"><circle cx="5" cy="5" r="4" fill="#ff0000"/></svg>',
      ),
    );
    expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
  });
}
