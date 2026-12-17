import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:skystream/core/utils/layout_constants.dart';
import 'package:skystream/core/extensions/extension_manager.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';
import 'package:skystream/shared/widgets/cards_wrapper.dart';
import 'package:skystream/features/home/presentation/delegates/home_search_delegate.dart';
import 'package:skystream/features/home/presentation/home_provider.dart';
import 'package:skystream/shared/widgets/aero_controls.dart';

import 'dart:async';

/// A custom header bar for the widescreen dashboard layout.
///
/// Contains: carousel prev/next arrows, capsule search, provider chip.
class DashboardHeaderBar extends ConsumerWidget {
  final FocusNode searchFocusNode;
  final VoidCallback onShowProviderSelector;

  /// Called when the user taps the left arrow (carousel previous).
  final VoidCallback? onPrevious;

  /// Called when the user taps the right arrow (carousel next).
  final VoidCallback? onNext;

  const DashboardHeaderBar({
    super.key,
    required this.searchFocusNode,
    required this.onShowProviderSelector,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final activeProvider = ref.watch(activeProviderProvider);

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

          // Capsule search bar
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: CardsWrapper(
                scaleFactor: 1.01,
                focusNode: searchFocusNode,
                onTap: () => unawaited(showHomeSearch(context)),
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

          SurfaceCircleButton(
            icon: Icons.refresh_rounded,
            onTap: () => ref.read(homeDataProvider.notifier).fetch(),
          ),

          const SizedBox(width: 10),

          SourcePill(
            name: activeProvider?.name ?? l10n.none,
            onTap: onShowProviderSelector,
          ),
        ],
      ),
    );
  }
}
