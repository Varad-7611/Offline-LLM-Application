import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart' hide Row;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../services/library.dart';
import '../services/store.dart';
import '../services/inference.dart';
import '../services/reply_settings.dart';
import '../services/files.dart';
import '../services/local_tools.dart';

final workspaceProvider = ChangeNotifierProvider((ref) => Workspace());

class Workspace extends Library with WidgetsBindingObserver {
  final engine = LocalInference();
  final chats = <String, Row>{};
  String? selected, active;
  String? loadingModel;
  bool busy = false, ready = false, offline = false;
  String? initError;
  Completer<void>? _generation;
  bool _stopRequested = false;
  StreamSubscription<List<ConnectivityResult>>? network;
  bool get generating => _generation != null;
  Row? get chat => chats[selected];
  String? get remembered {
    final id = settings['default'];
    return id is String && local.containsKey(id) ? id : null;
  }

  List<Row> get messages => (chat?['messages'] as List? ?? []).cast<Row>();
  Future<void> initialize() async {
    try {
      await initLibrary();
      chats.addAll(await store.read('chat'));
      selected = settings['lastChat'];
      // Older versions saved the model with each chat but only saved a default
      // when the user explicitly picked one in Settings.
      if (!settings.containsKey('default')) {
        final recent = chats.values.toList()
          ..sort(
            (a, b) => (b['updated'] ?? '').toString().compareTo(
              (a['updated'] ?? '').toString(),
            ),
          );
        for (final row in recent) {
          if (local.containsKey(row['model'])) {
            await pref('default', row['model']);
            break;
          }
        }
      } else if (settings['default'] != null && remembered == null) {
        await pref('default', null);
      }
      offline = (await Connectivity().checkConnectivity()).contains(
        ConnectivityResult.none,
      );
      network = Connectivity().onConnectivityChanged.listen((r) {
        offline = r.contains(ConnectivityResult.none);
        notifyListeners();
      });
      WidgetsBinding.instance.addObserver(this);
      ready = true;
    } catch (e) {
      initError = e.toString();
    }
    notifyListeners();
  }

  Future<void> select(String? id) async {
    if (generating) return;
    selected = id;
    await pref('lastChat', id);
  }

  Future<void> rename(String id, String title) async {
    if (title.trim().isEmpty) return;
    chats[id]!['title'] = title.trim();
    await store.put('chat', id, chats[id]!);
    notifyListeners();
  }

  Future<void> deleteChat([String? id]) async {
    if (generating) return;
    await store.remove('chat', id);
    if (id == null) {
      chats.clear();
    } else {
      chats.remove(id);
    }
    if (id == null || id == selected) selected = null;
    notifyListeners();
  }

  Future<void> switchTo(String? id, {bool remember = true}) async {
    if (busy) return;
    busy = true;
    loadingModel = id;
    notifyListeners();
    try {
      await stop();
      active = null;
      await engine.unload();
      if (id == null) {
        if (remember) await pref('default', null);
        return;
      }
      final m = local[id]!;
      await refreshDevice();
      final compatibilityStatus = compatibility(m, installed: true);
      if ([
        'Insufficient RAM',
        'Unsupported device architecture',
        'Model too large for 32-bit',
      ].contains(compatibilityStatus)) {
        throw StateError(
          compatibilityStatus == 'Insufficient RAM'
              ? 'There is too little free memory to load this model. Close other apps and try again.'
              : compatibilityStatus == 'Model too large for 32-bit'
              ? 'Choose a smaller model for this 32-bit process. Start with SmolLM2-135M.'
              : 'This Android CPU has no packaged inference runtime.',
        );
      }
      final file = destination(id);
      await validateModel(file.path, m['bytes'], expectedHash: m['hash']);
      final ram = device?.availableRamSize;
      final limit = ram != null && ram > 0 && ram < 1600 ? 1024 : 4096;
      final context = (settings['context'] as int).clamp(
        128,
        (m['context'] as int).clamp(128, limit),
      );
      await engine.load(file.path, context, settings['threads']);
      active = id;
      if (remember && settings['default'] != id) await pref('default', id);
    } finally {
      loadingModel = null;
      busy = false;
      notifyListeners();
    }
  }

