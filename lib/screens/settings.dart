import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/workspace.dart';
import '../services/files.dart';
import 'chat.dart';
import 'common.dart';
import 'models.dart';

class Settings extends ConsumerWidget {
  const Settings({super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final w = ref.watch(workspaceProvider), d = w.device, s = w.settings;
    Widget choices(
      String label,
      String key,
      List<dynamic> options, {
      String? info,
    }) => _ChoiceTile(
      label: label,
      value: s[key],
      options: options,
      info: info,
      onChanged: (x) => attempt(c, () => w.pref(key, x)),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Section('Appearance'),
        choices('Theme', 'theme', ['system', 'light', 'dark']),
        choices(
          'Chat text size',
          'text',
          [14, 16, 18, 20, 24],
          info: 'Changes how large messages look on your screen. It does not change the AI’s answers.',
        ),
        choices('Interface scale', 'scale', [
          0.9,
          1.0,
          1.15,
          1.3,
        ], info: 'Makes buttons and other parts of the app smaller or larger.'),
        const Section('Inference'),
        const ListTile(
          title: Text('CPU inference'),
          subtitle: Text(
            'Reload the model to apply thread and context changes.',
          ),
        ),
        if (w.local.isNotEmpty)
          ListTile(
            title: const Text('Default model'),
            subtitle: Text(w.local[s['default']]?['name'] ?? 'Choose a model'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final id = await showDialog<String>(
                context: c,
                builder: (d) => SimpleDialog(
                  title: const Text('Default model'),
                  children: [
                    for (final m in w.local.values)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(d, m['id']),
                        child: Text(m['name']),
                      ),
                  ],
                ),
              );
              if (id != null && c.mounted) {
                await attempt(c, () => w.switchTo(id));
              }
            },
          ),
        choices(
          'CPU threads',
          'threads',
          [for (int i = 1; i <= Platform.numberOfProcessors; i++) i],
          info: 'How many processor cores the app can use. More cores may answer faster, but can use more battery and make your device warmer.',
        ),
        choices(
          'Context window',
          'context',
          [512, 1024, 2048, 4096],
          info: 'How much of the conversation the AI can consider at once. A larger value uses more memory. Reload the model after changing it.',
        ),
        choices(
          'Maximum output',
          'output',
          [64, 128, 256, 512],
          info: 'The maximum length of an answer. Larger answers can take longer to generate.',
        ),
        _TemperatureSlider(
          value: (s['temperature'] as num).toDouble(),
          onSaved: (v) => attempt(c, () => w.pref('temperature', v)),
        ),
        choices(
          'Top-P',
          'topP',
          [0.7, 0.8, 0.9, 0.95, 1.0],
          info: 'Controls how many word choices the AI considers. Lower values make answers more focused; higher values allow more variety. The default is usually fine.',
        ),
        choices(
          'Top-K',
          'topK',
          [10, 20, 40, 60, 80],
          info: 'Limits the AI to its most likely next words. Lower values are more focused; higher values allow more variety.',
        ),
        choices(
          'Repeat penalty',
          'penalty',
          [1.0, 1.05, 1.1, 1.2],
          info: 'Helps prevent the AI from repeating the same words. A very high value can make answers sound unusual.',
        ),
        ListTile(
          title: const _SettingLabel(
            label: 'System prompt',
            info: 'Optional instructions that guide how the AI answers, such as “keep replies short.”',
          ),
          subtitle: Text(
            s['system'] == '' ? 'Use the model default' : s['system'],
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final t = await editText(c, 'System prompt', s['system']);
            if (t != null) await w.pref('system', t);
          },
        ),
        const Section('Downloads'),
        SwitchListTile(
          title: const Text('Continue downloads in background'),
          subtitle: const Text(
            'When off, running transfers pause on leaving the app. Resume them in Downloads.',
          ),
          value: s['background'],
          onChanged: (v) => w.pref('background', v),
        ),
        SwitchListTile(
          title: const Text('Download notifications'),
          subtitle: const Text(
            'Enable for long-running Android foreground transfers.',
          ),
          value: s['notifications'],
          onChanged: (v) => w.pref('notifications', v),
        ),
        SwitchListTile(
          title: const Text('Wi-Fi only'),
          subtitle: const Text('Applies to new downloads'),
          value: s['wifi'],
          onChanged: (v) => w.pref('wifi', v),
        ),
        choices('Simultaneous downloads', 'parallel', [1, 2, 3]),
        ListTile(
          title: const Text('Manage background downloads'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            c,
            MaterialPageRoute(builder: (_) => const Downloads()),
          ),
        ),
        const Section('Storage'),
        ListTile(
          title: const Text('Clear temporary downloads'),
          subtitle: const Text('Remove abandoned staging files'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => attempt(c, w.cleanTemporary),
        ),
        ListTile(
          title: const Text('Manage installed models'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            c,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Storage management')),
                body: const Models(installed: true),
              ),
            ),
          ),
        ),
        ListTile(
          title: Text(
            '${sizeLabel(w.local.values.fold<int>(0, (sum, m) => sum + (m['bytes'] as int)))} used by models',
          ),
          subtitle: Text('${sizeLabel(d?.freeDiskSize)} available'),
        ),
        ListTile(
          title: const Text('Clear chat history'),
          trailing: const Icon(Icons.chevron_right),
          enabled: !w.generating,
          onTap: () async {
            if (await confirm(
              c,
              'Clear all conversations?',
              'This deletes your saved messages from this device.',
              'Clear',
            )) {
              await w.deleteChat();
            }
          },
        ),
        const Section('Device'),
        ListTile(
          title: Text(
            d == null ? 'Device unavailable' : '${d.manufacturer} ${d.model}',
          ),
          subtitle: Text(
            'Android ${d?.version.release ?? 'unavailable'}\n${d?.supportedAbis.join(', ') ?? 'ABI unavailable'} • ${Platform.numberOfProcessors} CPU cores\nRAM: ${d?.physicalRamSize ?? 'Unavailable'} MB total • ${d?.availableRamSize ?? 'Unavailable'} MB available\nInternal storage: ${sizeLabel(d?.totalDiskSize)}\nVulkan / GPU capability: unavailable\nEngine: llama.cpp (CPU)',
          ),
        ),
        const Section('About'),
        const ListTile(
          title: Text('Offline LLM 1.2.1'),
          subtitle: Text(
            'Chats and model files stay in private app storage. Clearing app data or uninstalling can delete both.',
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: Text('New Model Coming Soon')),
        ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.info,
  });

