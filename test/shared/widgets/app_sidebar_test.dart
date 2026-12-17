/// The side rail of a tablet, desktop or television layout: it opens to show
/// its labels for a mouse hovering it or a remote or keyboard steering focus
/// through it - never for a finger that tapped it (on an iPad a tapped item
/// once stayed enlarged, as if hovered, until a mouse came by).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';
import 'package:skystream/shared/focus/app_focus.dart';
import 'package:skystream/shared/widgets/app_sidebar.dart';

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

  testWidgets('a key steering focus opens the rail', (
    tester,
  ) async {
    final nodes = await _pump(tester);
    nodes.first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(nodes[1].hasFocus, isTrue);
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
    final scheme = Theme.of(tester.element(find.byType(AppSidebar))).colorScheme;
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
}
