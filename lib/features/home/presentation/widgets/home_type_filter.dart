import 'package:flutter/material.dart';

import 'package:aeroflix/core/domain/entity/multimedia_item.dart';
import 'package:aeroflix/core/utils/layout_constants.dart';
import 'package:aeroflix/core/utils/responsive_breakpoints.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

/// The kinds Home can be narrowed to, in the order their chips appear.
const List<MultimediaContentType> kHomeFilterTypes = [
  MultimediaContentType.movie,
  MultimediaContentType.series,
  MultimediaContentType.anime,
  MultimediaContentType.livestream,
];

/// The kinds that actually occur in [sections], in chip order.
List<MultimediaContentType> homeFilterTypesIn(
  Iterable<List<MultimediaItem>> sections,
) {
  final present = <MultimediaContentType>{
    for (final section in sections)
      for (final item in section) item.contentType,
  };
  return [
    for (final type in kHomeFilterTypes)
      if (present.contains(type)) type,
  ];
}

/// "For you" and a chip per kind the source serves. Picking a kind narrows
/// the rows under it; "For you" shows everything again.
///
/// Built only when there are at least two kinds to choose between: one chip
/// that filters to everything is not a choice.
class HomeTypeFilter extends StatelessWidget {
  const HomeTypeFilter({
    super.key,
    required this.types,
    required this.selected,
    required this.onSelected,
  });

  final List<MultimediaContentType> types;
  final MultimediaContentType? selected;
  final ValueChanged<MultimediaContentType?> onSelected;

  static String labelFor(MultimediaContentType type, AppLocalizations l10n) =>
      switch (type) {
        MultimediaContentType.movie => l10n.movies,
        MultimediaContentType.series => l10n.series,
        MultimediaContentType.anime => l10n.anime,
        MultimediaContentType.livestream => l10n.liveTv,
        MultimediaContentType.other => l10n.all,
      };

  static IconData iconFor(MultimediaContentType type) => switch (type) {
    MultimediaContentType.movie => Icons.movie_outlined,
    MultimediaContentType.series => Icons.live_tv_outlined,
    MultimediaContentType.anime => Icons.auto_awesome_outlined,
    MultimediaContentType.livestream => Icons.sensors_rounded,
    MultimediaContentType.other => Icons.apps_rounded,
  };

  @override
  Widget build(BuildContext context) {
    if (types.length < 2) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final inset = context.isTabletOrLarger
        ? LayoutConstants.dashboardContentPadding
        : 16.0;

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: EdgeInsets.symmetric(horizontal: inset),
        children: [
          _FilterPill(
            label: l10n.homeForYou,
            selected: selected == null,
            onTap: () => onSelected(null),
          ),
          for (final type in types) ...[
            const SizedBox(width: 8),
            _FilterPill(
              label: labelFor(type, l10n),
              icon: iconFor(type),
              selected: selected == type,
              onTap: () => onSelected(selected == type ? null : type),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final foreground = selected ? cs.onPrimary : cs.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? cs.primary : cs.surfaceContainerHigh,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? cs.primary : cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          focusColor: cs.onSurface.withValues(alpha: 0.12),
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 20 : 16,
              vertical: 10,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: foreground),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
