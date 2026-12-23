import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/workspace.dart';
import '../services/files.dart';
import '../services/local_tools.dart';
import '../services/store.dart' as db;
import 'common.dart';

String params(db.Row m) => m['parameters'] == null
    ? 'Unknown'
    : m['parameters'] >= 1e9
    ? '${(m['parameters'] / 1e9).toStringAsFixed(1)}B'
    : '${(m['parameters'] / 1e6).round()}M';
Future<void> download(BuildContext c, Workspace w, db.Row m) async {
  if (await confirm(
        c,
        'Download ${m['name']}?',
        '${sizeLabel(m['bytes'])} of internal storage • ${suggestedRam(m['bytes'])} GB recommended RAM.\n\n${w.compatibility(m)}. Memory use increases with context length.',
        'Download',
      ) &&
      c.mounted) {
    await attempt(c, () => w.enqueue(m));
  }
}

class Models extends ConsumerStatefulWidget {
  const Models({this.installed = false, this.openChat, super.key});
  final bool installed;
  final VoidCallback? openChat;
  @override
  ConsumerState<Models> createState() => _ModelsState();
}

class _ModelsState extends ConsumerState<Models> {
  String search = '',
      provider = 'All providers',
      tier = 'All sizes',
      filter = 'All devices',
      sort = 'Size';
  bool imageOnly = false;
  Widget menu(
    String value,
    List<String> options,
    ValueChanged<String> change,
  ) => PopupMenuButton<String>(
    onSelected: (s) => setState(() => change(s)),
    itemBuilder: (_) => [
      for (final item in options) PopupMenuItem(value: item, child: Text(item)),
    ],
    child: Chip(
      label: Text(value),
      avatar: const Icon(Icons.expand_more, size: 16),
    ),
  );
  @override
  Widget build(BuildContext c) {
    final w = ref.watch(workspaceProvider);
    final all = (widget.installed ? w.local : w.catalogue).values;
    final rows = all
        .where(
          (m) =>
              widget.installed ||
              ((!imageOnly || m['id'] == illustrationModel) &&
                  (m['name'] as String).toLowerCase().contains(
                    search.toLowerCase(),
                  ) &&
                  (provider == 'All providers' || provider == m['provider']) &&
                  (tier == 'All sizes' ||
                      tier == categories[category(m['bytes'])]) &&
                  (filter == 'All devices' || w.compatibility(m) == filter)),
        )
        .toList();
    rows.sort(
      (a, b) => switch (sort) {
        'Parameters' => (a['parameters'] as int? ?? 0).compareTo(
          b['parameters'] ?? 0,
        ),
        'Compatibility' =>
          compatibilityOrder
              .indexOf(w.compatibility(a))
              .compareTo(compatibilityOrder.indexOf(w.compatibility(b))),
        _ => (a['bytes'] as int).compareTo(b['bytes']),
      },
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.installed) ...[
          Text(
            '${rows.length} installed • ${sizeLabel(rows.fold<int>(0, (s, m) => s + (m['bytes'] as int)))} used',
            style: Theme.of(c).textTheme.titleMedium,
          ),
          Text('${sizeLabel(w.device?.freeDiskSize)} free'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => attempt(c, w.importModel),
            icon: const Icon(Icons.file_open_outlined),
            label: const Text('Import GGUF model'),
          ),
        ] else ...[
          TextField(
            onChanged: (s) => setState(() => search = s),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search models',
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                menu(tier, ['All sizes', ...categories], (s) => tier = s),
                const SizedBox(width: 6),
                menu(provider, [
                  'All providers',
                  ...all
                      .map((m) => m['provider'] as String)
                      .where((s) => s.isNotEmpty)
                      .toSet(),
                ], (s) => provider = s),
                const SizedBox(width: 6),
                menu(filter, [
                  'All devices',
                  'Recommended',
                  'Compatible',
                  'May Be Slow',
                  'Insufficient RAM',
                  'Insufficient Storage',
                  'Compatibility Unknown',
                  'Unsupported device architecture',
                  'Model too large for 32-bit',
                ], (s) => filter = s),
                const SizedBox(width: 6),
                menu(sort, [
                  'Size',
                  'Parameters',
                  'Compatibility',
                ], (s) => sort = s),
                const SizedBox(width: 6),
                FilterChip(
                  avatar: const Icon(Icons.image_outlined, size: 18),
                  label: const Text('Image'),
                  selected: imageOnly,
                  onSelected: (selected) =>
                      setState(() => imageOnly = selected),
                ),
              ],
            ),
          ),
        ],
        if (rows.isEmpty)
          Empty(
            Icons.inventory_2_outlined,
            widget.installed ? 'Your library is empty' : 'No matching models',
            widget.installed
                ? 'Download a model in Explore or import a GGUF file.'
                : 'Try another search or filter.',
          ),
        for (final m in rows) modelCard(c, w, m),
      ],
    );
  }

  Widget modelCard(BuildContext c, Workspace w, db.Row m) {
    final String id = m['id'];
    final job = w.jobs[id];
    final installed = w.local.containsKey(id);
    final active = w.active == id;
    final loading = w.loadingModel == id;
    final compatibility = w.compatibility(m, installed: installed);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              m['provider'] == '' ? 'Community GGUF' : m['provider'],
              style: Theme.of(c).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Text(
              m['name'],
              style: Theme.of(c).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            if (!widget.installed && m['description'] != null)
              Text(
                m['description'],
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            Text(
              '${params(m)} parameters • ${sizeLabel(m['bytes'])} • ${m['quant']}',
            ),
            const SizedBox(height: 8),
            Text(
              active
                  ? 'Ready to chat'
                  : '$compatibility • ${suggestedRam(m['bytes'])} GB RAM suggested',
              style: Theme.of(c).textTheme.bodySmall,
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: LinearProgressIndicator(),
              ),
            if (job != null)
              Text(
                '${job['status']} • ${((job['progress'] ?? 0) * 100).round()}%',
              ),
            Wrap(
              spacing: 4,
              children: [
                if (installed)
                  FilledButton.tonalIcon(
                    icon: Icon(active ? Icons.eject : Icons.memory),
                    onPressed: w.busy
                        ? null
                        : () => attempt(c, () async {
                            await w.switchTo(active ? null : id);
                            if (c.mounted && w.active == id) {
                              widget.openChat?.call();
                            }
                          }),
                    label: Text(
                      loading
                          ? 'Loading…'
                          : active
                          ? 'Unload'
                          : w.active == null
                          ? 'Load model'
                          : 'Switch model',
                    ),
                  )
                else if (job == null ||
                    ['failed', 'canceled', 'notFound'].contains(job['status']))
                  TextButton.icon(
                    onPressed: () => download(c, w, m),
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Download'),
                  ),
                TextButton(
                  onPressed: () => Navigator.push(
                    c,
                    MaterialPageRoute(builder: (_) => Details(m)),
                  ),
                  child: const Text('Details'),
                ),
                if (widget.installed)
                  IconButton(
                    tooltip: 'Delete model',
                    onPressed: active || w.busy
                        ? null
                        : () async {
                            if (await confirm(
                                  c,
                                  'Delete model?',
                                  m['name'],
                                  'Delete',
                                ) &&
                                c.mounted) {
                              await attempt(c, () => w.removeModel(id));
                            }
                          },
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class Details extends ConsumerWidget {
  const Details(this.m, {super.key});
  final db.Row m;
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final w = ref.watch(workspaceProvider);
    final details = {
      'Publisher': m['provider'],
      if (m['date'] != null) 'Installed': m['date'].toString().split('T').first,
      'Architecture': m['architecture'],
      'Parameters': params(m),
      'Model file': m['file'],
      'File size': '${m['bytes']} bytes',
      'Quantization': m['quant'],
      'Suggested RAM': '${suggestedRam(m['bytes'])} GB',
      'Maximum context': m['context'],
      'Languages': (m['languages'] as List?)?.join(', '),
      'License': m['license'],
      'Compatibility': w.compatibility(
        m,
        installed: w.local.containsKey(m['id']),
      ),
      'SHA-256': m['hash'],
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Model details')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(m['name'], style: Theme.of(c).textTheme.headlineSmall),
          Text(
            m['description'] ?? 'Local GGUF for text generation. Output quality and speed depend on the model and device.',
          ),
          for (final e in details.entries)
            ListTile(
              title: Text(e.key),
              subtitle: SelectableText(
                e.value?.toString().isNotEmpty == true
                    ? e.value.toString()
                    : 'Unavailable',
              ),
            ),
          if (m['repo'] != null)
            TextButton(
              onPressed: () =>
                  launchUrl(Uri.https('huggingface.co', '/${m['repo']}')),
              child: const Text('Model card and license'),
            ),
          if (m['url'] != null &&
              !w.local.containsKey(m['id']) &&
              !w.jobs.containsKey(m['id']))
            FilledButton(
              onPressed: () => download(c, w, m),
              child: const Text('Download'),
            ),
        ],
      ),
    );
  }
}

class Downloads extends ConsumerWidget {
  const Downloads({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final w = ref.watch(workspaceProvider);
    const groups = {
      'Active': ['running', 'verifying'],
      'Queued': ['enqueued', 'waitingToRetry'],
      'Paused': ['paused'],
      'Failed': ['failed', 'notFound', 'canceled'],
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (w.jobs.isEmpty && w.local.isEmpty)
            const Empty(
              Icons.download_outlined,
              'No downloads yet',
              'Choose a model in Explore to start a transfer.',
            ),
          for (final group in groups.entries)
            if (w.jobs.values.any(
              (j) => group.value.contains(j['status']),
            )) ...[
              Section(group.key),
              for (final e in w.jobs.entries.where(
                (e) => group.value.contains(e.value['status']),
              ))
                Builder(
                  builder: (c) {
                    final j = e.value, m = w.catalogue[e.key]!;
                    final double progress = (j['progress'] as num).toDouble();
                    final status = j['status'];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m['name']),
                            Text('$status • ${(progress * 100).round()}%'),
                            LinearProgressIndicator(
                              value: status == 'verifying' ? null : progress,
                            ),
                            Text(
                              '${sizeLabel(m['bytes'] * progress)} / ${sizeLabel(m['bytes'])}',
                            ),
                            if ((j['speed'] ?? -1) > 0)
                              Text(
                                '${j['speed'].toStringAsFixed(1)} MB/s • ${j['eta']} s remaining',
                              ),
                            if (j['reason'] != null) Text(j['reason']),
                            Wrap(
                              children: [
                                for (final action in switch (status) {
                                  'running' => ['Pause', 'Cancel'],
                                  'paused' => ['Resume', 'Cancel'],
                                  'enqueued' || 'waitingToRetry' => ['Cancel'],
                                  'verifying' => <String>[],
                                  _ => ['Retry'],
                                })
                                  TextButton(
                                    onPressed: () => attempt(
                                      c,
                                      () => action == 'Retry'
                                          ? w.enqueue(m)
                                          : w.control(e.key, action),
                                    ),
                                    child: Text(action),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          if (w.local.values.any((m) => m['url'] != null)) ...[
            const Section('Completed'),
            for (final m in w.local.values.where((m) => m['url'] != null))
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: Text(m['name']),
                subtitle: Text('Verified • ${sizeLabel(m['bytes'])}'),
              ),
          ],
        ],
      ),
    );
  }
}
