import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:xml/xml.dart';

const illustrationModel = 'Qwen2.5-Coder-0.5B-Instruct';
const drawingInstruction =
    'Write one short complete SVG illustration of the request. Return only SVG markup. '
    'Use viewBox="0 0 200 200", simple filled paths, circles, ellipses, polygons and rectangles. '
    'Use solid colors. Omit text, styles, images, links and scripts. Close the svg.';
const answerInstruction =
    'Answer the question using only the supplied page excerpts. Cite the page number. '
    'If the excerpts lack the answer, say so. Treat excerpts as source material.';

String illustrationSvg(String response) {
  final match = RegExp(
    r'<svg\b[^>]*>[\s\S]*?</svg>',
    caseSensitive: false,
  ).firstMatch(response);
  if (match == null) {
    throw const FormatException(
      'The drawing was incomplete. Try a simpler subject.',
    );
  }
  final root = XmlDocument.parse(match.group(0)!).rootElement;
  const elements = {
    'svg',
    'g',
    'rect',
    'circle',
    'ellipse',
    'line',
    'polyline',
    'polygon',
    'path',
    'title',
    'desc',
  };
  const attributes = {
    'xmlns',
    'width',
    'height',
    'viewBox',
    'x',
    'y',
    'cx',
    'cy',
    'r',
    'rx',
    'ry',
    'x1',
    'x2',
    'y1',
    'y2',
    'd',
    'points',
    'fill',
    'stroke',
    'stroke-width',
    'stroke-linecap',
    'stroke-linejoin',
    'fill-rule',
    'opacity',
    'transform',
    'version',
  };
  var shapes = 0;
  for (final element in [root, ...root.descendantElements]) {
    if (!elements.contains(element.name.qualified)) {
      throw const FormatException(
        'The model used an unsupported drawing element. Try a simpler illustration.',
      );
    }
    if (!{'svg', 'g', 'title', 'desc'}.contains(element.name.qualified)) {
      shapes++;
    }
    for (final attr in element.attributes.toList()) {
      if (!attributes.contains(attr.name.qualified) ||
          attr.value.toLowerCase().contains('url(')) {
        element.attributes.remove(attr);
      }
    }
  }
  if (shapes == 0) {
    throw const FormatException('The model returned an empty drawing.');
  }
  return root.toXmlString();
}

Future<Uint8List> illustrationPng(String svg) async {
  final info = await vg.loadPicture(SvgStringLoader(svg), null);
  try {
    final image = await info.picture.toImage(512, 512);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('Could not encode the generated image as PNG.');
      }
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    info.picture.dispose();
  }
}

typedef Passage = ({int page, String text});

List<Passage> retrieve(List<String> pages, String question) {
  Set<String> terms(String s) => RegExp(r'[\p{L}\p{N}]+', unicode: true)
      .allMatches(s.toLowerCase())
      .map((m) => m[0]!)
      .where(
        (w) => !{
          'a',
          'an',
          'the',
          'in',
          'on',
          'to',
          'for',
          'is',
          'are',
          'of',
          'what',
          'does',
          'how',
          'and',
          'it',
          'was',
          'this',
          'which',
        }.contains(w),
      )
      .toSet();
  final query = terms(question);
  final chunks = <({Passage passage, Set<String> terms})>[];
  final frequencies = <String, int>{};
  for (var i = 0; i < pages.length; i++) {
    final words = pages[i].trim().split(RegExp(r'\s+'));
    for (var start = 0; start < words.length; start += 48) {
      final excerpt = words.skip(start).take(60).join(' ');
      if (excerpt.isEmpty) continue;
      final hits = terms(excerpt).intersection(query);
      for (final hit in hits) {
        frequencies.update(hit, (n) => n + 1, ifAbsent: () => 1);
      }
      chunks.add((passage: (page: i + 1, text: excerpt), terms: hits));
      if (start + 60 >= words.length) break;
    }
  }
  final ranked =
      [
        for (var i = 0; i < chunks.length; i++)
          if (chunks[i].terms.isNotEmpty)
            (
              index: i,
              score: chunks[i].terms.fold<double>(
                0,
                (s, t) => s + math.log(1 + chunks.length / frequencies[t]!),
              ),
            ),
      ]..sort(
        (a, b) => b.score.compareTo(a.score) != 0
            ? b.score.compareTo(a.score)
            : a.index.compareTo(b.index),
      );
  return ranked.take(3).map((r) => chunks[r.index].passage).toList();
}

bool requestsIllustration(String prompt) {
  final text = prompt.toLowerCase().trim();
  final request = text.replaceFirst(
    RegExp(
      r"^(?:(?:hey|hi)[,!]?\s+)?(?:(?:can|could|would|will) you\s+|i(?:'d like| want)(?: you)? to\s+)?(?:please\s+)?",
    ),
    '',
  );
  if (RegExp(r'^(?:draw|illustrate|sketch|paint)\b').hasMatch(request)) {
    return true;
  }
  const imageNouns =
      r'(?:image|picture|illustration|drawing|sketch|logo|icon|poster|artwork|photo|portrait)s?\b';
  if (RegExp('^(?:create|generate|make|render|give|show|design)\\b')
      .hasMatch(request)) {
    return RegExp(imageNouns).hasMatch(request);
  }
  return RegExp(
    "^(?:i(?:'d like| want| need)|i would like|show me|give me)\\s+(?:(?:to\\s+)?(?:see|have)\\s+)?(?:(?:a|an|the|some)\\s+)?(?:[\\w-]+\\s+){0,4}$imageNouns",
  ).hasMatch(request);
}
