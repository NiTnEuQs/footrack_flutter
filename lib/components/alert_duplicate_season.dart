import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:footrack_front/database/ft_providers.dart';
import 'package:footrack_front/models/season.dart';

class AlertDuplicateSeason extends StatefulWidget {
  const AlertDuplicateSeason({
    Key? key,
    required this.ref,
    required this.season,
  }) : super(key: key);

  final WidgetRef ref;
  final Season season;

  @override
  State<AlertDuplicateSeason> createState() => _AlertDuplicateSeasonState();
}

class _AlertDuplicateSeasonState extends State<AlertDuplicateSeason> {
  bool _keepPlayers = true;
  bool _keepMatches = true;
  bool _keepOpponents = true;
  bool _saving = false;
  String? _error;

  Future<void> _duplicate() async {
    setState(() {
      _saving = true;
      _error = null;
    });

    var created = false;
    try {
      created = await widget.ref.read(dbProvider).duplicateSeason(
            widget.season.id,
            keepPlayers: _keepPlayers,
            keepMatches: _keepMatches,
            keepOpponents: _keepOpponents,
          );
    } catch (_) {
      created = false;
    }

    if (!mounted) return;
    if (created) {
      Navigator.pop(context, true);
      return;
    }

    setState(() {
      _saving = false;
      _error = "La duplication a échoué";
    });
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => !_saving,
      child: AlertDialog(
        title: const Text("Dupliquer la saison"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.season.getName(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                "Le club et les dates sont recopiés. Le nom est suivi de (copie).",
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              _option(
                label: "Conserver les joueurs",
                value: _keepPlayers,
                onChanged: (value) => setState(() => _keepPlayers = value),
              ),
              _option(
                label: "Conserver les matchs",
                subtitle: "Buts et remplacements inclus",
                value: _keepMatches,
                onChanged: (value) => setState(() => _keepMatches = value),
              ),
              _option(
                label: "Conserver les adversaires",
                value: _keepOpponents,
                onChanged: (value) => setState(() => _keepOpponents = value),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: _saving ? null : _duplicate,
            child: Text(_saving ? "Duplication…" : "Dupliquer"),
          ),
        ],
      ),
    );
  }

  Widget _option({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              if (subtitle != null)
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: _saving ? null : onChanged,
        ),
      ],
    );
  }
}
