import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aeroflix/core/utils/layout_constants.dart';
import 'package:aeroflix/core/extensions/extension_manager.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';
import 'package:aeroflix/features/home/presentation/delegates/home_search_delegate.dart';
import 'package:aeroflix/features/home/presentation/home_provider.dart';
import 'package:aeroflix/shared/widgets/aero_controls.dart';

import 'dart:async';

/// Home's header on a tablet, desktop or television: the source being browsed
/// first, as the page's title, then search and refresh as round buttons.
///
/// It floats over the hero rather than stacking above it, so the artwork runs
/// to the top of the window; [HomeScreen] gives it a background as the page
/// scrolls under it.
class DashboardHeaderBar extends ConsumerWidget {
  final FocusNode searchFocusNode;
  final VoidCallback onShowProviderSelector;

  const DashboardHeaderBar({
    super.key,
    required this.searchFocusNode,
    required this.onShowProviderSelector,
  });

  /// The size of the pill and of each round button.
  static const double controlSize = 48;

  /// The header's whole height: the controls and the space above and below.
  static const double extent = controlSize + 12 + 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final activeProvider = ref.watch(activeProviderProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LayoutConstants.dashboardContentPadding,
        12,
        LayoutConstants.dashboardContentPadding,
        10,
      ),
      child: Row(
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: SourcePill(
                caption: l10n.sourceCaption,
                name: activeProvider?.name ?? l10n.none,
                height: controlSize,
                onTap: onShowProviderSelector,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SurfaceCircleButton(
            icon: Icons.search_rounded,
            size: controlSize,
            focusNode: searchFocusNode,
            tooltip: l10n.search,
            onTap: () => unawaited(showHomeSearch(context)),
          ),
          const SizedBox(width: 12),
          SurfaceCircleButton(
            icon: Icons.refresh_rounded,
            size: controlSize,
            tooltip: l10n.refresh,
            onTap: () => ref.read(homeDataProvider.notifier).fetch(),
          ),
        ],
      ),
    );
  }
}
