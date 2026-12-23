import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const maxModelBytes = 5000000000;
const compatibilityOrder = [
  'Recommended',
  'Compatible',
  'May Be Slow',
  'Compatibility Unknown',
  'Insufficient RAM',
  'Insufficient Storage',
  'Unsupported device architecture',
  'Model too large for 32-bit',
];

Future<String> validateModel(String path, int bytes, {String? expectedHash}) =>
    Isolate.run(() async {
      final file = File(path);
      if (bytes < 24 || bytes > maxModelBytes || await file.length() != bytes) {
        throw const FormatException('Incomplete file or model exceeds 5 GB.');
      }
      final reader = await file.open();
      try {
        final head = await reader.read(24);
        final data = ByteData.sublistView(head);
        if (String.fromCharCodes(head.take(4)) != 'GGUF' ||
            ![2, 3].contains(data.getUint32(4, Endian.little)) ||
            data.getUint64(8, Endian.little) == 0 ||
            data.getUint64(16, Endian.little) == 0) {
          throw const FormatException('Invalid or unsupported GGUF header.');
        }
      } finally {
        await reader.close();
      }
      final hash = (await sha256.bind(file.openRead()).first).toString();
      if (expectedHash != null && hash != expectedHash) {
        throw const FormatException('SHA-256 mismatch. Download a fresh copy.');
      }
      return hash;
    });

String sizeLabel(num? bytes) => bytes == null
    ? 'Unavailable'
    : bytes >= 1e9
    ? '${(bytes / 1e9).toStringAsFixed(2)} GB'
    : '${(bytes / 1e6).toStringAsFixed(1)} MB';
const categories = [
  'Ultra Lightweight',
  'Lightweight',
  'Balanced',
  'Advanced',
  'Powerful',
];
int category(int bytes) => bytes < 500000000
    ? 0
    : bytes < 1000000000
    ? 1
    : bytes < 2000000000
    ? 2
    : bytes < 3000000000
    ? 3
    : 4;
int suggestedRam(int bytes) => bytes <= 250000000
    ? 3
    : bytes <= 800000000
    ? 4
    : bytes <= 1500000000
    ? 6
    : bytes <= 3000000000
    ? 8
    : bytes <= 4000000000
    ? 12
    : 16;
