import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_llm_app/services/files.dart';

void main() {
  test('catalogue pins every artifact below the size cap', () {
    final list = jsonDecode(
      File('assets/data/model_catalogue.json').readAsStringSync(),
    ) as List;
    expect(list.length, 17);
    for (final m in list) {
      expect(
        m['url'],
        matches(RegExp(r'^https://huggingface\.co/.+/resolve/[0-9a-f]{40}/')),
      );
      expect(m['hash'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(m['bytes'], inInclusiveRange(24, maxModelBytes));
      expect(m.containsKey('template'), isFalse);
    }
    expect(list.map((m) => category(m['bytes'])).toSet().length, 5);
  });
  test('file verification enforces size, magic and checksum', () async {
    final dir = await Directory.systemTemp.createTemp('gguf-test');
    addTearDown(() => dir.delete(recursive: true));
    final f = File('${dir.path}/example');
    final header = Uint8List(25);
    header.setAll(0, ascii.encode('GGUF'));
    header[4] = 3;
    header[8] = 1;
    header[16] = 1;
    await f.writeAsBytes(header);
    final hash = sha256.convert(header).toString();
    expect(await validateModel(f.path, 25, expectedHash: hash), hash);
    await expectLater(validateModel(f.path, 24), throwsFormatException);
    await expectLater(
      validateModel(f.path, 25, expectedHash: 'wrong'),
      throwsFormatException,
    );
    header[0] = 0;
    await f.writeAsBytes(header);
    await expectLater(validateModel(f.path, 25), throwsFormatException);
  });
  test('large file categories retain 64-bit sizes', () {
    expect(category(4920739232), 4);
    expect(suggestedRam(4920739232), 16);
  });
}
