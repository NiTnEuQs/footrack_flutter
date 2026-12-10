import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/opponent_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/pages/match/ui/match_screen.dart";
import "package:footrack_front/utils/match_clock.dart";

/// Red strip shown on every screen except the match itself, while a match
/// is underway. Several matches open a picker.
class LiveMatchBanner extends ConsumerWidget {
  const LiveMatchBanner({super.key, required this.navigatorKey});

  final GlobalKey<NavigatorState> navigatorKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(matchScreenOpenProvider)) return const SizedBox.shrink();
    final season = ref.watch(seasonChoseProvider);
    if (season == null) return const SizedBox.shrink();
    final underway = season
        .getMatchs(ref)
        .where((match) => matchIsUnderway(match.getStatus()))
        .toList();
    if (underway.isEmpty) return const SizedBox.shrink();
    final label = underway.length == 1
        ? "Match en cours · ${underway.first.getOpponent(ref).getName(defaultValue: "Adversaire")}"
        : "${underway.length} matchs en cours";
    return Material(
      color: const Color(0xFFC62828),
      child: SafeArea(
        bottom: false,
        child: InkWell(
          onTap: () => _open(context, ref, underway),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.sports_soccer, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, List<Match> matches) {
    if (matches.length == 1) {
      _push(ref, matches.first);
      return;
    }
    final navigator = navigatorKey.currentState;
    final dialogContext = navigatorKey.currentContext;
    if (navigator == null || dialogContext == null) return;
    showDialog<void>(
      context: dialogContext,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Match en cours"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final match in matches)
                ListTile(
                  title: Text(
                    match.getOpponent(ref).getName(defaultValue: "Adversaire"),
                  ),
                  subtitle: Text(match.getStatus().format()),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _push(ref, match);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _push(WidgetRef ref, Match match) {
    ref.read(matchChoseProvider.notifier).state = match;
    navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const MatchScreen()),
    );
  }
}
