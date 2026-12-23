import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../services/local_tools.dart';
import '../services/store.dart' as db;
import 'models.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/github.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:markdown/markdown.dart' as md;

import '../controllers/workspace.dart';
import 'common.dart';

class CodeBlock extends MarkdownElementBuilder {
  CodeBlock(this.dark);
  final bool dark;
  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    final lang = element.attributes['class']?.replaceFirst('language-', '');
    if (lang == null && !element.textContent.contains('\n')) return null;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: HighlightView(
        element.textContent,
        language: lang ?? 'plaintext',
        theme: dark ? atomOneDarkTheme : githubTheme,
        padding: const EdgeInsets.all(12),
      ),
    );
  }
}

Future<String?> editText(BuildContext c, String label, String value) async {
  var edited = value;
  return showDialog<String>(
    context: c,
    builder: (d) => AlertDialog(
      title: Text(label),
      content: TextFormField(
        initialValue: value,
        autofocus: true,
        maxLines: 3,
        onChanged: (s) => edited = s,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, edited),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

class History extends ConsumerStatefulWidget {
  const History({super.key});
  @override
  ConsumerState<History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<History> {
  String query = '';
  @override
  Widget build(BuildContext c) {
    final w = ref.watch(workspaceProvider);
    final rows =
        w.chats.values
            .where(
              (m) => m['title'].toString().toLowerCase().contains(
                query.toLowerCase(),
              ),
            )
            .toList()
          ..sort((a, b) => b['updated'].compareTo(a['updated']));
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Section('Chat history'),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search conversations',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (s) => setState(() => query = s),
            ),
            for (final m in rows)
              ListTile(
                title: Text(m['title']),
                selected: w.selected == m['id'],
                onTap: w.generating
                    ? null
                    : () {
                        w.select(m['id']);
                        Navigator.pop(c);
                      },
                trailing: PopupMenuButton<String>(
                  enabled: !w.generating,
                  onSelected: (action) async {
                    if (action == 'Rename') {
                      final s = await editText(
                        c,
                        'Rename conversation',
                        m['title'],
                      );
                      if (s != null) await w.rename(m['id'], s);
                    } else if (await confirm(
                      c,
                      'Delete conversation?',
                      m['title'],
                      'Delete',
                    )) {
                      await w.deleteChat(m['id']);
                    }
                  },
                  itemBuilder: (_) => [
                    for (final a in ['Rename', 'Delete'])
                      PopupMenuItem(value: a, child: Text(a)),
                  ],
                ),
              ),
            if (rows.isEmpty)
              const ListTile(title: Text('No conversations found')),
          ],
        ),
      ),
    );
  }
}

class Chat extends ConsumerStatefulWidget {
  const Chat(this.changeTab, {super.key});
  final ValueChanged<int> changeTab;
  @override
  ConsumerState<Chat> createState() => _ChatState();
}

class _ChatState extends ConsumerState<Chat> {
  final input = TextEditingController(), scroll = ScrollController();
  int lastLength = -1;
  bool editedAttachment = false;
  db.Row? draft;
  db.Row? attached(Workspace w) =>
      editedAttachment ? draft : w.currentAttachment;

