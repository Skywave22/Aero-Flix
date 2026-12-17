import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';

/// The phone's navigation: a pill floating above the bottom edge.
///
/// Five icons at a thumb's reach, the current page a solid accent disc. The
/// labels are the tabs' tooltips and their names to a screen reader; on a
/// 360 dp screen five labels would only ever be truncated. The page scrolls
/// on under the pill and shows around it, which is what makes it float.
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// The pill's own height.
  static const double barHeight = 64;

  /// The clear space between the pill and the system gesture inset.
  static const double bottomGap = 12;

  /// What the bar takes from the page above the system gesture inset: the
  /// shell pads its content by this so the last row clears the pill.
  static const double height = barHeight + bottomGap;

  /// The pill stops growing here, so a phone in landscape or a narrow desktop
  /// window keeps the icons together rather than spread edge to edge.
  static const double _maxWidth = 440;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;
    final destinations = <_BottomNavDestination>[
      _BottomNavDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: localizations.home,
      ),
      _BottomNavDestination(
        icon: Icons.search_rounded,
        selectedIcon: Icons.search_rounded,
        label: localizations.search,
      ),
      _BottomNavDestination(
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore,
        label: localizations.explore,
      ),
      _BottomNavDestination(
        icon: Icons.bookmark_border_rounded,
        selectedIcon: Icons.bookmark_rounded,
        label: localizations.library,
      ),
      _BottomNavDestination(
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        label: localizations.settings,
      ),
    ];

    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final shape = BorderRadius.circular(barHeight / 2);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + bottomGap),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: DecoratedBox(
            // The shadow outside the clip, so it lifts the pill off the page.
            decoration: BoxDecoration(
              borderRadius: shape,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: shape,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    // Nearly opaque: over the brightest poster the unselected
                    // icons still clear 3:1 (WCAG 1.4.11); the blur is for
                    // the edge.
                    color: colorScheme.surfaceContainerLow.withValues(
                      alpha: 0.92,
                    ),
                    borderRadius: shape,
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: SizedBox(
                    height: barHeight,
                    child: Material(
                      type: MaterialType.transparency,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            for (final (i, d) in destinations.indexed)
                              Expanded(
                                child: _NavTabCell(
                                  destination: d,
                                  isSelected: i == currentIndex,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    onTap(i);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabCell extends StatefulWidget {
  final _BottomNavDestination destination;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabCell({
    required this.destination,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NavTabCell> createState() => _NavTabCellState();
}

class _NavTabCellState extends State<_NavTabCell> {
  bool _isFocused = false;

  /// The disc: the pill's height less a 4 dp margin top and bottom.
  static const double _size = 52;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final selected = widget.isSelected;
    final foreground = selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.destination.label,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.destination.label,
        excludeFromSemantics: true,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: selected ? colorScheme.primary : Colors.transparent,
              shape: BoxShape.circle,
              boxShadow: selected && isDark
                  ? [
                      BoxShadow(
                        color: colorScheme.primary.withValues(alpha: 0.3),
                        blurRadius: 16,
                      ),
                    ]
                  : null,
              // The ring, and not a colour: the selected tab is already in
              // the accent, so focus there would otherwise show nothing at
              // all. A neutral ring, and none of it on a phone being tapped.
              border: AppFocus.border(
                context,
                focused: showFocusIndicator(context, _isFocused),
              ),
            ),
            // The ink's own focus, so a tab is one stop for the keyboard.
            child: InkWell(
              customBorder: const CircleBorder(),
              focusColor: Colors.transparent,
              hoverColor: colorScheme.onSurface.withValues(alpha: 0.08),
              splashFactory: NoSplash.splashFactory,
              onFocusChange: (focused) => setState(() => _isFocused = focused),
              onTap: widget.onTap,
              child: Center(
                child: Icon(
                  selected
                      ? widget.destination.selectedIcon
                      : widget.destination.icon,
                  color: foreground,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _BottomNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}
