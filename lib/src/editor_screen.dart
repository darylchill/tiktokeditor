import 'package:material_ui/material_ui.dart';

import 'browser.dart';
import 'controller.dart';
import 'plan.dart';
import 'styles.dart';
import 'timeline.dart';
import 'version.dart';

const accent = Color(0xFF21D4C8);
const panelColor = Color(0xFF1B1B1F);
const _faint = Color(0xFF9A9AA5);

class TikTokEditor extends StatelessWidget {
  const TikTokEditor({
    super.key,
    required this.controller,
    required this.player,
    required this.clipPicker,
    required this.voicePicker,
  });

  final EditorController controller;
  final Player player;
  final FilePicker clipPicker;
  final FilePicker voicePicker;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'tiktokeditor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          primary: accent,
          onPrimary: Colors.black,
          surface: panelColor,
        ),
        scaffoldBackgroundColor: const Color(0xFF0E0E11),
        visualDensity: VisualDensity.compact,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFF26262C),
          border: OutlineInputBorder(borderSide: BorderSide.none),
          isDense: true,
        ),
      ),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Column(
            children: [
              _TopBar(controller, player),
              _Status(controller),
              if (controller.error case final error?)
                _ErrorBar(error, () => controller.setError(null)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: LayoutBuilder(
                    builder: (context, box) => Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: (box.maxWidth * 0.22).clamp(170, 260),
                          child: _Panel(
                            _MediaPanel(controller, clipPicker, voicePicker),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: _Panel(_Preview(controller, player))),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: (box.maxWidth * 0.28).clamp(210, 340),
                          child: _Panel(_ScriptPanel(controller)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 236,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                  child: _Panel(Timeline(controller, player)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: panelColor,
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar(this.controller, this.player);
  final EditorController controller;
  final Player player;

  Future<void> _export(BuildContext context) async {
    final hits = controller.ruleHits.where((h) => h.blocked).toList();
    if (hits.isNotEmpty || controller.checkError != null) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            hits.isEmpty
                ? 'The rule check did not run'
                : 'This may break TikTok rules',
          ),
          content: Text(
            hits.isEmpty
                ? 'Your text has not been checked for risky claims.'
                : hits.map((h) => '"${h.found}": ${h.why}').join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Export anyway'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Go back'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    await player.export();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final provider = c.provider;
    final exporting = c.busy?.startsWith('Exporting') ?? false;
    return Container(
      height: 56,
      color: panelColor,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.movie_edit, color: accent),
          const SizedBox(width: 8),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const Text(
              'tiktokeditor',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(width: 6),
            const Text(
              'v$appVersion',
              style: TextStyle(color: _faint, fontSize: 11),
            ),
            const SizedBox(width: 18),
            const Text('Edit with', style: TextStyle(color: _faint)),
            const SizedBox(width: 8),
          ],
          DropdownButton<String>(
            value: provider?.id,
            hint: const Text('Connecting'),
            underline: const SizedBox(),
            onChanged: c.busy != null ? null : (id) => c.chooseProvider(id!),
            items: [
              for (final p in c.providers)
                DropdownMenuItem(
                  value: p.id,
                  child: Text(p.ready ? p.label : '${p.label} (not ready)'),
                ),
            ],
          ),
          if (provider != null && provider.models.isNotEmpty) ...[
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: provider.models.contains(c.model) ? c.model : null,
              hint: const Text('Model'),
              underline: const SizedBox(),
              onChanged: (m) => c.setModel(m!),
              items: [
                for (final m in provider.models)
                  DropdownMenuItem(value: m, child: Text(m)),
              ],
            ),
          ],
          if (provider?.needsKey ?? false) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 190,
              child: TextField(
                obscureText: true,
                onChanged: c.setApiKey,
                decoration: const InputDecoration(
                  hintText: 'API key (not saved)',
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'Check for AIs again',
            onPressed: c.loadProviders,
            icon: const Icon(Icons.refresh, size: 18),
          ),
          const SizedBox(width: 8),
          if (MediaQuery.sizeOf(context).width > 820) ...[
            const Text('Skills', style: TextStyle(color: _faint)),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: 'Whose video style to follow',
            child: DropdownButton<VideoStyle>(
              value: c.style,
              underline: const SizedBox(),
              onChanged: c.busy != null ? null : (s) => c.chooseStyle(s!),
              items: [
                for (final s in videoStyles)
                  DropdownMenuItem(value: s, child: Text(s.id)),
              ],
            ),
          ),
          const Spacer(),
          if (c.busy != null)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          FilledButton.icon(
            onPressed: c.missing == null ? c.start : null,
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: const Text('Start'),
          ),
          const SizedBox(width: 8),
          exporting
              ? OutlinedButton(
                  onPressed: player.cancelExport,
                  child: const Text('Cancel'),
                )
              : OutlinedButton.icon(
                  onPressed: c.busy == null && c.duration > 0
                      ? () => _export(context)
                      : null,
                  icon: const Icon(Icons.file_download_outlined, size: 18),
                  label: const Text('Export'),
                ),
        ],
      ),
    );
  }
}

/// One line that always says what is happening or what to do next.
class _Status extends StatelessWidget {
  const _Status(this.controller);
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ready = c.saved != null
        ? 'Saved to ${c.saved}'
        : c.providerId == 'ollama'
        ? 'Ready. Everything stays on this Mac.'
        : 'Ready. Start sends still frames and the script to '
              '${c.provider?.label}.';
    return Container(
      width: double.infinity,
      color: const Color(0xFF151518),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: Text(
        c.missing ?? ready,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: _faint, fontSize: 12),
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  const _ErrorBar(this.message, this.onClose);
  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF5B1A22),
    padding: const EdgeInsets.only(left: 14),
    child: Row(
      children: [
        Expanded(child: SelectableText(message, maxLines: 4, minLines: 1)),
        IconButton(
          tooltip: 'Dismiss',
          onPressed: onClose,
          icon: const Icon(Icons.close, size: 18),
        ),
      ],
    ),
  );
}

class _MediaPanel extends StatelessWidget {
  const _MediaPanel(this.controller, this.clipPicker, this.voicePicker);
  final EditorController controller;
  final FilePicker clipPicker;
  final FilePicker voicePicker;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final idle = c.busy == null;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const _Heading('Clips'),
        OutlinedButton.icon(
          onPressed: idle ? clipPicker.open : null,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add clips'),
        ),
        const SizedBox(height: 8),
        for (final (i, clip) in c.clips.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.memory(
                    clip.thumbs.first,
                    width: 36,
                    height: 56,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clip.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${clip.duration.toStringAsFixed(1)}s',
                        style: const TextStyle(color: _faint, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    _SmallButton(
                      Icons.close,
                      'Remove clip',
                      idle ? () => c.removeClip(i) : null,
                    ),
                    _SmallButton(
                      Icons.playlist_add,
                      'Add to timeline',
                      idle ? () => c.addToTimeline(i) : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const _Heading('Voiceover'),
        if (c.voice case final voice?) ...[
          Row(
            children: [
              const Icon(Icons.mic, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${voice.name} (${voice.duration.toStringAsFixed(1)}s)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Remove voiceover',
                onPressed: idle ? c.removeVoice : null,
                icon: const Icon(Icons.close, size: 16),
              ),
            ],
          ),
          if (voice.silenceCut >= 0.1)
            Text(
              'Voids shortened: ${voice.silenceCut.toStringAsFixed(1)}s of '
              'silence cut. Your file is unchanged.',
              style: const TextStyle(color: _faint, fontSize: 12),
            ),
        ] else ...[
          OutlinedButton.icon(
            onPressed: idle ? voicePicker.open : null,
            icon: const Icon(Icons.mic_none, size: 18),
            label: const Text('Add voiceover'),
          ),
          const SizedBox(height: 6),
          const Text(
            'Optional. Without one, the clips keep their own sound.',
            style: TextStyle(color: _faint, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton(this.icon, this.tip, this.onPressed);
  final IconData icon;
  final String tip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
    style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    icon: Icon(icon, size: 16),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

String clock(double seconds) {
  final s = seconds.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}'
      '.${((seconds - s) * 10).floor()}';
}

class _Preview extends StatelessWidget {
  const _Preview(this.controller, this.player);
  final EditorController controller;
  final Player player;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: AspectRatio(
              aspectRatio: 9 / 16,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const HtmlElementView(viewType: Player.viewType),
                  if (controller.segments.isEmpty)
                    const ColoredBox(
                      color: Colors.black,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Add clips and a script, then press Start',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _faint),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      SizedBox(
        height: 40,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ListenableBuilder(
              listenable: player,
              builder: (context, _) => IconButton(
                tooltip: player.playing ? 'Pause' : 'Play',
                onPressed: controller.duration > 0 && controller.busy == null
                    ? player.toggle
                    : null,
                icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder(
              valueListenable: player.position,
              builder: (context, time, _) => Text(
                '${clock(time)} / ${clock(controller.duration)}',
                style: const TextStyle(color: _faint, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ScriptPanel extends StatelessWidget {
  const _ScriptPanel(this.controller);
  final EditorController controller;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        const TabBar(
          labelPadding: EdgeInsets.zero,
          tabs: [
            Tab(text: 'Script', height: 40),
            Tab(text: 'On-screen text', height: 40),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: _SyncedField(
                  value: controller.script,
                  hint:
                      'Paste your script here. Notes and timings are fine; '
                      'the AI picks out the spoken words.',
                  onChanged: controller.setScript,
                  expands: true,
                ),
              ),
              _TextTab(controller),
            ],
          ),
        ),
        _Checks(controller),
      ],
    ),
  );
}

class _TextTab extends StatelessWidget {
  const _TextTab(this.controller);
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final t = controller.title;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const _Heading('Opening title'),
        _SyncedField(
          value: t.brand,
          hint: 'Brand',
          onChanged: (v) => controller.setTitle(
            TitleText(brand: v, product: t.product, ingredients: t.ingredients),
          ),
        ),
        const SizedBox(height: 6),
        _SyncedField(
          value: t.product,
          hint: 'Product',
          onChanged: (v) => controller.setTitle(
            TitleText(brand: t.brand, product: v, ingredients: t.ingredients),
          ),
        ),
        const SizedBox(height: 6),
        _SyncedField(
          value: t.ingredients,
          hint: controller.style.detailHint,
          onChanged: (v) => controller.setTitle(
            TitleText(brand: t.brand, product: t.product, ingredients: v),
          ),
        ),
        const SizedBox(height: 14),
        const _Heading('Captions'),
        _SyncedField(
          value: controller.lines.join('\n'),
          hint: 'The spoken words, one sentence per line',
          onChanged: controller.setLines,
          lines: 8,
        ),
      ],
    );
  }
}

/// A text field that follows [value] when it changes from outside, and is
/// left alone while the person is typing in it.
class _SyncedField extends StatefulWidget {
  const _SyncedField({
    required this.value,
    required this.hint,
    required this.onChanged,
    this.expands = false,
    this.lines = 1,
  });

  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool expands;
  final int lines;

  @override
  State<_SyncedField> createState() => _SyncedFieldState();
}

class _SyncedFieldState extends State<_SyncedField> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(_SyncedField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    onChanged: widget.onChanged,
    expands: widget.expands,
    maxLines: widget.expands ? null : widget.lines,
    textAlignVertical: TextAlignVertical.top,
    style: const TextStyle(fontSize: 14, height: 1.4),
    decoration: InputDecoration(hintText: widget.hint, hintMaxLines: 4),
  );
}

class _Checks extends StatelessWidget {
  const _Checks(this.controller);
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final gap = (c.voice?.duration ?? 0) - c.clipsLength;
    final items = [
      if (c.needsRecut)
        (
          Icons.content_cut,
          Colors.amber,
          'These cuts follow ${c.cutStyle!.id}. Press Start to cut them in the '
              '${c.style.id} style before exporting.',
        ),
      if (c.checkError case final e?) (Icons.error_outline, Colors.amber, e),
      for (final h in c.ruleHits)
        (
          h.blocked ? Icons.block : Icons.help_outline,
          h.blocked ? const Color(0xFFFF6B78) : Colors.amber,
          '"${h.found}": ${h.why}',
        ),
      if (c.segments.isNotEmpty && gap > 0.3)
        (
          Icons.timer_outlined,
          Colors.amber,
          'The voice runs ${gap.toStringAsFixed(1)}s past the clips, so the '
              'last picture will freeze. Add or extend a clip.',
        ),
      for (final n in c.notes) (Icons.info_outline, _faint, n),
    ];
    if (items.isEmpty) return const SizedBox();
    return Container(
      constraints: const BoxConstraints(maxHeight: 170),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFF303038))),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          const _Heading('Check before posting'),
          for (final (icon, color, text) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(text, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
