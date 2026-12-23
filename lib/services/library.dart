import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'files.dart';
import 'import_metadata.dart';
import 'store.dart';

class Library extends ChangeNotifier {
  final store = LocalStore();
  final catalogue = <String, Row>{},
      local = <String, Row>{},
      jobs = <String, Row>{};
  final downloader = FileDownloader();
  final _locks = <String>{};
  final _checks = <String>{};
  late Directory root;
  AndroidDeviceInfo? device;
  StreamSubscription<TaskUpdate>? updates;
  final settings = <String, dynamic>{
    'wifi': true,
    'parallel': 1,
    'notifications': true,
    'background': true,
    'scale': 1.0,
    'theme': 'system',
    'threads': Platform.numberOfProcessors.clamp(1, 4),
    'context': 1024,
    'output': 256,
    'temperature': 0.7,
    'topP': 0.9,
    'topK': 40,
    'penalty': 1.1,
    'system': '',
    'text': 16,
    'onboard': false,
  };
  String? error;
  File destination(String id) => File(p.join(root.path, 'models', '$id.gguf'));
  File partial(Row model) =>
      File(p.join(root.path, 'downloads', '${model['file']}.download'));
  Future<void> refreshDevice() async {
    if (Platform.isAndroid) device = await DeviceInfoPlugin().androidInfo;
  }

  Future<void> initLibrary() async {
    root = await getApplicationDocumentsDirectory();
    for (final name in ['models', 'downloads']) {
      await Directory(p.join(root.path, name)).create(recursive: true);
    }
    await store.open(p.join(root.path, 'localdesk.db'));
    settings.addAll((await store.read('preferences'))['app'] ?? {});
    for (final row in jsonDecode(
      await rootBundle.loadString('assets/data/model_catalogue.json'),
    )) {
      catalogue[row['id']] = Map<String, dynamic>.from(row);
    }
    local.addAll(await store.read('model'));
    // Recover an import interrupted between the atomic rename and SQLite commit.
    for (final entry in (await store.read('import')).entries) {
      final f = destination(entry.key);
      if (await f.exists()) {
        try {
          await validateModel(
            f.path,
            entry.value['bytes'],
            expectedHash: entry.value['hash'],
          );
          await record(entry.value);
        } on FormatException catch (e) {
          error = e.message;
        }
      }
      await store.remove('import', entry.key);
    }
    for (final id in local.keys.toList()) {
      final file = destination(id);
      if (!await file.exists() || await file.length() != local[id]!['bytes']) {
        local.remove(id);
        await store.remove('model', id);
        error = 'A missing or damaged model was removed from the library.';
      }
    }
    await refreshDevice();
    await configureQueue();
    updateNotifications();
    await updates?.cancel();
    updates = downloader.updates.listen(
      (e) => unawaited(
        handle(e).catchError((Object e) {
          error = e.toString();
          notifyListeners();
        }),
      ),
    );
    await downloader.start(markDownloadedComplete: false);
    for (final r in await downloader.database.allRecords()) {
      if (catalogue.containsKey(r.task.taskId) &&
          !local.containsKey(r.task.taskId)) {
        await status(r.task, r.status, r.progress);
      }
    }
  }

  void updateNotifications() {
    if (settings['notifications'] != true) {
      downloader.configureNotification();
      return;
    }
    downloader.configureNotification(
      running: const TaskNotification(
        'Downloading model',
        '{filename} • {progress}',
      ),
      complete: const TaskNotification(
        'Transfer complete',
        'Open Offline LLM to verify the model.',
      ),
      progressBar: true,
    );
  }

  Future<void> configureQueue() async {
    await downloader.configure(
      globalConfig: (
        Config.holdingQueue,
        (settings['parallel'] as int, null, null),
      ),
      androidConfig: [
        (Config.runInForeground, true),
        (Config.useCacheDir, Config.never),
        (Config.checkAvailableSpace, 64),
      ],
    );
  }

  Future<void> pref(String key, dynamic value) async {
    settings[key] = value;
    await store.put('preferences', 'app', settings);
    if (key == 'parallel') await configureQueue();
    if (key == 'notifications') updateNotifications();
    notifyListeners();
  }

