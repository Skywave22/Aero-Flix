/// The side rail of a tablet, desktop or television layout: it opens to show
/// its labels for a mouse hovering it or a remote or keyboard steering focus
/// through it - never for a finger that tapped it (on an iPad a tapped item
/// once stayed enlarged, as if hovered, until a mouse came by).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';
import 'package:aeroflix/shared/focus/app_focus.dart';
import 'package:aeroflix/shared/widgets/app_sidebar.dart';

/// The rail as the app installs it: under the root's [FocusVisibilityScope].
Future<List<FocusNode>> _pump(
  WidgetTester tester, {
  bool television = false,
}) async {
  final nodes = List.generate(
    kSidebarDestinationCount,
    (i) => FocusNode(debugLabel: 'rail $i'),
  );
  addTearDown(() {
    for (final node in nodes) {
      node.dispose();
    }
  });
  var index = 0;
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            FocusVisibilityScope(television: television, child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Align(
              alignment: Alignment.centerLeft,
              child: AppSidebar(
                currentIndex: index,
                onItemTapped: (i) => setState(() => index = i),
                focusNodes: nodes,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return nodes;
}

/// Whether the rail is open: wide enough for its labels.
bool _open(WidgetTester tester) =>
    tester.getSize(find.byKey(kSidebarRailKey)).width ==
    AppSidebar.expandedWidth;

/// Whether any item's label shows.
bool _labelShows(WidgetTester tester) => tester
    .widgetList<AnimatedOpacity>(
      find.descendant(
        of: find.byType(AppSidebar),
        matching: find.byType(AnimatedOpacity),
      ),
    )
    .any((label) => label.opacity > 0);

void main() {
  testWidgets('a tap leaves the rail at rest: closed, no label', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();
    expect(_open(tester), isFalse);
    expect(_labelShows(tester), isFalse);
  });

  testWidgets('a key steering focus opens the rail', (tester) async {
    final nodes = await _pump(tester);
    nodes.first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    // Down goes in the viewer's order: Explore (branch 2) follows Home.
    expect(nodes[2].hasFocus, isTrue);
    expect(_open(tester), isTrue);
    expect(_labelShows(tester), isTrue);
  });

  testWidgets('on a television, focus opens the rail from the start', (
    tester,
  ) async {
    final nodes = await _pump(tester, television: true);
    nodes.first.requestFocus();
    await tester.pumpAndSettle();
    expect(_open(tester), isTrue);
  });

  testWidgets('the selected destination wears the accent, the rest do not', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pumpAndSettle();
    final scheme = Theme.of(tester.element(find.byType(AppSidebar)))
        .colorScheme;
    // The selected item's icon is filled and laid on the accent.
    expect(
      tester.widget<Icon>(find.byIcon(Icons.explore)).color,
      scheme.onPrimary,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.home_outlined)).color,
      scheme.onSurfaceVariant,
    );
  });

  testWidgets('a wide desktop window gets the labelled rail: always open, '
      'names beside the icons, in the viewer\'s order', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nodes = List.generate(
      kSidebarDestinationCount,
      (i) => FocusNode(debugLabel: 'rail $i'),
    );
    addTearDown(() {
      for (final node in nodes) {
        node.dispose();
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.centerLeft,
              child: AppSidebar(
                currentIndex: 0,
                onItemTapped: (_) {},
                focusNodes: nodes,
                labelled: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(kSidebarRailKey)).width,
      AppSidebar.labelledWidth,
    );
    final l10n = AppLocalizations.of(tester.element(find.byType(AppSidebar)))!;
    final tops = [
      for (final label in [
        l10n.home,
        l10n.explore,
        l10n.search,
        l10n.library,
        l10n.settings,
      ])
        tester.getCenter(find.text(label)).dy,
    ];
    expect(tops, [...tops]..sort(), reason: 'top to bottom in that order');
    expect(_labelShows(tester), isTrue);
  });
}
