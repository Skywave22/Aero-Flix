import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

import '../focus/app_focus.dart';
import 'app_brand_mark.dart';
import 'custom_bottom_nav.dart' show appDestinations, AppDestination;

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

/// The navigation of a tablet, desktop or television layout.
///
/// Two shapes, one list of places ([appDestinations], shared with the phone's
/// bar):
///
/// * **Labelled** ([labelled] true - a desktop window wide enough for it): a
///   floating tonal pill down the whole left edge, the AeroFlix mark and name
///   at its head, every destination an icon beside its name, Settings at the
///   foot. The current page wears Material 3's pill in the accent. Always
///   open: nothing moves under the pointer.
/// * **Compact** (a tablet, a narrow window, a television): a floating pill
///   on the left edge, icons only at rest. It opens to show labels while a
///   mouse is over it, or while a remote or keyboard is steering focus through
///   it - never because a finger tapped an item. Open, it lays over the page
///   rather than pushing it aside, so the content never reflows.
///
/// Focus is the app's neutral ring in both, so it never looks like the
/// accent of the selected destination.
class AppSidebar extends ConsumerStatefulWidget {
  /// The shell branch on screen (see [AppDestination.branch]).
  final int currentIndex;

  /// Called with the branch of the destination chosen.
  final ValueChanged<int> onItemTapped;

  /// One per destination, indexed by branch.
  final List<FocusNode> focusNodes;

  /// The always-open rail with names, for a wide desktop window.
  final bool labelled;

  const AppSidebar({
    super.key,
    required this.currentIndex,
    required this.onItemTapped,
    required this.focusNodes,
    this.labelled = false,
  });

  /// The compact rail's width at rest and open.
  static const double collapsedWidth = 72;
  static const double expandedWidth = 216;

  /// The labelled rail's width.
  static const double labelledWidth = 188;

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

  /// The destination's item, in the viewer's order at [position].
  Widget _item(
    AppLocalizations l10n,
    int position, {
    required bool showLabel,
    required bool labelled,
  }) {
    final d = appDestinations[position];
    final selected = widget.currentIndex == d.branch;
    return _SidebarItem(
      focusNode: widget.focusNodes[d.branch],
      icon: selected ? d.selectedIcon : d.icon,
      label: d.label(l10n),
      isSelected: selected,
      showLabel: showLabel,
      labelled: labelled,
      onTap: () => widget.onItemTapped(d.branch),
      previous: position > 0
          ? widget.focusNodes[appDestinations[position - 1].branch]
          : null,
      next: position < appDestinations.length - 1
          ? widget.focusNodes[appDestinations[position + 1].branch]
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final isDpadMode = ref.watch<bool>(isDpadActiveProvider);

    assert(
      appDestinations.length == kSidebarDestinationCount,
      'kSidebarDestinationCount must match the destinations list length',
    );
    assert(
      widget.focusNodes.length == appDestinations.length,
      'Sidebar focusNodes count must match destinations count',
    );

    if (widget.labelled) return _buildLabelled(context, l10n, colorScheme);

    final open = _hovering || (_focusedIndex != null && isDpadMode);

    final rail = MouseRegion(
      onEnter: (_) {
        setState(() => _hovering = true);
        if (ref.read<bool>(isDpadActiveProvider)) {
          ref
              .read<DpadActiveNotifier>(isDpadActiveProvider.notifier)
              .set(false);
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
          color: colorScheme.surfaceContainer,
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
            for (var i = 0; i < appDestinations.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _item(l10n, i, showLabel: open, labelled: false),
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

  Widget _buildLabelled(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    final settingsAt = appDestinations.length - 1;
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
        child: Container(
          key: kSidebarRailKey,
          width: AppSidebar.labelledWidth,
          height: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: colorScheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _RailBrand(),
              const SizedBox(height: 26),
              for (var i = 0; i < settingsAt; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _item(l10n, i, showLabel: true, labelled: true),
              ],
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Divider(height: 24, color: colorScheme.outlineVariant),
              ),
              _item(l10n, settingsAt, showLabel: true, labelled: true),
            ],
          ),
        ),
      ),
    );
  }
}

/// The labelled rail's head: the mark and the app's name.
class _RailBrand extends StatelessWidget {
  const _RailBrand();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Row(
        children: [
          const SizedBox(width: 6),
          const AppBrandMark(size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Aero',
                    style: TextStyle(color: colorScheme.onSurface),
                  ),
                  TextSpan(
                    text: 'Flix',
                    style: TextStyle(color: colorScheme.primary),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
        ],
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
  final bool labelled;
  final VoidCallback onTap;

  /// The destinations above and below in the viewer's order, for Up and
  /// Down.
  final FocusNode? previous;
  final FocusNode? next;

  const _SidebarItem({
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.showLabel,
    required this.labelled,
    required this.onTap,
    required this.previous,
    required this.next,
  });

  @override
  ConsumerState<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends ConsumerState<_SidebarItem> {
  bool _isFocused = false;
  bool _isHovered = false;

  static const double _size = 56;

  /// A labelled rail's item: Material 3's pill, icon beside the name.
  static const double _labelledHeight = 48;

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
            final next = widget.next;
            if (next != null) {
              next.requestFocus();
              return KeyEventResult.handled;
            }
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            final previous = widget.previous;
            if (previous != null) {
              previous.requestFocus();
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
              height: widget.labelled ? _labelledHeight : _size,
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
                boxShadow: selected && isDark && !widget.labelled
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
                  SizedBox(
                    width: widget.labelled ? 48 : _size,
                    height: widget.labelled ? _labelledHeight : _size,
                    child: Icon(
                      widget.icon,
                      color: foreground,
                      size: widget.labelled ? 22 : 24,
                    ),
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
