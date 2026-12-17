/// The details page's Where it plays panel and the wide episode grid's
/// search: which source is marked BEST, in what order the sources show, and
/// which episodes a query finds.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skystream/core/domain/entity/multimedia_item.dart';
import 'package:skystream/features/details/presentation/widgets/details_layout_widgets.dart';
import 'package:skystream/features/details/presentation/widgets/provider_search_section.dart';
import 'package:skystream/features/details/presentation/widgets/where_it_plays_panel.dart';
import 'package:skystream/features/search/presentation/search_provider.dart';
import 'package:skystream/features/search/presentation/search_sources.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';

MultimediaItem _item(String title) =>
    MultimediaItem(title: title, url: 'https://x/$title', posterUrl: '');

ProviderSearchResult _result(String name, List<String> titles) =>
    ProviderSearchResult(
      providerId: 'pkg.$name',
      providerName: name,
      results: [for (final t in titles) _item(t)],
      kind: SearchSourceKind.skystream,
    );

Episode _ep(int n, String name) =>
    Episode(name: name, url: 'https://x/e$n', season: 1, episode: n);

void main() {
  group('WhereItPlaysLine.from', () {
    test('marks the first exact title BEST and moves it to the top', () {
      final lines = WhereItPlaysLine.from([
        _result('Alpha', ['Dune: Part Two', 'Dune']),
        _result('Beta', ['dune']),
        _result('Gamma', ['Dune!']),
      ], 'Dune');

      expect(lines.map((l) => l.providerName), ['Beta', 'Alpha', 'Gamma']);
      expect(lines.map((l) => l.isBest), [true, false, false]);
      expect(lines[1].matches, 2);
      expect(lines[1].top.title, 'Dune: Part Two');
    });

    test('marks nothing when no source has the exact title on top', () {
      final lines = WhereItPlaysLine.from([
        _result('Alpha', ['Dune: Part Two']),
      ], 'Dune');
      expect(lines.single.isBest, isFalse);
    });

    test('leaves out the sources that found nothing', () {
      final lines = WhereItPlaysLine.from([
        _result('Alpha', const []),
        _result('Beta', ['Dune']),
      ], 'Dune');
      expect(lines.map((l) => l.providerName), ['Beta']);
    });
  });

  group('DetailsDesktopEpisodeColumn.matching', () {
    final episodes = [
      _ep(1, 'The Beginning'),
      _ep(2, 'Episode 2'),
      _ep(12, 'Into the Storm'),
    ];

    test('finds an episode by its number, whatever it is called', () {
      expect(
        DetailsDesktopEpisodeColumn.matching(episodes, '12').map((e) => e.episode),
        [12],
      );
    });

    test('finds episodes by a part of their name, any case', () {
      expect(
        DetailsDesktopEpisodeColumn.matching(episodes, 'the ')
            .map((e) => e.episode),
        [1, 12],
      );
    });

    test('a blank query finds them all', () {
      expect(DetailsDesktopEpisodeColumn.matching(episodes, '  '), episodes);
    });
  });

  testWidgets('the panel lists the sources with their count and BEST', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          providerSearchProvider('Dune').overrideWith(
            (ref) => Stream.value(
              SearchAggregateState(
                results: [
                  _result('Alpha', ['Dune: Part Two']),
                  _result('Beta', ['Dune']),
                ],
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(width: 380, child: WhereItPlaysPanel(query: 'Dune')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Where it plays'), findsOneWidget);
    expect(find.text('2 sources'), findsOneWidget);
    expect(find.text('BEST'), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text('1 match'), findsNWidgets(2));
    // BEST sits on Beta's line, which is moved to the top.
    expect(
      tester.getTopLeft(find.text('Beta')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha')).dy),
    );
  });

  testWidgets('the panel stays hidden while no source found anything', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          providerSearchProvider('Dune').overrideWith(
            (ref) => Stream.value(
              SearchAggregateState(
                results: [_result('Alpha', const [])],
              ),
            ),
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: WhereItPlaysPanel(query: 'Dune')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Where it plays'), findsNothing);
  });
}