  Future<void> submit(Workspace w) async {
    final text = input.text.trim();
    final file = attached(w);
    if (text.isEmpty && file?['type'] != 'image') return;
    if (requestsIllustration(text) && !w.local.containsKey(illustrationModel)) {
      if (w.jobs.containsKey(illustrationModel)) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const Downloads()),
        );
      } else {
        await download(context, w, w.catalogue[illustrationModel]!);
      }
      return;
    }
    await w.send(text, attachment: file);
    if (mounted) {
      setState(() {
        input.clear();
        editedAttachment = false;
        draft = null;
      });
    }
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final w = ref.watch(workspaceProvider);
    final messages = w.messages;
    final file = attached(w);
    final theme = Theme.of(c);
    final colors = theme.colorScheme;
    final model = w.loadingModel ?? w.active ?? w.remembered;
    final canChat = model != null && !w.busy;
    final body = theme.textTheme.bodyLarge!.copyWith(
      color: colors.onSurface,
      height: 1.5,
      fontSize: (w.settings['text'] as num).toDouble(),
    );
    final markdown = MarkdownStyleSheet(
      p: body,
      listBullet: body,
      blockquote: body,
      tableBody: body,
      tableHead: body.copyWith(fontWeight: FontWeight.bold),
      h1: theme.textTheme.headlineSmall?.copyWith(color: colors.onSurface),
      h2: theme.textTheme.titleLarge?.copyWith(color: colors.onSurface),
      h3: theme.textTheme.titleMedium?.copyWith(color: colors.onSurface),
      h4: body.copyWith(fontWeight: FontWeight.bold),
      h5: body,
      h6: body,
      a: body.copyWith(
        color: colors.primary,
        decoration: TextDecoration.underline,
      ),
      code: body.copyWith(
        fontFamily: 'monospace',
        backgroundColor: colors.surfaceContainerHighest,
      ),
      codeblockDecoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      blockquoteDecoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.primary, width: 3)),
      ),
    );
    final length =
        messages.length +
        (messages.isEmpty ? 0 : messages.last['text'].toString().length);
    if (lastLength != length) {
      final follow = !scroll.hasClients || scroll.position.extentAfter < 100;
      if (follow) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
      lastLength = length;
    }
    return Column(
      children: [
        ListTile(
          dense: true,
          leading: Icon(
            model == null ? Icons.memory : Icons.offline_bolt,
            color: Theme.of(c).colorScheme.primary,
          ),
          title: Text(
            w.local[model]?['name'] ?? 'Select a local model',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            w.loadingModel != null
                ? 'Loading model…'
                : w.offline
                ? 'Offline · On device'
                : 'On device',
          ),
          trailing: const Icon(Icons.expand_more),
          onTap: () => widget.changeTab(2),
        ),
        const Divider(height: 1),
        Expanded(
          child: messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  children: [
                    Empty(
                      Icons.forum_outlined,
                      model == null ? 'Start a local chat' : 'Ask your model',
                      model == null
                          ? 'Choose a model to get started.'
                          : 'Messages stay on this device.',
                      action: model != null
                          ? null
                          : FilledButton(
                              onPressed: () =>
                                  widget.changeTab(w.local.isEmpty ? 1 : 2),
                              child: Text(
                                w.local.isEmpty
                                    ? 'Explore models'
                                    : 'Choose installed model',
                              ),
                            ),
                    ),
                    if (canChat)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final s in [
                            'Explain machine learning.',
                            'Write a Python program.',
                            'Summarize this text.',
                          ])
                            ActionChip(
                              label: Text(s),
                              onPressed: !canChat ? null : () => input.text = s,
                            ),
                        ],
                      ),
                  ],
                )
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (c, i) {
                    final m = messages[i];
                    final assistant = m['role'] == 'assistant';
                    return Align(
                      alignment: assistant
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: assistant
                            ? const EdgeInsets.symmetric(vertical: 8)
                            : const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: assistant ? null : colors.primaryContainer,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (assistant) ...[
                              Text(
                                'Offline LLM',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                            if (!assistant && m['attachment'] != null)
                              Text(
                                w.attachmentById(m['attachment'])?['name'] ??
                                    'Attachment',
                                style: theme.textTheme.labelMedium,
                              ),
                            if (!assistant && m['attachment'] != null)
                              Builder(
                                builder: (context) {
                                  final attachment = w.attachmentById(
                                    m['attachment'],
                                  );
                                  final preview = attachment?['preview'];
                                  if (attachment?['type'] != 'image' ||
                                      preview is! String) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(
                                        base64Decode(preview),
                                        width: 240,
                                        height: 180,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            if (assistant && m['png'] != null)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.memory(
                                  base64Decode(m['png']),
                                  width: 300,
                                  height: 260,
                                  fit: BoxFit.contain,
                                  semanticLabel: 'Generated image',
                                ),
                              )
                            else if (assistant && m['svg'] != null)
                              ColoredBox(
                                color: Colors.white,
                                child: SvgPicture.string(
                                  m['svg'],
                                  width: 300,
                                  height: 220,
                                  semanticsLabel: 'Generated illustration',
                                ),
                              )
                            else if (assistant &&
                                m['text'] == '' &&
                                w.generating)
                              const Padding(
                                padding: EdgeInsets.all(8),
                                child: SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            else if (assistant)
                              MarkdownBody(
                                data: m['text'],
                                selectable: true,
                                imageBuilder: (_, _, alt) =>
                                    Text(alt ?? "Image"),
                                builders: {
                                  'code': CodeBlock(
                                    theme.brightness == Brightness.dark,
                                  ),
                                },
                                styleSheet: markdown,
                              )
                            else
                              SelectableText(
                                m['text'],
                                style: body.copyWith(
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            if (m['sources'] is List)
                              ExpansionTile(
                                title: const Text('Source passages'),
                                children: [
                                  for (final p in m['sources'])
                                    ListTile(
                                      title: Text('Page ${p['page']}'),
                                      subtitle: SelectableText(p['text']),
                                    ),
                                ],
                              ),
                            if (assistant && m['text'] != '')
                              Wrap(
                                children: [
                                  if (m['png'] != null || m['svg'] != null)
                                    IconButton(
                                      tooltip: 'Save image as PNG',
                                      icon: const Icon(Icons.save_alt),
                                      onPressed: () => attempt(c, () async {
                                        final png = m['png'] is String
                                            ? base64Decode(m['png'])
                                            : await illustrationPng(m['svg']);
                                        await FilePicker.saveFile(
                                          fileName: 'image.png',
                                          mimeType: 'image/png',
                                          bytes: png,
                                        );
                                      }),
                                    )
                                  else
                                    IconButton(
                                      tooltip: 'Copy response',
                                      onPressed: () => Clipboard.setData(
                                        ClipboardData(text: m['text']),
                                      ),
                                      icon: const Icon(Icons.copy, size: 18),
                                    ),
                                  if (i == messages.length - 1 && !w.generating)
                                    IconButton(
                                      tooltip: 'Regenerate response',
                                      onPressed: !canChat
                                          ? null
                                          : () => attempt(
                                              c,
                                              () =>
                                                  w.send('', regenerate: true),
                                            ),
                                      icon: const Icon(Icons.refresh),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (file != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: InputChip(
                avatar: file['type'] == 'image' && file['preview'] is String
                    ? CircleAvatar(
                        backgroundImage: MemoryImage(
                          base64Decode(file['preview']),
                        ),
                      )
                    : null,
                label: Text(file['name'], overflow: TextOverflow.ellipsis),
                onDeleted: w.generating
                    ? null
                    : () => setState(() {
                        draft = null;
                        editedAttachment = true;
                      }),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  minLines: 1,
                  maxLines: 5,
                  enabled: !w.busy && !w.generating,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colors.surfaceContainer,
                    hintText: w.loadingModel != null
                        ? 'Loading model…'
                        : file != null
                        ? (file['type'] == 'pdf'
                              ? 'Ask about this PDF'
                              : 'Ask about this image (optional)')
                        : 'Message your model',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: w.generating ? 'Stop generation' : 'Send message',
                onPressed: w.generating
                    ? w.stop
                    : w.busy
                    ? null
                    : () => attempt(c, () => submit(w)),
                icon: Icon(w.generating ? Icons.stop : Icons.arrow_upward),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
