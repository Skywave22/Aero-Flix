/// Home's redesigned top: the spotlight (an inset card on a phone, a
/// full-bleed slide with an Up next column on the wide layout), the type
/// chips and the Top 10 row.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeroflix/core/domain/entity/multimedia_item.dart';
import 'package:aeroflix/features/explore/presentation/widgets/explore_carousel.dart';
import 'package:aeroflix/features/home/presentation/widgets/home_type_filter.dart';
import 'package:aeroflix/features/home/presentation/widgets/top_ten_row.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';
import 'package:visibility_detector/visibility_detector.dart';

MultimediaItem _movie(
  int i, {
  MultimediaContentType type = MultimediaContentType.movie,
}) => MultimediaItem(
  title: 'Title $i',
  url: 'https://fake.test/$i',
  posterUrl: '',
  bannerUrl: '',
  contentType: type,
  year: 2020 + i,
);

Widget _app(Widget child) => ProviderScope(
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  ),
);

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() {
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });
  tearDown(() {
    VisibilityDetectorController.instance.updateInterval = const Duration(
      milliseconds: 500,
    );
  });

  group('spotlight on a phone', () {
    testWidgets('is an inset card under the top bar, with its pills below '
        'the card rather than on it', (tester) async {
      _size(tester, const Size(412, 915));
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            child: ExploreCarousel(
              movies: List.generate(5, _movie),
              spotlight: true,
              topInset: 80,
            ),
          ),
        ),
      );
      await tester.pump();

      final card = tester.getRect(
        find
            .ancestor(
              of: find.text('Title 0'),
              matching: find.byType(ClipRRect),
            )
            .last,
      );
      expect(card.left, 16);
      expect(card.right, 412 - 16);
      expect(card.top, 80 + 8);

      final play = tester.getRect(find.text('Play'));
      expect(card.contains(play.center), isTrue);
      expect(find.text('Up next in spotlight'), findsNothing);
    });

    testWidgets('Play plays; the card itself opens the title', (tester) async {
      _size(tester, const Size(412, 915));
      MultimediaItem? played;
      MultimediaItem? opened;
      await tester.pumpWidget(
        _app(
          ExploreCarousel(
            movies: List.generate(3, _movie),
            spotlight: true,
            onPlay: (m) => played = m,
            onTap: (m) => opened = m,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Play'));
      expect(played?.title, 'Title 0');
      expect(opened, isNull);

      await tester.tap(find.text('Title 0'));
      expect(opened?.title, 'Title 0');
    });
  });

  group('spotlight on the wide layout', () {
    testWidgets('lists what is up next and brings a clicked one up', (
      tester,
    ) async {
      _size(tester, const Size(1440, 900));
      await tester.pumpWidget(
        _app(
          ExploreCarousel(
            movies: List.generate(6, _movie),
            spotlight: true,
            sourceName: 'Netflix Mirror',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Up next in spotlight'), findsOneWidget);
      // The slide on screen and the three after it.
      for (final title in ['TITLE 0', 'TITLE 1', 'TITLE 2', 'TITLE 3']) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('TITLE 4'), findsNothing);
      expect(find.text('More info'), findsOneWidget);
      expect(find.text('Available on:'), findsOneWidget);
      expect(find.text('Netflix Mirror'), findsOneWidget);

      await tester.tap(find.text('TITLE 2'));
      // The transition starts on the next frame, runs 400 ms, and the old
      // slide goes on the frame after it ends.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(find.text('Title 2'), findsOneWidget);
      expect(find.text('Title 0'), findsNothing);
      // The column follows: the new slide leads it.
      expect(
        tester.getTopLeft(find.text('TITLE 2')).dy,
        lessThan(tester.getTopLeft(find.text('TITLE 3')).dy),
      );
      expect(find.text('TITLE 0'), findsNothing);
    });

    testWidgets('a window too narrow for the column keeps the pills', (
      tester,
    ) async {
      _size(tester, const Size(960, 700));
      await tester.pumpWidget(
        _app(
          ExploreCarousel(movies: List.generate(4, _movie), spotlight: true),
        ),
      );
      await tester.pump();
      expect(find.text('Up next in spotlight'), findsNothing);
      expect(find.text('More info'), findsWidgets);
    });

    testWidgets('the slide text rises clear of a sheet over its foot', (
      tester,
    ) async {
      _size(tester, const Size(1440, 900));
      await tester.pumpWidget(
        _app(
          ExploreCarousel(
            movies: List.generate(2, _movie),
            spotlight: true,
            bottomOverlap: 44,
          ),
        ),
      );
      await tester.pump();
      final heroHeight = ExploreCarousel.spotlightWideHeight(
        const Size(1440, 900),
      );
      expect(
        tester.getRect(find.text('Play')).bottom,
        lessThan(heroHeight - 44),
      );
    });
  });

  group('type chips', () {
    test('list the kinds present, in chip order', () {
      final types = homeFilterTypesIn([
        [
          _movie(0, type: MultimediaContentType.anime),
          _movie(1, type: MultimediaContentType.movie),
        ],
        [_movie(2, type: MultimediaContentType.other)],
      ]);
      expect(types, [MultimediaContentType.movie, MultimediaContentType.anime]);
    });

    testWidgets('one kind is no choice, so no chips', (tester) async {
      await tester.pumpWidget(
        _app(
          HomeTypeFilter(
            types: const [MultimediaContentType.movie],
            selected: null,
            onSelected: (_) {},
          ),
        ),
      );
      expect(find.text('For you'), findsNothing);
    });

    testWidgets('pick a kind, and pick it again to show everything', (
      tester,
    ) async {
      MultimediaContentType? selected;
      var calls = 0;
      Widget build() => _app(
        HomeTypeFilter(
          types: const [
            MultimediaContentType.movie,
            MultimediaContentType.series,
          ],
          selected: selected,
          onSelected: (t) {
            calls++;
            selected = t;
          },
        ),
      );
      await tester.pumpWidget(build());
      expect(find.text('For you'), findsOneWidget);

      await tester.tap(find.text('Movies'));
      expect(selected, MultimediaContentType.movie);
      await tester.pumpWidget(build());
      await tester.tap(find.text('Movies'));
      expect(selected, isNull);
      expect(calls, 2);
    });
  });

  group('Top 10', () {
    testWidgets('ranks at most ten, and opens the one tapped', (tester) async {
      _size(tester, const Size(2400, 600));
      MultimediaItem? opened;
      await tester.pumpWidget(
        _app(
          TopTenRow(
            title: 'Top 10 today',
            items: List.generate(12, _movie),
            onTap: (m) => opened = m,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Top 10 today'), findsOneWidget);
      expect(find.bySemanticsLabel('1. Title 0'), findsOneWidget);
      expect(find.bySemanticsLabel('10. Title 9'), findsOneWidget);
      expect(find.bySemanticsLabel('11. Title 10'), findsNothing);

      await tester.tap(find.bySemanticsLabel('3. Title 2'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened?.title, 'Title 2');
    });

    testWidgets('fewer than three is no ranking', (tester) async {
      await tester.pumpWidget(
        _app(
          TopTenRow(
            title: 'Top 10 today',
            items: List.generate(2, _movie),
            onTap: (_) {},
          ),
        ),
      );
      expect(find.text('Top 10 today'), findsNothing);
    });
  });
}
