import "package:flutter/material.dart";
import "package:flutter/services.dart";

/// A player that can be assigned to a foul or a card.
class EventPlayerChoice {
  const EventPlayerChoice({
    required this.path,
    required this.name,
  });

  final String path;
  final String name;
}

/// Minute, and the player when the event is a foul or a card.
class RecordedEventEdit {
  const RecordedEventEdit({
    required this.minute,
    this.playerPath,
  });

  final int minute;
  final String? playerPath;
}

/// Edits the match minute of an opponent goal.
Future<int?> showMinuteEditor(
  BuildContext context, {
  required String title,
  int? minute,
}) async {
  final edit = await showEventEditor(context, title: title, minute: minute);
  return edit?.minute;
}

/// Edits the minute, and the player when [players] is not empty.
Future<RecordedEventEdit?> showEventEditor(
  BuildContext context, {
  required String title,
  int? minute,
  String? playerPath,
  List<EventPlayerChoice> players = const [],
}) {
  return showDialog<RecordedEventEdit>(
    context: context,
    builder: (context) => _MinuteEditor(
      title: title,
      minute: minute,
      playerPath: playerPath,
      players: players,
    ),
  );
}

class _MinuteEditor extends StatefulWidget {
  const _MinuteEditor({
    required this.title,
    required this.minute,
    required this.playerPath,
    required this.players,
  });

  final String title;
  final int? minute;
  final String? playerPath;
  final List<EventPlayerChoice> players;

  @override
  State<_MinuteEditor> createState() => _MinuteEditorState();
}

class _MinuteEditorState extends State<_MinuteEditor> {
  late final TextEditingController _minute = TextEditingController(
    text: widget.minute?.toString() ?? "",
  );
  late String? _playerPath = widget.playerPath;

  @override
  void dispose() {
    _minute.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _minute.text.trim();
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 0) return;
    if (widget.players.isNotEmpty &&
        (_playerPath == null || _playerPath!.isEmpty)) {
      return;
    }
    Navigator.pop(
      context,
      RecordedEventEdit(minute: parsed, playerPath: _playerPath),
    );
  }

  @override
  Widget build(BuildContext context) {
    final known = widget.players.any((player) => player.path == _playerPath);
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.players.isNotEmpty)
            DropdownButton<String>(
              isExpanded: true,
              value: known ? _playerPath : null,
              hint: const Text("Joueur"),
              items: [
                for (final player in widget.players)
                  DropdownMenuItem<String>(
                    value: player.path,
                    child: Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _playerPath = value),
            ),
          TextField(
            controller: _minute,
            autofocus: widget.players.isEmpty,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: "Minute"),
            onSubmitted: (_) => _save(),
          ),
        ],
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
