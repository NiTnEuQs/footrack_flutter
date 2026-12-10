import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:footrack_front/utils/live_banner.dart";

void main() {
  test("an empty match list does not clear a match already underway", () {
    final kept = stickyUnderway<String>(
      seasonChanged: false,
      incoming: const [],
      previous: const ["live"],
      underway: (match) => match == "live",
    );
    expect(kept, ["live"]);
  });

  test("a loaded list with no live match hides the banner", () {
    final kept = stickyUnderway<String>(
      seasonChanged: false,
      incoming: const ["done"],
      previous: const ["live"],
      underway: (match) => match == "live",
    );
    expect(kept, isEmpty);
  });

  test("changing season drops the previous banner", () {
    final kept = stickyUnderway<String>(
      seasonChanged: true,
      incoming: const [],
      previous: const ["live"],
      underway: (match) => match == "live",
    );
    expect(kept, isEmpty);
  });

  test("the banner hides only while the match route is the top page", () {
    expect(
      matchRouteIsOnTop(const [
        (name: "/", popup: false),
      ]),
      isFalse,
    );
    expect(
      matchRouteIsOnTop(const [
        (name: "/", popup: false),
        (name: matchScreenRouteName, popup: false),
      ]),
      isTrue,
    );
    expect(
      matchRouteIsOnTop(const [
        (name: "/", popup: false),
        (name: matchScreenRouteName, popup: false),
        (name: null, popup: true),
      ]),
      isTrue,
    );
    expect(
      matchRouteIsOnTop(const [
        (name: "/", popup: false),
        (name: matchScreenRouteName, popup: false),
        (name: "/squad", popup: false),
      ]),
      isFalse,
    );
  });

  testWidgets("pushing another page shows the banner slot again",
      (tester) async {
    final observer = MatchRouteObserver();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: const Text("home"),
      ),
    );
    expect(observer.onMatch.value, isFalse);

    observer.navigator?.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: matchScreenRouteName),
        builder: (_) => const Text("match"),
      ),
    );
    await tester.pumpAndSettle();
    expect(observer.onMatch.value, isTrue);

    showDialog<void>(
      context: tester.element(find.text("match")),
      builder: (_) => const AlertDialog(title: Text("but")),
    );
    await tester.pumpAndSettle();
    expect(observer.onMatch.value, isTrue);

    observer.navigator?.pop();
    await tester.pumpAndSettle();
    expect(observer.onMatch.value, isTrue);

    observer.navigator?.push(
      MaterialPageRoute<void>(
        builder: (_) => const Text("squad"),
      ),
    );
    await tester.pumpAndSettle();
    expect(observer.onMatch.value, isFalse);

    observer.navigator?.pop();
    await tester.pumpAndSettle();
    expect(observer.onMatch.value, isTrue);
  });
}
