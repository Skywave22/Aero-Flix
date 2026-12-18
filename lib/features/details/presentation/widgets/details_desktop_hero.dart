import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../../core/domain/entity/multimedia_item.dart';
import '../../../../core/utils/image_fallbacks.dart';
import '../../../../shared/widgets/thumbnail_error_placeholder.dart';
import '../../../../shared/widgets/expandable_text.dart';
import 'premium_details_widgets.dart';
import 'details_layout_widgets.dart';
import '../../../../core/services/notification_service.dart';

import 'package:aeroflix/l10n/generated/app_localizations.dart';

/// Immersive desktop/TV hero for non-TMDB details.
///
/// Layout: full-viewport backdrop fading via gradients, with metadata
/// overlaid on the left ~55% of the screen. [child] renders below the
/// hero section (episodes, cast, trailers, recommendations).
class DetailsDesktopHero extends ConsumerWidget {
  const DetailsDesktopHero({
    super.key,
    required this.displayItem,
    required this.baseItem,
    required this.details,
    required this.detailsState,
    required this.isMovie,
    required this.itemUrl,
    required this.child,
  });

  /// The resolved item for display (details ?? widget.item).
  final MultimediaItem displayItem;

  /// The original item — used by [DetailsActionButtons] for URL matching.
  final MultimediaItem baseItem;

  /// Loaded details (nullable while loading).
  final MultimediaItem? details;

  /// Async state for loading/error indicators.
  final AsyncValue<MultimediaItem?> detailsState;

  final bool isMovie;
  final String itemUrl;

  /// Content rendered below the hero section (episodes, cast, etc.).
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scaffoldColor = theme.scaffoldBackgroundColor;
    final textColor = theme.colorScheme.onSurface;
    final textSecondary = textColor.withValues(alpha: 0.7);
    final l10n = AppLocalizations.of(context)!;

    final backdropUrl =
        AppImageFallbacks.optional(displayItem.bannerUrl) ??
        AppImageFallbacks.poster(
          displayItem.posterUrl,
          label: displayItem.title,
        ) ??
        '';

