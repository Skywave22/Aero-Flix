import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skystream/core/utils/layout_constants.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';
import 'package:skystream/shared/widgets/cards_wrapper.dart';
import 'package:skystream/features/explore/presentation/delegates/explore_search_delegate.dart';
import 'package:skystream/features/explore/presentation/widgets/unified_filter_dialog.dart';
import 'package:skystream/features/explore/data/explore_filter_provider.dart';
import 'package:skystream/features/explore/data/explore_mode_provider.dart';
import 'package:skystream/features/explore/presentation/widgets/hover_border_gradient.dart'
    show AnimeLogoPainter;
import 'package:skystream/shared/widgets/aero_controls.dart';
import 'package:skystream/features/explore/presentation/widgets/explore_mode_selector_dialog.dart';

import 'dart:async';

import '../../../../core/router/app_router.dart';

/// A custom header bar for the explore screen in widescreen/desktop layout.
///
/// Contains: carousel prev/next arrows, the mode pill, capsule search and the
/// filter button - the same pieces, in the same order, as Home's header.
class ExploreHeaderBar extends ConsumerWidget {
  final FocusNode searchFocusNode;

  /// Called when the user taps the left arrow (carousel previous).
  final VoidCallback? onPrevious;

  /// Called when the user taps the right arrow (carousel next).
  final VoidCallback? onNext;

  const ExploreHeaderBar({
    super.key,
    required this.searchFocusNode,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    final hasCarousel = onPrevious != null && onNext != null;

    return Container(
      height: LayoutConstants.dashboardHeaderHeight,
      padding: const EdgeInsets.symmetric(
        horizontal: LayoutConstants.dashboardContentPadding,
      ),
      child: Row(
        children: [
          // Carousel prev / next arrows
          SurfaceCircleButton(
            icon: Icons.chevron_left_rounded,
            size: 36,
            enabled: hasCarousel,
            onTap: () => onPrevious?.call(),
          ),
          const SizedBox(width: 6),
          SurfaceCircleButton(
            icon: Icons.chevron_right_rounded,
            size: 36,
            enabled: hasCarousel,
            onTap: () => onNext?.call(),
          ),

          const SizedBox(width: 16),

          // What this page browses - the same pill Home names its source with.
          Consumer(
            builder: (context, ref, _) {
              final mode = ref.watch(exploreModeProvider);
              final onPrimary = theme.colorScheme.onPrimary;
              final (Widget glyph, String label) = switch (mode) {
                ExploreModeType.movies => (
                  Icon(Icons.movie_outlined, size: 17, color: onPrimary),
                  l10n.exploreMovies,
                ),
                ExploreModeType.anime => (
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CustomPaint(
                      painter: AnimeLogoPainter(color: onPrimary),
                    ),
                  ),
                  l10n.exploreAnime,
                ),
                ExploreModeType.stremio => (
                  Icon(
                    Icons.extension_outlined,
                    size: 17,
                    color: onPrimary,
                  ),
                  l10n.stremioAddons,
                ),
              };
              return SourcePill(
                name: label,
                leading: glyph,
                onTap: () => showExploreModeSelectorDialog(context, ref),
              );
            },
          ),

          const SizedBox(width: 16),

          // Capsule search bar
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: CardsWrapper(
                scaleFactor: 1.01,
                focusNode: searchFocusNode,
                onTap: () => unawaited(showExploreSearch(context)),
                borderRadius: BorderRadius.circular(LayoutConstants.radiusPill),
                child: Container(
                  height: 40,
                  constraints: const BoxConstraints(maxWidth: 460),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHigh.withValues(
                      alpha: 0.85,
                    ),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(
                      LayoutConstants.radiusPill,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.search_rounded,
                        size: 19,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${l10n.search}...',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(width: 16),
          // Filter / Stremio Add-on Settings chip
          Consumer(
            builder: (context, ref, _) {
              final mode = ref.watch(exploreModeProvider);
              final isStremio = mode == ExploreModeType.stremio;
              final filters = ref.watch(exploreFilterProvider);
              final hasActiveFilter =
                  filters.selectedGenre != null ||
                  filters.selectedYear != null ||
                  filters.minRating != null;

              return SurfaceCircleButton(
                icon: isStremio
                    ? Icons.dashboard_customize_rounded
                    : Icons.tune_rounded,
                active: !isStremio && hasActiveFilter,
                tooltip: isStremio ? 'Stremio Settings' : 'Filter',
                onTap: () {
                  if (isStremio) {
                    const AddonsRoute().go(context);
                  } else {
                    unawaited(
                      showDialog<void>(
                        context: context,
                        builder: (context) => const UnifiedFilterDialog(),
                      ),
                    );
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
