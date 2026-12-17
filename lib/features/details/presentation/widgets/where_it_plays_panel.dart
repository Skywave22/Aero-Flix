import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:skystream/core/domain/entity/multimedia_item.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';

import '../../../../shared/widgets/cards_wrapper.dart';
import '../../../../shared/widgets/loading_indicator.dart';
import '../../../search/presentation/search_provider.dart';
import '../../../search/presentation/search_sources.dart';
import '../../../search/presentation/widgets/search_source_tag.dart';
import 'provider_search_section.dart';

/// One source's line in [WhereItPlaysPanel]: who found the title, how many
/// results they gave, and the one a tap opens.
@immutable
class WhereItPlaysLine {
  const WhereItPlaysLine({
    required this.providerName,
    required this.kind,
    required this.top,
    required this.matches,
    required this.isBest,
  });

  final String providerName;
  final SearchSourceKind kind;

  /// The source's first result - the one its own ranking put on top.
  final MultimediaItem top;
  final int matches;

  /// The first source whose top result carries this exact title.
  final bool isBest;

  /// The sources in [results] that found anything, the best one first and
  /// the rest in the order they answered.
  ///
  /// "Best" is the one claim this panel can make honestly from a search
  /// answer: that a source's own top result is this title, word for word.
  /// Quality, size and seeders are not in a search result, so the panel does
  /// not pretend to know them; when no source matches exactly, no line is
  /// marked.
  static List<WhereItPlaysLine> from(
    List<ProviderSearchResult> results,
    String query,
  ) {
    final wanted = _normalise(query);
    var bestTaken = false;
    final lines = <WhereItPlaysLine>[];
    for (final r in results) {
      if (r.results.isEmpty) continue;
      final top = r.results.first;
      final exact =
          !bestTaken && wanted.isNotEmpty && _normalise(top.title) == wanted;
      if (exact) bestTaken = true;
      lines.add(
        WhereItPlaysLine(
          providerName: r.providerName,
          kind: r.kind,
          top: top,
          matches: r.results.length,
          isBest: exact,
        ),
      );
    }
    final best = lines.indexWhere((l) => l.isBest);
    if (best > 0) lines.insert(0, lines.removeAt(best));
    return lines;
  }

  /// Case, punctuation and spacing are not what makes two titles different.
  static String _normalise(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();
}

/// "Where it plays": the sources that found this title, each a line with a
/// lettered disc, its name, how many results it gave and its system's tag,
/// the exact match marked BEST. A tap opens that source's top result.
///
/// It reads the same [providerSearchProvider] stream as the rail of results
/// beside it, so it costs no second search. It stays out of the way until a
/// source has answered, and stays hidden when none found anything - the rail
/// already says so.
class WhereItPlaysPanel extends ConsumerWidget {
  const WhereItPlaysPanel({
    super.key,
    required this.query,
    this.parentMediaType,
    this.tmdbId,
    this.imdbId,
    this.maxLines = 5,
  });

  final String query;
  final String? parentMediaType;
  final int? tmdbId;
  final String? imdbId;

  /// Lines shown; the count in the heading still says how many found it.
  final int maxLines;

  /// The lettered discs, in turn: mint, violet, sky.
  static const List<List<Color>> discGradients = [
    [Color(0xFF6EE7B7), Color(0xFF14B8A6)],
    [Color(0xFFC4B5FD), Color(0xFF8B5CF6)],
    [Color(0xFF7DD3FC), Color(0xFF0EA5E9)],
  ];

  /// Dark ink for text on the bright discs and the BEST badge.
  static const Color ink = Color(0xFF02130C);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.isEmpty) return const SizedBox.shrink();
    final state = ref.watch(providerSearchProvider(query)).asData?.value;
    if (state == null) return const SizedBox.shrink();
    final lines = WhereItPlaysLine.from(state.results, query);
    if (lines.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final shown = lines.take(maxLines).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surfaceContainer.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.wherePlays,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (state.isLoading) ...[
                  const AppLoadingIndicator(
                    constraints: BoxConstraints.tightFor(width: 14, height: 14),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  l10n.wherePlaysSourceCount(lines.length),
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            _WhereItPlaysRow(
              line: shown[i],
              gradient: discGradients[i % discGradients.length],
              onTap: () => ProviderSearchSection.openResult(
                context,
                shown[i].top,
                providerName: shown[i].providerName,
                parentMediaType: parentMediaType,
                tmdbId: tmdbId,
                imdbId: imdbId,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WhereItPlaysRow extends StatelessWidget {
  const _WhereItPlaysRow({
    required this.line,
    required this.gradient,
    required this.onTap,
  });

  final WhereItPlaysLine line;
  final List<Color> gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final name = line.providerName.trim();
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return CardsWrapper(
      onTap: onTap,
      scaleFactor: 1.01,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: line.isBest
              ? cs.primary.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: line.isBest
                ? cs.primary.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                ),
              ),
              child: Text(
                letter,
                style: const TextStyle(
                  color: WhereItPlaysPanel.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.wherePlaysMatchCount(line.matches),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: cs.onSurfaceVariant,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (line.isBest) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(colors: gradient),
                ),
                child: Text(
                  l10n.wherePlaysBest,
                  style: const TextStyle(
                    color: WhereItPlaysPanel.ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 5),
            ],
            SearchSourceTag(line.kind),
          ],
        ),
      ),
    );
  }
}
