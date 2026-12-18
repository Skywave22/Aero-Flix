import 'package:flutter/material.dart';

import 'cards_wrapper.dart';

/// Small controls shared by the hero, the headers and the details page: the
/// pieces of the Lime night look that are not a theme colour.

/// A round icon button over artwork: a dark glass disc with a hairline edge,
/// so it reads over the brightest backdrop as well as the darkest.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 44,
    this.iconColor,
    this.focusNode,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;

  /// Defaults to white: these sit over artwork, not over the theme surface.
  final Color? iconColor;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final button = CardsWrapper(
      onTap: onTap,
      focusNode: focusNode,
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: 0.42),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, size: size * 0.45, color: iconColor ?? Colors.white),
      ),
    );
    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}

/// A short label over artwork - a genre, a type, the source a title came
/// from. [dot] adds a coloured lead, which marks the source.
class GlassTag extends StatelessWidget {
  const GlassTag(this.label, {super.key, this.dot});

  final String label;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.38),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pill that names the source a screen is browsing and opens the picker:
/// an accent disc, the name, and a chevron that says it opens something.
class SourcePill extends StatelessWidget {
  const SourcePill({
    super.key,
    required this.name,
    required this.onTap,
    this.badge,
    this.focusNode,
    this.leading,
    this.caption,
    this.height = 40,
  });

  /// A quiet word before the name - "Source" - so the pill reads as the
  /// switch it is: "Source  Netflix Mirror ▾".
  final String? caption;

  /// 40 in a phone's app bar; the wide headers use 48.
  final double height;

  final String name;
  final VoidCallback onTap;

  /// Drawn in the accent disc instead of the stacked-layers glyph - the
  /// Explore pill shows the mode it is browsing. Sized 17 and coloured
  /// onPrimary by the caller.
  final Widget? leading;

  /// Shown after the name - the DEBUG marker of a plugin loaded from disk.
  final Widget? badge;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return CardsWrapper(
      onTap: onTap,
      focusNode: focusNode,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        // Material 3's tonal chip: the raised container, no outline.
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: height - 8,
              height: height - 8,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child:
                  leading ??
                  Icon(
                    Icons.layers_rounded,
                    size: 17,
                    color: colorScheme.onPrimary,
                  ),
            ),
            SizedBox(width: height > 40 ? 10 : 8),
            if (caption != null) ...[
              Text(
                caption!,
                maxLines: 1,
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: height > 40 ? 14 : 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: height > 40 ? 15 : 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 6), badge!],
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 20,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// A round icon button on the theme surface - the header's search, refresh
/// and arrows.
class SurfaceCircleButton extends StatelessWidget {
  const SurfaceCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.enabled = true,
    this.focusNode,
    this.tooltip,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool enabled;
  final FocusNode? focusNode;
  final String? tooltip;

  /// Fills the disc with the accent - a filter that is narrowing the page.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final button = CardsWrapper(
      onTap: onTap,
      focusNode: focusNode,
      scaleFactor: 1.01,
      borderRadius: BorderRadius.circular(size / 2),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active
              ? colorScheme.primary
              : colorScheme.surfaceContainerHigh.withValues(alpha: 0.85),
          border: Border.all(
            color: active ? colorScheme.primary : colorScheme.outlineVariant,
          ),
        ),
        child: Icon(
          icon,
          size: size * 0.45,
          color: !enabled
              ? colorScheme.onSurfaceVariant.withValues(alpha: 0.35)
              : active
              ? colorScheme.onPrimary
              : colorScheme.onSurface,
        ),
      ),
    );
    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}

/// One button of a [PillActionGroup].
class PillAction {
  const PillAction({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.focusNode,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final FocusNode? focusNode;

  /// Drawn in the accent: a filter that is on, say.
  final bool active;
}

/// A phone header's actions in one pill - search and refresh side by side on
/// a single surface, so the corner holds one shape rather than a row of discs.
class PillActionGroup extends StatelessWidget {
  const PillActionGroup({super.key, required this.actions});

  final List<PillAction> actions;

  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: _size + 4,
      padding: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final action in actions)
            Tooltip(
              message: action.tooltip,
              child: CardsWrapper(
                onTap: action.onTap,
                focusNode: action.focusNode,
                scaleFactor: 1.01,
                borderRadius: BorderRadius.circular(_size / 2),
                child: SizedBox.square(
                  dimension: _size,
                  child: Icon(
                    action.icon,
                    size: 20,
                    color: action.active
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A collection or season chip: an outlined pill on the surface, filled with
/// the text colour when it is the one selected - the inverse of everything
/// around it, so the current choice reads at a glance from across a room.
class AeroChip extends StatelessWidget {
  const AeroChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.height = 36,
    this.focusNode,
    this.onLongPress,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final double height;
  final FocusNode? focusNode;

  /// A held press, for a chip that has more to offer than selecting it.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = selected
        ? colorScheme.surface
        : colorScheme.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: CardsWrapper(
        onTap: onTap,
        onLongPress: onLongPress,
        focusNode: focusNode,
        scaleFactor: 1.01,
        borderRadius: BorderRadius.circular(height / 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? colorScheme.onSurface
                : colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(
              color: selected
                  ? colorScheme.onSurface
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: foreground),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                maxLines: 1,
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
    );
  }
}

/// Tabs as a switch: a pill track with the current tab filled in the text
/// colour, dark text on it - the inverse of the page, like Library's switch
/// and a selected chip. It is still a [TabBar] inside, so swiping the pages
/// and moving through the tabs with a remote work as before.
///
/// Sized for an [AppBar.bottom] as well as for a column.
class AeroTabBar extends StatelessWidget implements PreferredSizeWidget {
  const AeroTabBar({
    super.key,
    required this.tabs,
    this.controller,
    this.maxWidth = 460,
  });

  final List<Widget> tabs;
  final TabController? controller;
  final double maxWidth;

  static const double _trackHeight = 52;

  @override
  Size get preferredSize => const Size.fromHeight(_trackHeight + 16);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Container(
            height: _trackHeight,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(999),
            ),
            child: TabBar(
              controller: controller,
              tabs: tabs,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: colorScheme.onSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              dividerColor: Colors.transparent,
              labelColor: colorScheme.surface,
              unselectedLabelColor: colorScheme.onSurface,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
              splashBorderRadius: BorderRadius.circular(999),
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            ),
          ),
        ),
      ),
    );
  }
}
