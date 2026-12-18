import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';

/// One place in the app's navigation, shared by the phone's bar and the
/// rail of a tablet, desktop or television so the two can never disagree on
/// what the app's places are or the order they come in.
///
/// [branch] is the shell branch the destination opens (the router's order:
/// Home 0, Search 1, Explore 2, Library 3, Settings 4). The order of
/// [appDestinations] is the order the viewer sees, which is not the same:
/// finding things comes before keeping them, as in StreamLah and Google TV -
/// Home, Explore, Search, Library - with Settings last.
class AppDestination {
  final int branch;
  final IconData icon;
  final IconData selectedIcon;
  final String Function(AppLocalizations l10n) label;

  const AppDestination({
    required this.branch,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

/// The app's places in the order the viewer sees them.
final List<AppDestination> appDestinations = [
  AppDestination(
    branch: 0,
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    label: (l10n) => l10n.home,
  ),
  AppDestination(
    branch: 2,
    icon: Icons.explore_outlined,
    selectedIcon: Icons.explore,
    label: (l10n) => l10n.explore,
  ),
  AppDestination(
    branch: 1,
    icon: Icons.search_rounded,
    selectedIcon: Icons.saved_search_rounded,
    label: (l10n) => l10n.search,
  ),
  AppDestination(
    branch: 3,
    icon: Icons.video_library_outlined,
    selectedIcon: Icons.video_library_rounded,
    label: (l10n) => l10n.library,
  ),
  AppDestination(
    branch: 4,
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    label: (l10n) => l10n.settings,
  ),
];

/// The phone's navigation: a Material 3 navigation bar on a rounded tonal
/// card floating just above the bottom edge.
///
/// Every destination is an icon over its name. The current one wears
/// Material 3's pill indicator in the accent, its icon filled and its name in
/// the accent too, so the page you are on is read from across the room and
/// not from the icon alone. The page scrolls on under the bar and shows
/// around it, which is what makes it float.
class CustomBottomNavBar extends StatelessWidget {
  /// The shell branch on screen (see [AppDestination.branch]).
  final int currentIndex;

  /// Called with the branch of the destination that was tapped.
  final void Function(int) onTap;

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  /// The bar's own height.
  static const double barHeight = 72;

  /// The clear space between the bar and the system gesture inset.
  static const double bottomGap = 10;

  /// What the bar takes from the page above the system gesture inset: the
  /// shell pads its content by this so the last row clears the bar.
  static const double height = barHeight + bottomGap;

  /// The bar stops growing here, so a phone in landscape or a narrow desktop
  /// window keeps the destinations together rather than spread edge to edge.
  static const double _maxWidth = 520;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final shape = BorderRadius.circular(28);

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + bottomGap),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Opaque: Material 3's bar is a surface, not a pane of glass,
              // and over the brightest poster the names still read.
              color: colorScheme.surfaceContainer,
              borderRadius: shape,
              border: Border.all(color: colorScheme.outlineVariant),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: SizedBox(
              height: barHeight,
              child: Material(
                type: MaterialType.transparency,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: [
                      for (final d in appDestinations)
                        Expanded(
                          child: _NavTabCell(
                            icon: d.icon,
                            selectedIcon: d.selectedIcon,
                            label: d.label(l10n),
                            isSelected: d.branch == currentIndex,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onTap(d.branch);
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
    );
  }
}

class _NavTabCell extends StatefulWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabCell({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NavTabCell> createState() => _NavTabCellState();
}

class _NavTabCellState extends State<_NavTabCell> {
  bool _isFocused = false;

  /// Material 3's active indicator: a 56 x 32 pill around the icon.
  static const double _pillWidth = 56;
  static const double _pillHeight = 32;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = widget.isSelected;
    final showFocus = showFocusIndicator(context, _isFocused);

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        focusColor: Colors.transparent,
        hoverColor: colorScheme.onSurface.withValues(alpha: 0.06),
        splashFactory: NoSplash.splashFactory,
        onFocusChange: (focused) => setState(() => _isFocused = focused),
        onTap: widget.onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              width: selected ? _pillWidth : _pillHeight + 8,
              height: _pillHeight,
              decoration: BoxDecoration(
                color: selected ? colorScheme.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(_pillHeight / 2),
                // The ring, and not a colour: the selected tab is already in
                // the accent, so focus there would otherwise show nothing at
                // all. A neutral ring, and none of it on a phone being tapped.
                border: AppFocus.border(context, focused: showFocus),
              ),
              child: Icon(
                selected ? widget.selectedIcon : widget.icon,
                color: selected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurfaceVariant,
                size: 22,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  letterSpacing: 0.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
