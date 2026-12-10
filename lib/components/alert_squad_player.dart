import "package:collection/collection.dart";
import "package:flamingo/flamingo.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/core/ui/spacings.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/extensions/object_extensions.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/player_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/extensions/squad_player_extension.dart";
import "package:footrack_front/models/player.dart";
import "package:footrack_front/models/squad_player.dart";
import "package:footrack_front/utils/comparables.dart";
import "package:footrack_front/utils/tuples.dart";

class AlertSquadPlayer extends ConsumerStatefulWidget {
  const AlertSquadPlayer({
    super.key,
    this.squadPlayer,
    this.keepOpen = false,
  });

  final SquadPlayer? squadPlayer;

  /// After a successful add, stay open so another player can be picked.
  final bool keepOpen;

  @override
  ConsumerState<AlertSquadPlayer> createState() => _AlertSquadPlayerState();
}

class _AlertSquadPlayerState extends ConsumerState<AlertSquadPlayer> {
  String? _playerRefPath;
  final Set<String> _pendingAdds = {};

  /// Players still offered while the dialog stays open. Updated locally so a
  /// fast second tap does not rebuild the list from the server.
  List<Pair<String, String>>? _keptOpenChoices;
  bool _anySeasonPlayer = false;

  @override
  void initState() {
    super.initState();
    _playerRefPath = widget.squadPlayer?.player?.path;
    if (widget.keepOpen) {
      _keptOpenChoices = _readAvailablePlayers();
      _playerRefPath ??= _keptOpenChoices?.firstOrNull?.first;
    }
  }

  List<Pair<String, String>> _readAvailablePlayers() {
    final season = ref.read(seasonChoseProvider);
    final match = ref.read(matchChoseProvider);
    final List<Player> players =
        season == null ? const [] : ref.read(season.playersProvider);
    _anySeasonPlayer = players.isNotEmpty;
    final onSheet = <String>{};
    if (match != null) {
      for (final squadPlayer in ref.read(match.squadProvider)) {
        final path = squadPlayer.player?.path;
        if (path != null && path.isNotEmpty) onSheet.add(path);
      }
    }
    final choices = <Pair<String, String>>[];
    for (final player in players) {
      final path = player.reference.path;
      if (onSheet.contains(path) || _pendingAdds.contains(path)) continue;
      choices.add(Pair(path, player.getName()));
    }
    choices.sort(comparePairSecondAsc);
    return choices;
  }

