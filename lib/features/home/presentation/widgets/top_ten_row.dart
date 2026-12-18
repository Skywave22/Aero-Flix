import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:aeroflix/core/domain/entity/multimedia_item.dart';
import 'package:aeroflix/core/utils/image_utils.dart';
import 'package:aeroflix/core/utils/layout_constants.dart';
import 'package:aeroflix/core/utils/responsive_breakpoints.dart';
import 'package:aeroflix/shared/widgets/artwork_headers.dart';
import 'package:aeroflix/shared/widgets/cards_wrapper.dart';
import 'package:aeroflix/shared/widgets/thumbnail_error_placeholder.dart';

/// Home's Top 10: the first ten of what the source calls trending, ranked,
/// each poster standing on a large outlined numeral.
///
/// The numeral sits behind its poster and runs under it, so the rank reads
/// as part of the card rather than a label beside it.
class TopTenRow extends StatelessWidget {
  const TopTenRow({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
  });

  final String title;

  /// Ranked items; only the first ten are shown.
  final List<MultimediaItem> items;
  final void Function(MultimediaItem item) onTap;

  /// Fewer than this and a ranking says nothing.
  static const int minimumItems = 3;

  @override
  Widget build(BuildContext context) {
    final ranked = items.take(10).toList();
    if (ranked.length < minimumItems) return const SizedBox.shrink();

    final isLarge = context.isTabletOrLarger;
    final posterWidth = isLarge ? 128.0 : 100.0;
    final posterHeight = posterWidth * 1.5;
    final inset = isLarge ? LayoutConstants.dashboardContentPadding : 16.0;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            inset,
            LayoutConstants.spacingLg,
            inset,
            LayoutConstants.spacingSm + 4,
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: isLarge ? 24 : 20,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        SizedBox(
          height: posterHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // Focus rings and the focus scale draw outside the card.
            clipBehavior: Clip.none,
            padding: EdgeInsets.symmetric(horizontal: inset),
            itemCount: ranked.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, index) => _RankedCard(
              key: ValueKey('top10_${ranked[index].url}'),
              rank: index + 1,
              item: ranked[index],
              posterWidth: posterWidth,
              posterHeight: posterHeight,
              onTap: () => onTap(ranked[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _RankedCard extends StatelessWidget {
  const _RankedCard({
    super.key,
    required this.rank,
    required this.item,
    required this.posterWidth,
    required this.posterHeight,
    required this.onTap,
  });

  final int rank;
  final MultimediaItem item;
  final double posterWidth;
  final double posterHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // Two digits need more room in front of the poster than one.
    final numeralWidth = posterWidth * (rank >= 10 ? 0.82 : 0.5);
    final url = item.posterImageUrl;
    const radius = 14.0;

    return Semantics(
      label: '$rank. ${item.title}',
      button: true,
      excludeSemantics: true,
      child: CardsWrapper(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: numeralWidth + posterWidth,
          height: posterHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                bottom: -posterHeight * 0.06,
                child: _OutlinedNumeral(
                  '$rank',
                  fontSize: posterHeight * 0.66,
                  color: colorScheme.primary,
                  fill: Theme.of(context).scaffoldBackgroundColor,
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: posterWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 14,
                        offset: Offset(-4, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: url.isEmpty
                        ? ThumbnailErrorPlaceholder(label: item.title)
                        : CachedNetworkImage(
                            imageUrl: url,
                            httpHeaders: artworkHeadersFor(url),
                            fit: BoxFit.cover,
                            memCacheWidth: ImageUtils.thumbDecodeWidth(
                              context,
                              posterWidth,
                            ),
                            placeholder: (_, _) => ColoredBox(
                              color: colorScheme.surfaceContainerHigh,
                            ),
                            errorWidget: (_, _, _) =>
                                ThumbnailErrorPlaceholder(label: item.title),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A rank drawn as an outline only, so the poster in front of it stays the
/// thing that is looked at.
class _OutlinedNumeral extends StatelessWidget {
  const _OutlinedNumeral(
    this.text, {
    required this.fontSize,
    required this.color,
    required this.fill,
  });

  final String text;
  final double fontSize;
  final Color color;

  /// The page colour, laid over the stroke. A heavy face draws its digits
  /// from overlapping contours, and a bare stroke would trace every seam
  /// inside them; filled over, only the outer edge shows.
  final Color fill;

  @override
  Widget build(BuildContext context) {
    TextStyle style({Paint? foreground, Color? color}) => TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: -fontSize * 0.06,
      foreground: foreground,
      color: color,
    );
    return ExcludeSemantics(
      child: Stack(
        children: [
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: style(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4
                ..strokeJoin = StrokeJoin.round
                ..color = color.withValues(alpha: 0.85),
            ),
          ),
          Text(text, maxLines: 1, softWrap: false, style: style(color: fill)),
        ],
      ),
    );
  }
}