  String compatibility(Row m, {bool installed = false}) {
    final d = device;
    // The bundled CPU runtime must match the running app process. Android's
    // device-wide ABI inventory can be incomplete or describe other processes.
    if (Platform.isAndroid &&
        ![
          Abi.androidArm,
          Abi.androidArm64,
          Abi.androidX64,
        ].contains(Abi.current())) {
      return 'Unsupported device architecture';
    }
    if (Platform.isAndroid &&
        Abi.current() == Abi.androidArm &&
        (m['bytes'] as int) >= 2147483648) {
      return 'Model too large for 32-bit';
    }
    if (d == null) return 'Compatibility Unknown';
    final bytes = m['bytes'] as int;
    if (!installed && d.freeDiskSize > 0 && d.freeDiskSize < bytes + 64000000) {
      return 'Insufficient Storage';
    }
    if (d.availableRamSize > 0 &&
        d.availableRamSize * 1048576 < bytes + 128000000) {
      return 'Insufficient RAM';
    }
    if (d.physicalRamSize <= 0) return 'Compatibility Unknown';
    final ram = d.physicalRamSize / 1024;
    if (ram >= suggestedRam(bytes) * 0.9) return 'Recommended';
    return ram >= suggestedRam(bytes) * 0.75 ? 'Compatible' : 'May Be Slow';
  }

  Future<void> enqueue(Row m) async {
    final String id = m['id'];
    if (local.containsKey(id) || !_locks.add(id)) return;
    try {
      if (![
        null,
        'failed',
        'notFound',
        'canceled',
      ].contains(jobs[id]?['status'])) {
        return;
      }
      await refreshDevice();
      if (compatibility(m) == 'Insufficient Storage') {
        throw StateError('Free up storage before downloading.');
      }
      if (settings['notifications'] == true) {
        await downloader.permissions.request(PermissionType.notifications);
      }
      final task = DownloadTask(
        taskId: id,
        url: m['url'],
        filename: '${m['file']}.download',
        directory: 'downloads',
        baseDirectory: BaseDirectory.applicationDocuments,
        updates: Updates.statusAndProgress,
        allowPause: true,
        requiresWiFi: settings['wifi'],
        retries: 4,
      );
      jobs[id] = {'task': task, 'status': 'enqueued', 'progress': 0.0};
      notifyListeners();
      try {
        if (!await downloader.enqueue(task)) {
          throw StateError('Android could not schedule the download.');
        }
      } catch (e) {
        jobs[id] = {
          'task': task,
          'status': 'failed',
          'progress': 0.0,
          'reason': e.toString(),
        };
        notifyListeners();
        rethrow;
      }
    } finally {
      _locks.remove(id);
    }
  }

  Future<void> handle(TaskUpdate e) async {
    final id = e.task.taskId;
    if (!catalogue.containsKey(id) || local.containsKey(id)) return;
    if (e is TaskStatusUpdate) {
      await status(
        e.task,
        e.status,
        jobs[id]?['progress'] ?? 0.0,
        reason: e.exception?.description,
      );
    } else if (e is TaskProgressUpdate &&
        e.progress >= 0 &&
        !_checks.contains(id)) {
      jobs[id] = {
        'status': 'running',
        'progress': e.progress,
        'task': e.task,
        'speed': e.networkSpeed,
        'eta': e.timeRemaining.inSeconds,
      };
      notifyListeners();
    }
  }

  Future<void> status(
    Task task,
    TaskStatus state,
    double progress, {
    String? reason,
  }) async {
    final id = task.taskId;
    if (local.containsKey(id) || _checks.contains(id)) return;
    jobs[id] = {
      'status': state.name,
      'progress': progress.clamp(0.0, 1.0),
      'task': task,
      'reason': reason,
    };
    if (state == TaskStatus.complete) {
      _checks.add(id);
      jobs[id]!['status'] = 'verifying';
      notifyListeners();
      final m = catalogue[id]!;
      final part = partial(m), file = destination(id);
      try {
        final candidate = await part.exists() ? part : file;
        await validateModel(
          candidate.path,
          m['bytes'],
          expectedHash: m['hash'],
        );
        if (candidate.path != file.path) await part.rename(file.path);
        await record(m);
        jobs.remove(id);
      } catch (e) {
        jobs[id]!['status'] = 'failed';
        jobs[id]!['reason'] = e.toString();
        if (await part.exists()) await part.delete();
      } finally {
        _checks.remove(id);
      }
    }
    notifyListeners();
  }

