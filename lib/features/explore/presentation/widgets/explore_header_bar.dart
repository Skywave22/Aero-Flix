import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aeroflix/core/utils/layout_constants.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';
import 'package:aeroflix/features/explore/presentation/delegates/explore_search_delegate.dart';
import 'package:aeroflix/features/explore/presentation/widgets/unified_filter_dialog.dart';
import 'package:aeroflix/features/explore/data/explore_filter_provider.dart';
import 'package:aeroflix/features/explore/data/explore_mode_provider.dart';
import 'package:aeroflix/features/explore/presentation/widgets/hover_border_gradient.dart'
    show AnimeLogoPainter;
import 'package:aeroflix/shared/widgets/aero_controls.dart';
import 'package:aeroflix/features/explore/presentation/widgets/explore_mode_selector_dialog.dart';

import 'dart:async';

import '../../../../core/router/app_router.dart';

/// The Explore header on desktops, tablets and televisions. It floats over
/// the hero, the way Home's does: what the page browses, the filters as a row
/// of chips - each opening the filter dialog on its own tab - and search.
class ExploreHeaderBar extends ConsumerWidget {
  final FocusNode searchFocusNode;

  const ExploreHeaderBar({super.key, required this.searchFocusNode});

  /// Home's control size, so the two headers line up across a tab switch.
  static const double controlSize = 48;

  /// The header's whole height: the controls and the space above and below.
  static const double extent = controlSize + 12 + 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final mode = ref.watch(exploreModeProvider);
    final filters = ref.watch(exploreFilterProvider);
    final isStremio = mode == ExploreModeType.stremio;

    void openFilters(int tab) => unawaited(
      showDialog<void>(
        context: context,
        builder: (context) => UnifiedFilterDialog(initialTab: tab),
      ),
    );

    final rating = filters.minRating;
    final chips = isStremio
        ? [
            AeroChip(
              label: l10n.addonSettings,
              icon: Icons.dashboard_customize_rounded,
              selected: false,
              height: 40,
              onTap: () => const AddonsRoute().go(context),
            ),
          ]
        : [
            AeroChip(
              label: filters.selectedGenre?.name ?? l10n.filterGenre,
              selected: filters.selectedGenre != null,
              height: 40,
              onTap: () => openFilters(UnifiedFilterDialog.genreTab),
            ),
            AeroChip(
              label: filters.selectedYear?.toString() ?? l10n.filterYear,
              selected: filters.selectedYear != null,
              height: 40,
              onTap: () => openFilters(UnifiedFilterDialog.yearTab),
            ),
            AeroChip(
              label: rating == null
                  ? l10n.filterRating
                  : l10n.filterRatingAtLeast(
                      rating == rating.roundToDouble()
                          ? rating.toStringAsFixed(0)
                          : rating.toStringAsFixed(1),
                    ),
              icon: Icons.star_rounded,
              selected: rating != null,
              height: 40,
              onTap: () => openFilters(UnifiedFilterDialog.ratingTab),
            ),
            AeroChip(
              label: l10n.language,
              icon: Icons.translate_rounded,
              selected: false,
              height: 40,
              onTap: () => openFilters(UnifiedFilterDialog.languageTab),
            ),
          ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LayoutConstants.dashboardContentPadding,
        12,
        LayoutConstants.dashboardContentPadding,
        10,
      ),
      child: SizedBox(
        height: controlSize,
        child: Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: const ExploreModePill(height: controlSize),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, chip) in chips.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      chip,
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            SurfaceCircleButton(
              icon: Icons.search_rounded,
              size: controlSize,
              focusNode: searchFocusNode,
              tooltip: l10n.search,
              onTap: () => unawaited(showExploreSearch(context)),
            ),
          ],
        ),
      ),
    );
  }
}

/// What Explore browses - movies, anime or Stremio add-ons - in the same pill
/// Home names its source with. Tapping it picks another.
class ExploreModePill extends ConsumerWidget {
  const ExploreModePill({super.key, this.height = 40});

  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final mode = ref.watch(exploreModeProvider);
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final (Widget glyph, String label) = switch (mode) {
      ExploreModeType.movies => (
        Icon(Icons.movie_outlined, size: 17, color: onPrimary),
        l10n.exploreMovies,
      ),
      ExploreModeType.anime => (
        SizedBox(
          width: 15,
          height: 15,
          child: CustomPaint(painter: AnimeLogoPainter(color: onPrimary)),
        ),
        l10n.exploreAnime,
      ),
      ExploreModeType.stremio => (
        Icon(Icons.extension_outlined, size: 17, color: onPrimary),
        l10n.stremioAddons,
      ),
    };
    return SourcePill(
      name: label,
      leading: glyph,
      height: height,
      onTap: () => showExploreModeSelectorDialog(context, ref),
    );
  }
}
