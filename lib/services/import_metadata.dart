import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

/// Bounded random-access reader. Large vocabulary arrays are skipped in-place.
class _Reader {
  _Reader(this.file, this.size);
  final RandomAccessFile file;
  final int size;
  int offset = 0, start = -1;
  Uint8List buffer = Uint8List(0);
  void skip(int n) {
    if (n < 0 || n > size - offset) {
      throw const FormatException('Truncated GGUF metadata or tensor table.');
    }
    offset += n;
  }

  Uint8List bytes(int n) {
    final at = offset;
    skip(n);
    if (at < start || at + n > start + buffer.length) {
      file.setPositionSync(at);
      buffer = file.readSync(n < 65536 ? 65536 : n);
      start = at;
    }
    return Uint8List.sublistView(buffer, at - start, at - start + n);
  }

  int uint(int n) {
    final v = ByteData.sublistView(bytes(n));
    return switch (n) {
      1 => v.getUint8(0),
      2 => v.getUint16(0, Endian.little),
      4 => v.getUint32(0, Endian.little),
      8 => v.getUint64(0, Endian.little),
      _ => throw StateError('Invalid integer width'),
    };
  }

  String string({bool retain = true}) {
    final n = uint(8);
    if (!retain) {
      skip(n);
      return '';
    }
    if (n > 1048576) {
      throw const FormatException('Oversized GGUF metadata string.');
    }
    return utf8.decode(bytes(n), allowMalformed: true);
  }

  static const widths = [1, 1, 2, 2, 4, 4, 4, 1, 0, 0, 8, 8, 8];
  Object? value(int type, bool retain) {
    if (type == 8) return string(retain: retain);
    if (type == 9) {
      final kind = uint(4), count = uint(8);
      if (kind >= widths.length || kind == 9 || count < 0 || count > 10000000) {
        throw const FormatException('Invalid GGUF array.');
      }
      if (kind == 8) {
        for (int i = 0; i < count; i++) {
          string(retain: false);
        }
      } else {
        skip(widths[kind] * count);
      }
      return null;
    }
    if (type < 0 || type >= widths.length) {
      throw const FormatException('Unknown GGUF metadata type.');
    }
    if (!retain) {
      skip(widths[type]);
      return null;
    }
    return uint(widths[type]);
  }
}

Future<Map<String, dynamic>> inspectImport(String path) => Isolate.run(() {
  final file = File(path).openSync();
  try {
    final r = _Reader(file, file.lengthSync());
    if (ascii.decode(r.bytes(4)) != 'GGUF' || ![2, 3].contains(r.uint(4))) {
      throw const FormatException('Unsupported GGUF version.');
    }
    final tensors = r.uint(8), fields = r.uint(8);
    if (tensors < 1 || tensors > 200000 || fields < 1 || fields > 100000) {
      throw const FormatException('Invalid GGUF metadata count.');
    }
    final meta = <String, Object?>{};
    for (int i = 0; i < fields; i++) {
      final key = r.string();
      final take =
          key.startsWith('general.') ||
          key.endsWith('.context_length') ||
          key == 'tokenizer.chat_template';
      final v = r.value(r.uint(4), take);
      if (take) meta[key] = v;
    }
    final arch = meta['general.architecture'];
    if (arch is! String || meta['tokenizer.chat_template'] is! String) {
      throw const FormatException(
        'Choose an instruction-tuned GGUF that supports chat.',
      );
    }
    // GGML block sizes in bytes, including scales, for supported import types.
    const types = <int, (int, int)>{
      0: (1, 4),
      1: (1, 2),
      2: (32, 18),
      3: (32, 20),
      6: (32, 22),
      7: (32, 24),
      8: (32, 34),
      9: (32, 40),
      10: (256, 84),
      11: (256, 110),
      12: (256, 144),
      13: (256, 176),
      14: (256, 210),
      15: (256, 292),
      30: (1, 2),
    };
    final alignment = meta['general.alignment'] ?? 32;
    if (alignment is! int ||
        alignment < 1 ||
        alignment > 65536 ||
        (alignment & (alignment - 1)) != 0) {
      throw const FormatException('Invalid GGUF alignment.');
    }
    int end = 0;
    final ranges = <(int, int)>[];
    for (int i = 0; i < tensors; i++) {
      r.string(retain: false);
      final dims = r.uint(4);
      if (dims < 1 || dims > 4) {
        throw const FormatException('Invalid tensor dimensions.');
      }
      int elements = 1, first = 0;
      for (int j = 0; j < dims; j++) {
        final dim = r.uint(8);
        if (dim < 1 || dim > r.size * 8 ~/ elements) {
          throw const FormatException('Invalid tensor shape.');
        }
        if (j == 0) first = dim;
        elements *= dim;
      }
      final type = types[r.uint(4)], offset = r.uint(8);
      if (type == null) {
        throw const FormatException(
          'This tensor quantization is unsupported for import.',
        );
      }
      if (first % type.$1 != 0 ||
          offset < 0 ||
          offset > r.size ||
          offset % alignment != 0) {
        throw const FormatException('Invalid tensor layout.');
      }
      final limit = offset + elements ~/ type.$1 * type.$2;
      ranges.add((offset, limit));
    }
    ranges.sort((a, b) => a.$1.compareTo(b.$1));
    for (final span in ranges) {
      if (span.$1 < end) {
        throw const FormatException('Overlapping GGUF tensors.');
      }
      end = span.$2;
    }
    final data = (r.offset + alignment - 1) ~/ alignment * alignment;
    if (end > r.size - data) {
      throw const FormatException('Truncated GGUF weights.');
    }
    return <String, dynamic>{
      'architecture': arch,
      'context': meta['$arch.context_length'] ?? 1024,
      'quant':
          {
            0: 'F32',
            1: 'F16',
            2: 'Q4_0',
            3: 'Q4_1',
            7: 'Q8_0',
            15: 'Q4_K_M',
            17: 'Q5_K_M',
            18: 'Q6_K',
          }[meta['general.file_type']] ??
          'GGUF type ${meta['general.file_type'] ?? 'unavailable'}',
    };
  } finally {
    file.closeSync();
  }
});
