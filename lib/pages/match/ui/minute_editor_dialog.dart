import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// Edits the match minute of a foul, a card or an opponent goal.
Future<int?> showMinuteEditor(
  BuildContext context, {
  required String title,
  int? minute,
}) {
  return showDialog<int>(
    context: context,
    builder: (context) => _MinuteEditor(title: title, minute: minute),
  );
}

class _MinuteEditor extends StatefulWidget {
  const _MinuteEditor({
    required this.title,
    required this.minute,
  });

  final String title;
  final int? minute;

  @override
  State<_MinuteEditor> createState() => _MinuteEditorState();
}

class _MinuteEditorState extends State<_MinuteEditor> {
  late final TextEditingController _minute = TextEditingController(
    text: widget.minute?.toString() ?? "",
  );

  @override
  void dispose() {
    _minute.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _minute.text.trim();
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 0) return;
    Navigator.pop(context, parsed);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _minute,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(labelText: "Minute"),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Annuler"),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text("Enregistrer"),
        ),
      ],
    );
  }
}
