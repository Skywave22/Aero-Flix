import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';

/// The phone's navigation: a bar docked to the bottom edge.
///
/// The selected tab opens into a labelled pill tinted with the accent; the
/// other four are icons, which keeps five destinations at a thumb's reach on
/// a 360 dp screen without truncating a label. The bar runs under the system
/// gesture area rather than floating above it, so nothing scrolls past
/// beneath it at the very bottom of the screen.
class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final void Function(int) onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// The bar's own height, above the system gesture inset it also covers.
  static const double height = 68;

  /// The share of the row the selected tab takes, within these bounds.
  static const double _selectedShare = 0.36;
  static const double _selectedMinWidth = 112;
  static const double _selectedMaxWidth = 156;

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

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            // Nearly opaque: over the brightest poster the unselected icons
            // still clear 3:1 (WCAG 1.4.11); the blur is for the edge.
            color: colorScheme.surface.withValues(alpha: 0.9),
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset),
            child: SizedBox(
              height: height,
              child: Material(
                type: MaterialType.transparency,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final selectedWidth = (width * _selectedShare).clamp(
                      _selectedMinWidth,
                      _selectedMaxWidth,
                    );
                    final otherWidth =
                        (width - selectedWidth) / (destinations.length - 1);
                    return Row(
                      children: [
                        for (final (i, d) in destinations.indexed)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            width: i == currentIndex
                                ? selectedWidth
                                : otherWidth,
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
                    );
                  },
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

  /// Padding, icon, gap and the first few letters of the label.
  static const double _labelMinWidth = 14 + 24 + 8 + 24 + 14;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = widget.isSelected;
    final foreground = selected
        ? colorScheme.primary
        : colorScheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.destination.label,
      child: Tooltip(
        message: widget.destination.label,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: selected
                  ? colorScheme.primary.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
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
              borderRadius: BorderRadius.circular(24),
              focusColor: Colors.transparent,
              hoverColor: colorScheme.primary.withValues(alpha: 0.08),
              splashFactory: NoSplash.splashFactory,
              onFocusChange: (focused) => setState(() => _isFocused = focused),
              onTap: widget.onTap,
              // The label joins the icon only once the cell has grown wide
              // enough to hold both, so a tab opening or closing never lays
              // out narrower than its contents.
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final icon = Icon(
                    selected
                        ? widget.destination.selectedIcon
                        : widget.destination.icon,
                    color: foreground,
                    size: 24,
                  );
                  if (!selected || constraints.maxWidth < _labelMinWidth) {
                    return Center(child: icon);
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        icon,
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.destination.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.fade,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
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
