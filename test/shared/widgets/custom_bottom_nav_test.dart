import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';
import 'package:aeroflix/shared/widgets/custom_bottom_nav.dart';

/// The Material 3 navigation bar a phone shows, and a desktop window narrower than 600 dp, where a
/// keyboard moves through it.
void main() {
  Future<void> pump(WidgetTester tester, Brightness brightness) =>
      tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            bottomNavigationBar: CustomBottomNavBar(
              currentIndex: 0,
              onTap: (_) {},
            ),
          ),
        ),
      );

  /// The cells drawing a border: the focus ring.
  Finder rings() => find.byWidgetPredicate(
    (w) =>
        w is AnimatedContainer &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).border != null,
  );

  testWidgets('the focused tab wears the focus ring, the selected one too', (
    tester,
  ) async {
    // WCAG 2.4.7: focus has to show, and not as a colour alone (1.4.1) - the
    // selected tab is already in the accent colour, so a colour change would
    // show nothing on it at all.
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await pump(tester, Brightness.dark);
    expect(rings(), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(rings(), findsOne, reason: 'Home: selected and focused');
    final home = tester.getRect(rings());

    // One press, one tab: the next press is on Explore, which follows Home.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(rings(), findsOne, reason: 'Explore: focused');
    expect(tester.getRect(rings()).left, greaterThan(home.right - 1));
  });

  testWidgets('every tab is an icon over its name, named to a screen reader '
      'once; the selected one sits on the accent', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, Brightness.dark);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(CustomBottomNavBar));
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final labels = [
      l10n.home,
      l10n.explore,
      l10n.search,
      l10n.library,
      l10n.settings,
    ];
    for (final label in labels) {
      expect(find.text(label), findsOne, reason: label);
      expect(find.bySemanticsLabel(label), findsOne, reason: label);
    }
    // In the viewer's order: Home, Explore, Search, Library, Settings.
    final lefts = [
      for (final label in labels) tester.getCenter(find.text(label)).dx,
    ];
    expect(lefts, [...lefts]..sort());
    expect(
      tester.widget<Text>(find.text(l10n.home)).style?.color,
      scheme.primary,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.home_rounded)).color,
      scheme.onPrimary,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.explore_outlined)).color,
      scheme.onSurfaceVariant,
    );
    semantics.dispose();
  });

  testWidgets('a narrow phone lays the bar out without overflowing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, Brightness.dark);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
