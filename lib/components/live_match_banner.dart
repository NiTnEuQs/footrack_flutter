import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:footrack_front/database/ft_providers.dart";
import "package:footrack_front/enums/match_status_enum.dart";
import "package:footrack_front/models/extensions/match_extension.dart";
import "package:footrack_front/models/extensions/opponent_extension.dart";
import "package:footrack_front/models/extensions/season_extension.dart";
import "package:footrack_front/models/match.dart";
import "package:footrack_front/pages/match/ui/match_screen.dart";
import "package:footrack_front/utils/live_banner.dart";
import "package:footrack_front/utils/match_clock.dart";

/// Red strip shown on every screen except the match itself, while a match
/// is underway (playing, timeout, half time or the second half). Several matches open
/// a picker.
class LiveMatchBanner extends ConsumerStatefulWidget {
  const LiveMatchBanner({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<LiveMatchBanner> createState() => _LiveMatchBannerState();
}

class _LiveMatchBannerState extends ConsumerState<LiveMatchBanner> {
  String? _seasonId;
  List<Match> _sticky = const [];
  final Map<String, String> _names = {};

  @override
  Widget build(BuildContext context) {
    final season = ref.watch(seasonChoseProvider);
    final incoming = season == null ? const <Match>[] : season.getMatchs(ref);
    _sticky = stickyUnderway<Match>(
      seasonChanged: season == null || season.id != _seasonId,
      incoming: incoming,
      previous: _sticky,
      underway: (match) => matchIsUnderway(match.getStatus()),
    );
    _seasonId = season?.id;
    final underway = _sticky;
    final names = <String, String>{
      for (final match in underway) match.id: _name(match),
    };
    final label = underway.length == 1
        ? "Match en cours · ${names[underway.first.id] ?? "Adversaire"}"
        : "${underway.length} matchs en cours";

    return ValueListenableBuilder<bool>(
      valueListenable: matchRouteObserver.onMatch,
      builder: (context, onMatch, _) {
        if (onMatch || underway.isEmpty) return widget.child;
        return Column(
          children: [
            Material(
              color: const Color(0xFFC62828),
              child: SafeArea(
                bottom: false,
                child: InkWell(
                  onTap: () => _open(underway, names),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.sports_soccer,
                          color: Colors.white,
                          size: 18,
                        ),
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
            ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: widget.child,
              ),
            ),
          ],
        );
      },
    );
  }

  String _name(Match match) {
    final key = match.id;
    final loaded = match.getOpponent(ref).getName(defaultValue: "");
    if (loaded.isNotEmpty) _names[key] = loaded;
    return _names[key] ?? "Adversaire";
  }

  void _open(List<Match> matches, Map<String, String> names) {
    if (matches.length == 1) {
      _push(matches.first);
      return;
    }
    final navigator = widget.navigatorKey.currentState;
    final dialogContext = widget.navigatorKey.currentContext;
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
                  title: Text(names[match.id] ?? "Adversaire"),
                  subtitle: Text(match.getStatus().format()),
                  onTap: () {
                    Navigator.pop(dialogContext);
                    _push(match);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _push(Match match) {
    ref.read(matchChoseProvider.notifier).state = match;
    widget.navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: matchScreenRouteName),
        builder: (_) => const MatchScreen(),
      ),
    );
  }
}