  @override
  Widget build(BuildContext context) {
    final List<Pair<String, String>> squadList;
    final bool seasonHasPlayers;
    if (widget.keepOpen) {
      squadList = _keptOpenChoices ?? const [];
      seasonHasPlayers = _anySeasonPlayer;
    } else {
      final season = ref.watch(seasonChoseProvider);
      final match = ref.watch(matchChoseProvider);
      final players = season.getPlayers(ref);
      final squad = match
          .getSquad(ref)
          .map((s) => s.getPlayer(ref)?.reference.path)
          .nonNulls;
      seasonHasPlayers = players.isNotEmpty;
      squadList = players
          .where((player) => !squad.contains(player.reference.path))
          .map((e) => Pair(e.reference.path, e.getName()))
          .toList()
        ..sort(comparePairSecondAsc);
      if (widget.squadPlayer == null &&
          !squadList.any((item) => item.first == _playerRefPath)) {
        _playerRefPath = squadList.firstOrNull?.first;
      }
    }

    return AlertDialog(
      title: Text(widget.squadPlayer != null
          ? "Modifier le joueur"
          : "Ajouter un joueur"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.sports_soccer),
              const SizedBox(width: Spacing.xs),
              Expanded(
                child: !seasonHasPlayers
                    ? Container(
                        height: Spacing.xl4,
                        alignment: Alignment.centerLeft,
                        child: const Text("Pas de joueur"),
                      )
                    : squadList.isEmpty
                        ? Container(
                            height: Spacing.xl4,
                            alignment: Alignment.centerLeft,
                            child: const Text(
                                "Tous les joueurs sont sur la feuille"),
                          )
                        : DropdownButton(
                            isExpanded: true,
                            value: _playerRefPath,
                            items: squadList.map<DropdownMenuItem<String>>(
                                (Pair<String, String> value) {
                              return DropdownMenuItem<String>(
                                value: value.first,
                                child: Text(value.second ?? ""),
                              );
                            }).toList(),
                            onChanged: (String? value) {
                              setState(() {
                                _playerRefPath = value;
                              });
                            },
                          ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        if (widget.squadPlayer != null)
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);

              showDialog(
                context: context,
                builder: (context) {
                  return Consumer(
                    builder:
                        (BuildContext context, WidgetRef ref, Widget? child) {
                      return AlertDialog(
                        title: const Text(
                            "Êtes-vous sûr de vouloir enlever ce joueur de l'effectif ?"),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            child: const Text("Annuler"),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              ref.read(dbProvider).removeSquadPlayer(
                                    ref.watch(clubChoseProvider)?.id,
                                    ref.watch(seasonChoseProvider)?.id,
                                    ref.watch(matchChoseProvider)?.id,
                                    widget.squadPlayer!.id,
                                  );

                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                            child: const Text("Enlever"),
                          ),
                        ],
                      );
                    },
                  );
                },
              );
            },
            style: ElevatedButton.styleFrom(
              foregroundColor: Colors.redAccent,
            ),
            child: const Text("Enlever"),
          ),
        ElevatedButton(
          onPressed: widget.squadPlayer == null && squadList.isEmpty
              ? null
              : () {
                  if (widget.keepOpen && widget.squadPlayer == null) {
                    final path = _playerRefPath;
                    if (path == null || !_pendingAdds.add(path)) return;
                    final added = SquadPlayer()
                      ..player = FirebaseFirestore.instance.doc(path);
                    ref.read(dbProvider).addNewSquadPlayer(
                          ref.read(clubChoseProvider)?.id,
                          ref.read(seasonChoseProvider)?.id,
                          ref.read(matchChoseProvider)?.id,
                          added,
                        );
                    setState(() {
                      _keptOpenChoices = [
                        for (final item in _keptOpenChoices ??
                            const <Pair<String, String>>[])
                          if (item.first != path) item,
                      ];
                      _playerRefPath = _keptOpenChoices?.firstOrNull?.first;
                    });
                    return;
                  }
                  var match = ref.watch(matchChoseProvider);
                  var squad = match.getSquad(ref);
                  var playerIds = squad.map((e) => e.player?.id);
                  var squadPlayer = SquadPlayer()
                    ..player = _playerRefPath
                        ?.let((it) => FirebaseFirestore.instance.doc(it));

                  if (widget.squadPlayer != null) {
                    ref.read(dbProvider).editSquadPlayer(
                          ref.watch(clubChoseProvider)?.id,
                          ref.watch(seasonChoseProvider)?.id,
                          ref.watch(matchChoseProvider)?.id,
                          widget.squadPlayer!.id,
                          squadPlayer,
                        );

                    Navigator.pop(context);
                  } else if (!playerIds.contains(squadPlayer.player?.id)) {
                    ref.read(dbProvider).addNewSquadPlayer(
                          ref.read(clubChoseProvider)?.id,
                          ref.read(seasonChoseProvider)?.id,
                          ref.read(matchChoseProvider)?.id,
                          squadPlayer,
                        );
                    Navigator.pop(context);
                  } else {
                    Navigator.pop(context);

                    showDialog(
                      context: context,
                      builder: (context) {
                        return const AlertDialog(
                          title: Text("Attention"),
                          content: Text("Ce joueur est déjà dans l'effectif"),
                        );
                      },
                    );
                  }
                },
          child: Text(widget.squadPlayer != null ? "Modifier" : "Ajouter"),
        ),
      ],
    );
  }
}