  final String label;
  final dynamic value;
  final List<dynamic> options;
  final ValueChanged<dynamic> onChanged;
  final String? info;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: _SettingLabel(label: label, info: info),
          ),
          SizedBox(
            width: 128,
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  final selected = await showDialog<dynamic>(
                    context: context,
                    builder: (dialogContext) => SimpleDialog(
                      title: Text(label),
                      children: [
                        for (final option in options)
                          SimpleDialogOption(
                            onPressed: () =>
                                Navigator.pop(dialogContext, option),
                            child: Row(
                              children: [
                                Expanded(child: Text(option.toString())),
                                if (option == value)
                                  const Icon(Icons.check, size: 20),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                  if (selected != null) onChanged(selected);
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(value?.toString() ?? ''),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _SettingLabel extends StatelessWidget {
  const _SettingLabel({required this.label, this.info});

  final String label;
  final String? info;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label)),
      if (info != null) _InfoButton(title: label, message: info!),
    ],
  );
}

class _InfoButton extends StatelessWidget {
  const _InfoButton({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'About $title',
    visualDensity: VisualDensity.compact,
    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
    padding: EdgeInsets.zero,
    icon: const Icon(Icons.info_outline, size: 20),
    onPressed: () => showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Got it'),
          ),
        ],
      ),
    ),
  );
}

class _TemperatureSlider extends StatefulWidget {
  const _TemperatureSlider({required this.value, required this.onSaved});
  final double value;
  final ValueChanged<double> onSaved;

  @override
  State<_TemperatureSlider> createState() => _TemperatureSliderState();
}

class _TemperatureSliderState extends State<_TemperatureSlider> {
  double? draft;

  @override
  Widget build(BuildContext context) {
    final value = (draft ?? widget.value).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: _SettingLabel(
                  label: 'Temperature',
                  info: 'Controls how varied the AI’s replies are. Lower values are more focused; higher values are more varied.',
                ),
              ),
              SizedBox(
                width: 128,
                child: Text(
                  value.toStringAsFixed(2),
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
          Semantics(
            label: 'Temperature',
            child: Slider(
              value: value,
              min: 0,
              max: 1,
              divisions: 100,
              label: value.toStringAsFixed(2),
              semanticFormatterCallback: (v) => v.toStringAsFixed(2),
              onChanged: (v) => setState(() => draft = v),
              onChangeEnd: (v) {
                widget.onSaved((v * 100).round() / 100);
                setState(() => draft = null);
              },
            ),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text('0 · Focused'), Text('1 · Varied')],
          ),
        ],
      ),
    );
  }
}