    // A real poster only - a generated placeholder card beside the title
    // would only repeat it.
    final posterUrl = AppImageFallbacks.optional(displayItem.posterUrl);

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Layer 1: Backdrop image with left-fade ShaderMask ──
        Positioned.fill(
          child: ShaderMask(
            shaderCallback: (rect) {
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  scaffoldColor,
                  scaffoldColor.withValues(alpha: 0.85),
                  scaffoldColor.withValues(alpha: 0.55),
                  scaffoldColor.withValues(alpha: 0.25),
                  scaffoldColor.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.2, 0.4, 0.6, 0.8, 1.0],
              ).createShader(rect);
            },
            blendMode: BlendMode.dstOut,
            child: CachedNetworkImage(
              imageUrl: backdropUrl,
              httpHeaders: artworkHeaders(displayItem),
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              // Bound decoded bitmap; plugin-supplied backdrops are often
              // already at source resolution (no size negotiation), so a 4K
              // poster decoded at native size would burn ~33 MB.
              memCacheWidth:
                  (MediaQuery.sizeOf(context).width *
                          MediaQuery.devicePixelRatioOf(context))
                      .round(),
              errorWidget: (_, _, _) => ThumbnailErrorPlaceholder(
                label: displayItem.title,
                isBackdrop: true,
              ),
            ),
          ),
        ),

        // ── Layer 2: Left-to-right gradient overlay ──
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  scaffoldColor,
                  scaffoldColor.withValues(alpha: 0.85),
                  scaffoldColor.withValues(alpha: 0.55),
                  scaffoldColor.withValues(alpha: 0.25),
                  scaffoldColor.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.2, 0.4, 0.6, 0.8, 1.0],
              ),
            ),
          ),
        ),

        // ── Layer 3: Bottom-to-top gradient (seamless transition) ──
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  scaffoldColor,
                  scaffoldColor.withValues(alpha: 0.85),
                  scaffoldColor.withValues(alpha: 0.55),
                  scaffoldColor.withValues(alpha: 0.25),
                  scaffoldColor.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.1, 0.2, 0.28, 0.35, 0.4],
              ),
            ),
          ),
        ),

        // ── Layer 4: Scrollable content ──
        Positioned.fill(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 60, vertical: 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Hero content (left 55%), the poster card on the right ──
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: MediaQuery.sizeOf(context).width * 0.55,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // The title as the page's headline. Text, not the
                          // artwork's logo: the same heavy face on every page.
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onLongPress: () => _copyAnimeTitle(context, ref),
                            child: _buildTitle(textColor),
                          ),

                          const SizedBox(height: 14),

                          // Metadata bar (provider badge, type, year, rating, etc.)
                          MetadataBar(
                            item: displayItem,
                            isLoading: detailsState is AsyncLoading,
                          ),

                          const SizedBox(height: 24),

                          // Play, My list and Download in one row of pills, under
                          // the title where the eye already is.
                          // Nothing to play yet: CloudStream hides Play there too.
                          displayItem.comingSoon
                              ? const ComingSoonLabel()
                              : DetailsActionButtons(
                                  item: baseItem,
                                  details: details,
                                  itemUrl: itemUrl,
                                  listButton: DetailsListButton(
                                    item: displayItem,
                                  ),
                                  trailerButton:
                                      displayItem.trailers?.isNotEmpty == true
                                      ? DetailsTrailerButton(
                                          trailers: displayItem.trailers!,
                                        )
                                      : null,
                                ),

                          const SizedBox(height: 24),

                          // Synopsis
                          ExpandableText(
                            text: displayItem.description ?? l10n.noDescription,
                            maxLines: 4,
                            style: TextStyle(
                              color: textSecondary,
                              fontSize: 16,
                              height: 1.55,
                            ),
                          ),
                          if (displayItem.tags != null &&
                              displayItem.tags!.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            TagsRow(tags: displayItem.tags!),
                          ],

                          // Next airing (for currently-airing shows)
                          if (nextAiringAhead(displayItem)) ...[
                            const SizedBox(height: 20),
                            NextAiringWidget(
                              nextAiring: displayItem.nextAiring!,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (posterUrl != null &&
                        MediaQuery.sizeOf(context).width >= 1100) ...[
                      const Spacer(),
                      _PosterCard(item: displayItem, url: posterUrl),
                    ],
                  ],
                ),

                const SizedBox(height: 60),

                // ── Content below hero (full width) ──
                child,
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _copyAnimeTitle(BuildContext context, WidgetRef ref) async {
    await Clipboard.setData(ClipboardData(text: displayItem.title));
    await HapticFeedback.selectionClick();

    if (!context.mounted) {
      return;
    }

    ref
        .read(notificationServiceProvider)
        .showSuccess(
          'Copied to clipboard',
          title: displayItem.title,
          icon: Icons.content_copy_rounded,
          duration: const Duration(milliseconds: 2200),
        );
  }

  Widget _buildTitle(Color textColor) {
    return Text(
      displayItem.title,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: textColor,
        fontSize: 60,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.8,
        height: 1.04,
      ),
    );
  }
}

/// The title's poster as a rounded card at the right of the hero, the way a
/// shelf shows a box: 2:3, a hairline edge, a soft drop shadow.
class _PosterCard extends StatelessWidget {
  const _PosterCard({required this.item, required this.url});

  final MultimediaItem item;
  final String url;

  static const double _width = 240;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: _width,
      height: _width * 1.5,
      margin: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: CachedNetworkImage(
        imageUrl: url,
        httpHeaders: artworkHeaders(item),
        fit: BoxFit.cover,
        memCacheWidth: (_width * MediaQuery.devicePixelRatioOf(context))
            .round(),
        errorWidget: (_, _, _) => ThumbnailErrorPlaceholder(label: item.title),
      ),
    );
  }
}
