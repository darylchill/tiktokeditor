import 'package:material_ui/material_ui.dart';

import '../../../config/theme.dart';

/// The parts of a new style that are words, with what each one is for.
const _fields = [
  ('id', 'Name', 1),
  ('summary', 'Use it for', 3),
  ('planning', 'Shots and pace', 6),
  ('titleRule', 'Opening title', 3),
  ('guide', 'Look and feel', 6),
];

/// 20261225 - Lets the person correct and name a style the AI wrote before it is
/// saved. Closes itself once saved.
class StyleReview extends StatefulWidget {
  /// 20261225 - Reviews [draft]. [onSave] returns what went wrong, or null.
  const StyleReview({required this.draft, required this.onSave, super.key});
  final Map<String, dynamic> draft;
  final Future<String?> Function(Map<String, dynamic>) onSave;

  @override
  State<StyleReview> createState() => _StyleReviewState();
}

class _StyleReviewState extends State<StyleReview> {
  late final _texts = {
    for (final (key, _, _) in _fields)
      key: TextEditingController(text: '${widget.draft[key] ?? ''}'),
  };
  bool _saving = false;
  String? _problem;

  @override
  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    super.dispose();
  }

  /// 20261225 - Saves the corrected style, or stays open to show the problem.
  Future<void> _save() async {
    setState(() {
      _saving = true;
      _problem = null;
    });
    final problem = await widget.onSave({
      ...widget.draft,
      for (final MapEntry(:key, :value) in _texts.entries) key: value.text,
    });
    if (!mounted) return;
    if (problem == null) return Navigator.pop(context);
    setState(() {
      _saving = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Review the new style'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The AI saw still frames only, so check the pace. The usual claim '
              'and content rules apply to every style and cannot be changed '
              'here.',
              style: TextStyle(color: faint, fontSize: 12),
            ),
            for (final (key, label, lines) in _fields) ...[
              const SizedBox(height: 10),
              Text(label, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              TextField(
                key: ValueKey(key),
                controller: _texts[key],
                enabled: !_saving,
                minLines: 1,
                maxLines: lines,
              ),
            ],
            if (_problem case final problem?) ...[
              const SizedBox(height: 10),
              Text(problem, style: const TextStyle(color: danger)),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Not yet'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Save style'),
      ),
    ],
  );
}
