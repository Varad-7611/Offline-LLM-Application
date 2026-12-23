import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import 'store.dart';

Future<Row?> pickChatAttachment({required bool pdf}) async {
  const native = MethodChannel('dev.localdesk/documents');
  final id = DateTime.now().microsecondsSinceEpoch.toString();
  final selection = await FilePicker.pickFiles(
    type: pdf ? FileType.custom : FileType.image,
    allowedExtensions: pdf ? ['pdf'] : null,
  );
  if (selection.isEmpty) return null;
  final file = selection.single;

  final temp = await Directory.systemTemp.createTemp('localdesk-input-');
  try {
    final copy = File('${temp.path}/input');
    final sink = copy.openWrite();
    try {
      await sink.addStream(file.readAsByteStream());
    } finally {
      await sink.close();
    }
    final args = {'path': copy.path};
    if (pdf) {
      final pages = await native.invokeListMethod<String>('pdf', args) ?? [];
      if (pages.every((p) => p.trim().isEmpty)) {
        throw StateError('No readable text found in this PDF.');
      }
      return {'id': id, 'name': file.name, 'type': 'pdf', 'pages': pages};
    } else {
      final analysis = await native.invokeMapMethod<String, dynamic>(
        'image',
        args,
      );
      final preview = analysis?['preview'];
      if (preview is! Uint8List || preview.isEmpty) {
        throw StateError('Could not prepare an image preview.');
      }
      final labels = (analysis?['labels'] as List? ?? []).join(', ');
      final text = (analysis?['text'] as String? ?? '').trim();
      final result = [
        if (labels.isNotEmpty) 'Image labels\n$labels',
        if (text.isNotEmpty) 'Recognized text\n$text',
        if (text.isEmpty && labels.isEmpty)
          'No text or recognizable subjects found.',
      ].join('\n\n');
      return {
        'id': id,
        'name': file.name,
        'type': 'image',
        'analysis': result,
        'preview': base64Encode(preview),
      };
    }
  } finally {
    await temp.delete(recursive: true);
  }
}