  Future<void> removeModel(String id) async {
    if (busy || active == id) {
      throw StateError('Unload this model before deleting it.');
    }
    busy = true;
    notifyListeners();
    try {
      await deleteFile(id);
      if (settings['default'] == id) await pref('default', null);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    _stopRequested = true;
    engine.stop();
    await _generation?.future;
  }

  Row? attachmentById(dynamic id) => chat?['attachments']?[id] as Row?;
  Row? get currentAttachment => attachmentById(chat?['currentAttachment']);

  Future<void> send(
    String prompt, {
    bool regenerate = false,
    bool draw = false,
    Row? attachment,
  }) async {
    if (busy || generating) return;
    Row? previous;
    if (regenerate) {
      if (messages.length < 2 || messages.last['role'] != 'assistant') return;
      previous = messages[messages.length - 2];
      prompt = previous['text'];
      attachment = attachmentById(previous['attachment']);
      draw = previous['draw'] == true;
    }
    draw = draw || requestsIllustration(prompt);
    if (draw) attachment = null;
    final directRead =
        attachment?['type'] == 'image' &&
        (prompt.trim().isEmpty || previous?['directRead'] == true);
    if (directRead) prompt = 'Read this image';
    if (prompt.trim().isEmpty) return;
    final modelId = draw ? illustrationModel : active ?? remembered;
    if (!directRead) {
      if (modelId == null || !local.containsKey(modelId)) {
        throw StateError(
          draw
              ? 'Download $illustrationModel in Explore to create an image.'
              : 'Load a model from Library to ask a question.',
        );
      }
      if (active != modelId) await switchTo(modelId);
      if (active != modelId || busy || generating) return;
    }
    final done = Completer<void>();
    _stopRequested = false;
    _generation = done;
    final now = DateTime.now();
    final id = selected ?? now.microsecondsSinceEpoch.toString();
    selected = id;
    final row = chats.putIfAbsent(
      id,
      () => {
        'id': id,
        'title': prompt.trim().characters.take(52).toString(),
        'created': now.toIso8601String(),
        'messages': <Row>[],
      },
    );
    final turns = (row['messages'] as List).cast<Row>();
    if (regenerate && turns.isNotEmpty && turns.last['role'] == 'assistant') {
      turns.removeLast();
    }
    if (!regenerate) {
      if (attachment != null) {
        (row.putIfAbsent('attachments', () => <String, dynamic>{})
                as Map)[attachment['id']] =
            attachment;
      }
      row['currentAttachment'] = attachment?['id'];
      turns.add({
        if (attachment != null) 'attachment': attachment['id'],
        if (directRead) 'directRead': true,
        if (draw) 'draw': true,
        'role': 'user',
        'text': prompt.trim(),
        'time': now.toIso8601String(),
      });
    }
    final history = List<Row>.of(turns);
    final replySettings = settingsForReply(
      active ?? '',
      history.last['text'] as String,
      settings,
    );
    final response = <String, dynamic>{
      'role': 'assistant',
      'text': '',
      'time': now.toIso8601String(),
      'model': active,
    };
    turns.add(response);
    row['model'] = active;
    row['settings'] = replySettings;
    row['updated'] = now.toIso8601String();
    notifyListeners();
    try {
      await store.put('chat', id, row);
      await pref('lastChat', id);
      if (_stopRequested) return;
      if (directRead) {
        response['text'] = attachment!['analysis'];
        return;
      }
      if (draw) {
        final options = {
          ...settings,
          'system': '',
          'temperature': 0.1,
          'output': 768,
        };
        for (var attempt = 0; attempt < 2; attempt++) {
          final instruction = attempt == 0
              ? drawingInstruction
              : '$drawingInstruction Use at most eight simple shapes. Keep the entire illustration under 150 words.';
          final svg = await engine.reply([
            {'role': 'user', 'text': '$instruction\n\n$prompt'},
          ], options).join();
          if (_stopRequested) return;
          try {
            response['png'] = base64Encode(
              await illustrationPng(illustrationSvg(svg)),
            );
            response['text'] = 'Generated image';
            return;
          } on FormatException {
            if (attempt == 1) {
              response['text'] = 'The model could not finish this illustration. Try a shorter description or regenerate.';
              return;
            }
          }
        }
      }
      if (attachment != null) {
        String evidence;
        if (attachment['type'] == 'pdf') {
          final passages = retrieve(
            (attachment['pages'] as List).cast<String>(),
            prompt,
          );
          if (passages.isEmpty) {
            response['text'] =
                'No matching passage found. Try a name or phrase from the PDF.';
            return;
          }
          response['sources'] = [
            for (final p in passages) {'page': p.page, 'text': p.text},
          ];
          evidence = passages
              .map((p) => 'Page ${p.page}: ${p.text}')
              .join('\n\n');
        } else {
          evidence = attachment['analysis'] as String;
          if (evidence.length > 1600) evidence = evidence.substring(0, 1600);
        }
        final instruction = attachment['type'] == 'pdf'
            ? answerInstruction
            : 'Use only the recognized text and labels to answer. Say if the information is missing.';
        history
          ..clear()
          ..add({
            'role': 'user',
            'text': '$instruction\n\n$evidence\n\nQuestion: $prompt',
          });
        replySettings['system'] = '';
      }
      final clock = Stopwatch()..start();
      var lastPaint = 0, lastSave = 0;
      await for (final token in engine.reply(history, replySettings)) {
        response['text'] += token;
        if (clock.elapsedMilliseconds - lastPaint >= 48) {
          notifyListeners();
          lastPaint = clock.elapsedMilliseconds;
        }
        if (clock.elapsedMilliseconds - lastSave >= 1000) {
          await store.put('chat', id, row);
          lastSave = clock.elapsedMilliseconds;
        }
      }
    } finally {
      try {
        if (response['text'] == '') turns.remove(response);
        await store.put('chat', id, row);
      } finally {
        _generation = null;
        done.complete();
        notifyListeners();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _stopRequested = true;
      engine.stop();
      if (settings['background'] == false) {
        for (final job in jobs.entries.toList()) {
          if (job.value['status'] == 'running') {
            unawaited(
              control(job.key, 'Pause').catchError((Object e) {
                error = e.toString();
                notifyListeners();
              }),
            );
          }
        }
      }
    }
  }

  @override
  void didHaveMemoryPressure() {
    if (!busy) {
      unawaited(
        switchTo(null, remember: false).catchError((Object e) {
          error = e.toString();
          notifyListeners();
        }),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    network?.cancel();
    engine.stop();
    unawaited(engine.unload());
    super.dispose();
  }
}
