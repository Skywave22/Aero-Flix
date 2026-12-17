import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/layout_constants.dart';
import '../../../core/utils/responsive_breakpoints.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'widgets/bookmarks_tab.dart';
import 'widgets/downloads_tab.dart';
import '../../../shared/focus/app_focus.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  /// 0 = Downloads, 1 = Bookmarks. Settings opens the screen on a given tab
  /// now that Library is no longer a navigation destination.
  final int initialTab;

  const LibraryScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTab.clamp(0, 1);
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initial,
    );
    _pageController = PageController(initialPage: initial);

    // Sync TabBar -> PageView
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        _pageController.animateToPage(
          _tabController.index,
          duration: const Duration(milliseconds: 300),
          curve: Curves.ease,
        );
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Widescreen is a size question, so it is asked of the size. A
    // television is 960 dp wide and clears the tablet breakpoint like any
    // other big window; it needs no device clause of its own.
    final isWidescreen = context.isTabletOrLarger;
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final pages = PageView(
      controller: _pageController,
      onPageChanged: (index) {
        _tabController.animateTo(index);
      },
      physics: const BouncingScrollPhysics(),
      children: const [DownloadsTab(), BookmarksTab()],
    );

    final title = Text(
      l10n.library,
      style: (isWidescreen
              ? theme.textTheme.headlineSmall
              : theme.textTheme.headlineMedium)
          ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
    );

    final padding = isWidescreen
        ? LayoutConstants.dashboardContentPadding
        : LayoutConstants.spacingMd;

    // One header for every size: the page's name, then the switch between
    // what is saved and what is downloaded. On a wide window they share a
    // row; on a phone the switch spans the width below the title.
    return Scaffold(
      backgroundColor: isWidescreen ? Colors.transparent : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                padding,
                isWidescreen ? 8 + 12 : 12,
                padding,
                isWidescreen ? 12 : 14,
              ),
              child: isWidescreen
                  ? SizedBox(
                      height: LayoutConstants.dashboardHeaderHeight - 24,
                      child: Row(
                        children: [
                          title,
                          const Spacer(),
                          _buildSegment(context),
                        ],
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title,
                        const SizedBox(height: 14),
                        _buildSegment(context, expand: true),
                      ],
                    ),
            ),
            Expanded(child: pages),
          ],
        ),
      ),
    );
  }

  Widget _buildSegment(BuildContext context, {bool expand = false}) {
    final l10n = AppLocalizations.of(context)!;

    return AnimatedBuilder(
      animation: _tabController,
      builder: (context, _) {
        Widget cell(int index, String label, IconData icon) {
          final chip = _SegmentCell(
            label: label,
            icon: icon,
            selected: _tabController.index == index,
            onTap: () => _tabController.animateTo(index),
          );
          return expand ? Expanded(child: chip) : chip;
        }

        final colorScheme = Theme.of(context).colorScheme;
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(LayoutConstants.radiusPill),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            children: [
              cell(0, l10n.downloads, Icons.download_for_offline_rounded),
              const SizedBox(width: 4),
              cell(1, l10n.bookmarks, Icons.bookmark_rounded),
            ],
          ),
        );
      },
    );
  }
}

/// One half of the Library switch. The selected half is filled with the
/// accent; the other is bare text on the track.
class _SegmentCell extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentCell({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SegmentCell> createState() => _SegmentCellState();
}

class _SegmentCellState extends State<_SegmentCell> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    // Read through [FocusVisibility] rather than [FocusManager] directly: the
    // highlight mode alone does not rebuild this widget when it changes, and
    // it calls a mouse click keyboard navigation.
    final showHighlight = showFocusIndicator(context, _isFocused);
    final foreground = widget.selected
        ? colorScheme.onPrimary
        : colorScheme.onSurfaceVariant;

    return Focus(
      onFocusChange: (f) {
        if (mounted) setState(() => _isFocused = f);
      },
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.select ||
                event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.space)) {
          widget.onTap();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        button: true,
        selected: widget.selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: widget.selected && !isDark ? colorScheme.primary : null,
              gradient: widget.selected && isDark
                  ? AppTheme.accentGradient
                  : null,
              borderRadius: BorderRadius.circular(LayoutConstants.radiusPill),
            ),
            // The ring is painted over the cell, not as its border, so focus
            // never changes the cell's size.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(LayoutConstants.radiusPill),
              border: showHighlight
                  ? AppFocus.border(context, focused: true)
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(widget.icon, size: 17, color: foreground),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: widget.selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: foreground,
                    ),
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
