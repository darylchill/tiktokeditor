import 'package:material_ui/material_ui.dart';

/// A text field that follows [value] when it changes from outside, and is
/// left alone while the person is typing in it.
class SyncedField extends StatefulWidget {
  const SyncedField({
    super.key,
    required this.value,
    required this.hint,
    required this.onChanged,
    this.expands = false,
    this.lines = 1,
    this.enabled = true,
  });

  final String value;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool expands;
  final int lines;
  final bool enabled;

  @override
  State<SyncedField> createState() => _SyncedFieldState();
}

class _SyncedFieldState extends State<SyncedField> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(SyncedField old) {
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
    enabled: widget.enabled,
    onChanged: widget.onChanged,
    expands: widget.expands,
    maxLines: widget.expands ? null : widget.lines,
    textAlignVertical: TextAlignVertical.top,
    style: const TextStyle(fontSize: 14, height: 1.4),
    decoration: InputDecoration(hintText: widget.hint, hintMaxLines: 4),
  );
}
