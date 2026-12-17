import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';
import 'package:skystream/shared/widgets/custom_bottom_nav.dart';

/// The bar a phone shows, and a desktop window narrower than 600 dp, where a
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

    // One press, one tab: the next press is on Search.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(rings(), findsOne, reason: 'Search: focused');
    expect(tester.getRect(rings()).left, greaterThan(home.right - 1));
  });

  testWidgets('the selected tab is labelled; the others are icons only', (
    tester,
  ) async {
    await pump(tester, Brightness.dark);
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CustomBottomNavBar)),
    )!;
    expect(find.text(l10n.home), findsOne);
    for (final other in [l10n.search, l10n.explore, l10n.library]) {
      expect(find.text(other), findsNothing, reason: other);
    }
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
