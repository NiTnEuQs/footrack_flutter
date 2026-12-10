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
  final Set<String> _justAdded = {};

  @override
  void initState() {
    super.initState();

    _playerRefPath = widget.squadPlayer?.player?.path;
  }

  @override
  Widget build(BuildContext context) {
    var season = ref.watch(seasonChoseProvider);
    var match = ref.watch(matchChoseProvider);
    var players = season.getPlayers(ref);
    var squad = match
        .getSquad(ref)
        .map((s) => s.getPlayer(ref)?.reference.path)
        .nonNulls;

    List<Pair<String, String>> squadList = players
        .where(
          (player) =>
              !squad.contains(player.reference.path) &&
              !_justAdded.contains(player.reference.path),
        )
        .map((e) => Pair(e.reference.path, e.getName()))
        .toList()
      ..sort(comparePairSecondAsc);

    if (widget.squadPlayer == null &&
        !squadList.any((item) => item.first == _playerRefPath)) {
      _playerRefPath = squadList.firstOrNull?.first;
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
                child: players.isEmpty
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
                          ref.watch(clubChoseProvider)?.id,
                          ref.watch(seasonChoseProvider)?.id,
                          ref.watch(matchChoseProvider)?.id,
                          squadPlayer,
                        );

                    if (widget.keepOpen) {
                      setState(() {
                        final added = squadPlayer.player?.path;
                        if (added != null) _justAdded.add(added);
                        _playerRefPath = null;
                      });
                    } else {
                      Navigator.pop(context);
                    }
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