  Future<void> record(Row m) async {
    final row = {...m, 'date': DateTime.now().toIso8601String()};
    await store.put('model', m['id'], row);
    local[m['id']] = row;
  }

  Future<void> cleanTemporary() async {
    final protected = {
      for (final j in jobs.entries)
        if (!['failed', 'canceled', 'notFound'].contains(j.value['status']))
          partial(catalogue[j.key]!).path,
      if (_locks.contains('import'))
        p.join(root.path, 'downloads', 'import.gguf.download'),
    };
    await for (final f in Directory(
      p.join(root.path, 'downloads'),
    ).list(followLinks: false)) {
      if (f is File &&
          f.path.endsWith('.download') &&
          !protected.contains(f.path)) {
        await f.delete();
      }
    }
    await refreshDevice();
    notifyListeners();
  }

  Future<void> control(String id, String action) async {
    final task = jobs[id]!['task'] as Task;
    if (action == 'Resume') {
      // Only immutable, revision-pinned files may be resumed.
      final m = catalogue[id]!;
      if (task.url != m['url']) {
        throw StateError('Remote revision changed. Cancel and restart.');
      }
      final client = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      try {
        await client.head<void>(task.url);
      } finally {
        client.close(force: true);
      }
    }
    final ok = switch (action) {
      'Pause' => await downloader.pause(task),
      'Resume' => await downloader.resume(task),
      _ => await downloader.cancel(task),
    };
    if (!ok) {
      throw StateError(
        '$action could not complete. Check the transfer status and try again.',
      );
    }
  }

  Future<void> importModel() async {
    if (!_locks.add('import')) return;
    final temp = File(p.join(root.path, 'downloads', 'import.gguf.download'));
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      if (picked.isEmpty) return;
      final item = picked.single;
      if (!item.name.toLowerCase().endsWith('.gguf')) {
        throw const FormatException('Choose a GGUF file.');
      }
      final length = await item.length();
      if (length == null || length < 24 || length > maxModelBytes) {
        throw const FormatException('Choose a GGUF file under 5 GB.');
      }
      await refreshDevice();
      if (device != null && device!.freeDiskSize < length + 64000000) {
        throw StateError('Insufficient storage.');
      }
      var copied = 0;
      await item
          .readAsByteStream()
          .map<List<int>>((chunk) {
            copied += chunk.length;
            if (copied > length) {
              throw const FormatException('File size changed.');
            }
            return chunk;
          })
          .pipe(temp.openWrite());
      final hash = await validateModel(temp.path, length);
      Row? known;
      for (final m in catalogue.values) {
        if (m['hash'] == hash) {
          known = m;
          break;
        }
      }
      final m =
          known ??
          {
            'id': hash,
            'hash': hash,
            'name': item.name,
            'file': item.name,
            'bytes': length,
            'provider': 'Imported',
            ...await inspectImport(temp.path),
          };
      if (local.containsKey(m['id'])) {
        throw StateError('This model is already installed.');
      }
      if (jobs.containsKey(m['id']) &&
          ![
            'failed',
            'canceled',
            'notFound',
          ].contains(jobs[m['id']]?['status'])) {
        throw StateError('Cancel the existing download before importing.');
      }
      await store.put('import', m['id'], m);
      await temp.rename(destination(m['id']).path);
      await record(m);
      await store.remove('import', m['id']);
      notifyListeners();
    } finally {
      if (await temp.exists()) await temp.delete();
      _locks.remove('import');
    }
  }

  Future<void> deleteFile(String id) async {
    final f = destination(id);
    if (await f.exists()) await f.delete();
    await store.remove('model', id);
    await downloader.database.deleteRecordWithId(id);
    local.remove(id);
    jobs.remove(id);
    await refreshDevice();
    notifyListeners();
  }

  @override
  void dispose() {
    updates?.cancel();
    super.dispose();
  }
}
