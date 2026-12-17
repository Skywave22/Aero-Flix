import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';

/// Global provider to track whether the D-pad/keyboard navigation mode is active.
/// This keeps a mouse hovering the rail from fighting a remote steering focus
/// through it, especially during focus resets or Alt+Tab.
class DpadActiveNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool val) => state = val;
}

final isDpadActiveProvider = NotifierProvider<DpadActiveNotifier, bool>(
  DpadActiveNotifier.new,
);

/// Number of destinations rendered by [AppSidebar].
const int kSidebarDestinationCount = 5;

/// The rail itself, for tests asking whether it is open.
@visibleForTesting
const Key kSidebarRailKey = Key('sidebar-rail');

/// The navigation of a tablet, desktop or television layout: a floating pill
/// on the left edge, icons only at rest, the current page a solid accent disc
/// that fills the rail's width.
///
/// It opens to show labels while a mouse is over it, or while a remote or
/// keyboard is steering focus through it - never because a finger tapped an
/// item. Open, it lays over the page rather than pushing it aside, so the
/// content never reflows under the viewer. The selected destination wears the
/// accent; focus is the app's neutral ring, so the two never look alike.
class AppSidebar extends ConsumerStatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onItemTapped;
  final List<FocusNode> focusNodes;

  const AppSidebar({
    super.key,
    required this.currentIndex,
    required this.onItemTapped,
    required this.focusNodes,
  });

  /// The rail's width at rest and open.
  static const double collapsedWidth = 72;
  static const double expandedWidth = 216;

  @override
  ConsumerState<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends ConsumerState<AppSidebar> {
  bool _hovering = false;
  int? _focusedIndex;

  @override
  void initState() {
    super.initState();
    for (final node in widget.focusNodes) {
      node.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    for (final node in widget.focusNodes) {
      node.removeListener(_onFocusChanged);
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(AppSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNodes != widget.focusNodes) {
      for (final node in oldWidget.focusNodes) {
        node.removeListener(_onFocusChanged);
      }
      for (final node in widget.focusNodes) {
        node.addListener(_onFocusChanged);
      }
    }
  }

  void _onFocusChanged() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      int? currentFocused;
      for (int i = 0; i < widget.focusNodes.length; i++) {
        if (widget.focusNodes[i].hasFocus) {
          currentFocused = i;
          break;
        }
      }
      if (_focusedIndex != currentFocused) {
        setState(() {
          _focusedIndex = currentFocused;
          // If focus changed, no mouse is hovering and focus is being shown
          // (the last input was a key, or this is a television), we are in
          // D-pad mode. A tap moves focus too, and a finger never hovers:
          // without the last check every tap on a touch screen looked like
          // a remote, and the rail opened under the finger.
          if (currentFocused != null && !_hovering && FocusVisibility.visible) {
            ref
                .read<DpadActiveNotifier>(isDpadActiveProvider.notifier)
                .set(true);
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final isDpadMode = ref.watch<bool>(isDpadActiveProvider);

    final destinations = [
      (Icons.home_outlined, Icons.home_rounded, l10n.home),
      (Icons.search_rounded, Icons.search_rounded, l10n.search),
      (Icons.explore_outlined, Icons.explore, l10n.explore),
      (Icons.bookmark_border_rounded, Icons.bookmark_rounded, l10n.library),
      (Icons.settings_outlined, Icons.settings, l10n.settings),
    ];
    assert(
      destinations.length == kSidebarDestinationCount,
      'kSidebarDestinationCount must match the destinations list length',
    );
    assert(
      widget.focusNodes.length == destinations.length,
      'Sidebar focusNodes count must match destinations count',
    );

    final open = _hovering || (_focusedIndex != null && isDpadMode);

    final rail = MouseRegion(
      onEnter: (_) {
        setState(() => _hovering = true);
        if (ref.read<bool>(isDpadActiveProvider)) {
          ref.read<DpadActiveNotifier>(isDpadActiveProvider.notifier).set(false);
        }
      },
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        key: kSidebarRailKey,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: open ? AppSidebar.expandedWidth : AppSidebar.collapsedWidth,
        // 7 + a 1 px border on each side leaves the 56 an item needs.
        padding: const EdgeInsets.all(7),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: colorScheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: open ? 0.5 : 0.3),
              blurRadius: open ? 32 : 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, (outlinedIcon, filledIcon, label))
                in destinations.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              _SidebarItem(
                focusNode: widget.focusNodes[i],
                icon: widget.currentIndex == i ? filledIcon : outlinedIcon,
                label: label,
                isSelected: widget.currentIndex == i,
                showLabel: open,
                onTap: () => widget.onItemTapped(i),
                index: i,
                focusNodes: widget.focusNodes,
              ),
            ],
          ],
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [rail]),
      ),
    );
  }
}

class _SidebarItem extends ConsumerStatefulWidget {
  final FocusNode focusNode;
  final IconData icon;
  final String label;
  final bool isSelected;
  final bool showLabel;
  final VoidCallback onTap;
  final int index;
  final List<FocusNode> focusNodes;

  const _SidebarItem({
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.showLabel,
    required this.onTap,
    required this.index,
    required this.focusNodes,
  });

  @override
  ConsumerState<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends ConsumerState<_SidebarItem> {
  bool _isFocused = false;
  bool _isHovered = false;

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final selected = widget.isSelected;
    final showFocus = showFocusIndicator(context, _isFocused);

    final foreground = selected
        ? colorScheme.onPrimary
        : (showFocus || _isHovered
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant);

    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _isFocused = focused),
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          ref.read<DpadActiveNotifier>(isDpadActiveProvider.notifier).set(true);
          if (event.logicalKey == LogicalKeyboardKey.select ||
              event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space) {
            if (event is KeyDownEvent) {
              widget.onTap();
            }
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            if (widget.index < widget.focusNodes.length - 1) {
              widget.focusNodes[widget.index + 1].requestFocus();
              return KeyEventResult.handled;
            }
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            if (widget.index > 0) {
              widget.focusNodes[widget.index - 1].requestFocus();
              return KeyEventResult.handled;
            }
          }
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        button: true,
        selected: selected,
        label: widget.label,
        child: MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              widget.focusNode.requestFocus();
              widget.onTap();
            },
            child: AnimatedContainer(
              duration: AppFocus.duration,
              height: _size,
              decoration: BoxDecoration(
                // The accent, flat: one solid disc is the page you are on.
                color: selected
                    ? colorScheme.primary
                    : (showFocus || _isHovered
                          ? colorScheme.onSurface.withValues(alpha: 0.1)
                          : Colors.transparent),
                borderRadius: BorderRadius.circular(_size / 2),
                // A soft glow of the accent on the dark theme, so the disc
                // reads as lit rather than painted on.
                boxShadow: selected && isDark
                    ? [
                        BoxShadow(
                          color: colorScheme.primary.withValues(alpha: 0.32),
                          blurRadius: 18,
                        ),
                      ]
                    : null,
              ),
              // The ring in front, inside the shape: the rail clips its edge,
              // and a border in the decoration would pad the icon off-centre.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_size / 2),
                border: AppFocus.border(context, focused: showFocus),
              ),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: _size,
                    child: Icon(widget.icon, color: foreground, size: 24),
                  ),
                  Expanded(
                    child: AnimatedOpacity(
                      opacity: widget.showLabel ? 1 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          color: foreground,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
