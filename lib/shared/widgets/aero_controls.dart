import 'package:flutter/material.dart';

import 'cards_wrapper.dart';

/// Small controls shared by the hero, the headers and the details page: the
/// pieces of the Emerald night look that are not a theme colour.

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
  });

  final String name;
  final VoidCallback onTap;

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
        height: 40,
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.layers_rounded,
                size: 17,
                color: colorScheme.onPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 13.5,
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
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool enabled;
  final FocusNode? focusNode;
  final String? tooltip;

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
          color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.85),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Icon(
          icon,
          size: size * 0.45,
          color: enabled
              ? colorScheme.onSurface
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
        ),
      ),
    );
    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}
