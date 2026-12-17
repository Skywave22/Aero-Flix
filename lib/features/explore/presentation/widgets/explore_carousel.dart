import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../../core/router/app_router.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../../../core/utils/image_utils.dart';
import '../../../../core/utils/layout_constants.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/thumbnail_error_placeholder.dart';
import '../../../../core/domain/entity/multimedia_item.dart';
import '../../../../shared/widgets/artwork_headers.dart';
import '../../../../shared/focus/app_focus.dart';
import '../../../../shared/widgets/aero_controls.dart';
import '../../../../shared/widgets/custom_widgets.dart';
import '../../../library/presentation/library_provider.dart';
import '../../../library/presentation/library_state.dart';
import 'package:skystream/l10n/generated/app_localizations.dart';

/// Lightweight controller for the hero carousel.
/// API-compatible with the old CarouselSliderController (nextPage/previousPage).
class HeroCarouselController {
  VoidCallback? onNextPage;
  VoidCallback? onPreviousPage;

  void nextPage({Duration? duration, Curve? curve}) => onNextPage?.call();
  void previousPage({Duration? duration, Curve? curve}) =>
      onPreviousPage?.call();
}

class ExploreCarousel extends ConsumerStatefulWidget {
  final List<MultimediaItem> movies;
  final ScrollController? scrollController;
  final void Function(MultimediaItem)? onTap;
  final VoidCallback? onNavigateUp;

  /// Whether the slide offers a My list toggle beside its Play button. Only
  /// for items a provider served: the library opens what it holds on the
  /// provider details page, which a TMDB or AniList id is not an address for.
  final bool showListButton;

  /// Called once after initState with the internal [HeroCarouselController]
  /// so the parent can drive prev/next from an external UI (e.g. header arrows).
  final void Function(HeroCarouselController controller)? onControllerReady;

  const ExploreCarousel({
    super.key,
    required this.movies,
    this.scrollController,
    this.onTap,
    this.onNavigateUp,
    this.onControllerReady,
    this.showListButton = false,
  });

  @override
  ConsumerState<ExploreCarousel> createState() => _ExploreCarouselState();
}

// Intents used by the carousel's keyboard shortcuts. Defined at file scope so
// they're const-constructible and stable across rebuilds.
class _CarouselUpIntent extends Intent {
  const _CarouselUpIntent();
}

class _CarouselPrevIntent extends Intent {
  const _CarouselPrevIntent();
}

class _CarouselNextIntent extends Intent {
  const _CarouselNextIntent();
}

class _ExploreCarouselState extends ConsumerState<ExploreCarousel>
    with TickerProviderStateMixin {
  final ValueNotifier<int> _currentIndexNotifier = ValueNotifier<int>(0);
  final HeroCarouselController _heroCarouselController =
      HeroCarouselController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier(0.0);
  // Single anchor focus node so the carousel acts as ONE focus target on TV/
  // keyboard. Otherwise each slide is independently focusable and pages cause
  // focus to drop into the next row when slides unmount.
  final FocusNode _carouselFocusNode = FocusNode(debugLabel: 'carousel_anchor');
  bool _isFocusHighlighted = false;
  // True while the carousel occupies any visible viewport. Drives autoPlay
  // so the 5s slide loop pauses when the user scrolls past it — eliminates
  // off-screen frame work and the resulting battery / raster drain.
  bool _isVisibleOnScreen = true;

  // Crossfade + scale transition
  late final AnimationController _transitionController;
  late final Animation<double> _transitionAnimation;
  late final Animation<double> _exitScale;
  late final Animation<double> _enterScale;
  int _currentSlide = 0;
  int? _previousSlide;
  bool _isTransitioning = false;

  // Progress bar fill — also serves as the auto-advance timer (5s).
  late final AnimationController _fillController;

  @override
  void initState() {
    super.initState();

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _transitionAnimation = CurvedAnimation(
      parent: _transitionController,
      curve: Curves.fastOutSlowIn,
    );
    _exitScale = Tween<double>(begin: 1, end: 1.2).animate(_transitionAnimation);
    _enterScale = Tween<double>(
      begin: 0.8,
      end: 1,
    ).animate(_transitionAnimation);
    _transitionController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _isTransitioning = false;
          _previousSlide = null;
        });
      }
    });

    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
      // A clock, not an animation. On the default behaviour Flutter runs a
      // controller at 5% of its duration while the platform asks for
      // animations to be removed - Android's "Animation off" transition scale,
      // and the fast animation modes some phones map onto it - and the
      // five-second dwell became a quarter of a second. The slide transition
      // above may still collapse under that setting; the dwell may not.
      animationBehavior: AnimationBehavior.preserve,
    );
    _fillController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _goToNextSlide();
      }
    });

    _heroCarouselController.onNextPage = _goToNextSlide;
    _heroCarouselController.onPreviousPage = _goToPreviousSlide;

    widget.scrollController?.addListener(_onParentScroll);
    // Expose the internal controller to the parent so header arrows can
    // drive carousel navigation. Deferred to post-frame to avoid calling
    // setState on an ancestor while the widget tree is still building.
    if (widget.onControllerReady != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onControllerReady!(_heroCarouselController);
      });
    }

    _fillController.forward();
  }

  void _goToNextSlide() {
    if (widget.movies.length <= 1) return;
    final next = (_currentSlide + 1) % widget.movies.length;
    _startTransitionTo(next);
  }

  void _goToPreviousSlide() {
    if (widget.movies.length <= 1) return;
    final prev =
        (_currentSlide - 1 + widget.movies.length) % widget.movies.length;
    _startTransitionTo(prev);
  }

  void _startTransitionTo(int nextIndex) {
    if (_isTransitioning || nextIndex == _currentSlide || !mounted) return;
    setState(() {
      _previousSlide = _currentSlide;
      _currentSlide = nextIndex;
      _isTransitioning = true;
    });
    _currentIndexNotifier.value = nextIndex;
    _transitionController.forward(from: 0.0);
    _restartFill();
  }

  void _restartFill() {
    _fillController.reset();
    if (_isVisibleOnScreen) {
      _fillController.forward();
    }
  }

  void _onParentScroll() {
    // Always update — do NOT gate on _isVisibleOnScreen. Earlier we tried
    // to skip rebuilds while the carousel was off-screen, but that left
    // _scrollOffset frozen at a stale value; when the user scrolled back
    // up, syncing the offset on visibility-change caused a visible snap
    // (VisibilityDetector throttles, so the catch-up frame lands after
    // the user has already scrolled past it). The rebuild cost here is
    // negligible — Transform/RenderTransform reuses its RenderObject, the
    // CachedNetworkImage is cache-hit, and the whole carousel page is
    // wrapped in a RepaintBoundary so off-screen rebuilds don't ripple.
    if (widget.scrollController!.hasClients) {
      _scrollOffset.value = widget.scrollController!.offset;
    }
  }

  void _activateCurrent() {
    final movie = widget.movies[_currentSlide];
    if (widget.onTap != null) {
      widget.onTap!(movie);
    } else {
      _navigateToDetails(context, movie);
    }
  }

  @override
  void dispose() {
    _transitionController.dispose();
    _fillController.dispose();
    widget.scrollController?.removeListener(_onParentScroll);
    _scrollOffset.dispose();
    _currentIndexNotifier.dispose();
    _carouselFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.movies.isEmpty) return const SizedBox.shrink();

    final size = MediaQuery.sizeOf(context);
    // The wide hero layout is a size decision. A television reports 960 dp,
    // which is already past this 900 dp breakpoint, so the device clause that
    // used to be OR-ed in here could never change the answer for one.
    final isDesktop =
        size.width > LayoutConstants.exploreCarouselDesktopBreakpoint;
    final heroHeight = size.height * (isDesktop ? 0.66 : 0.62);

    return VisibilityDetector(
      key: const Key('explore-carousel-visibility'),
      // Visibility is still tracked — but only to gate the 5s auto-advance
      // timer (so we don't fire page transitions for an audience that
      // isn't watching). Parallax offset updates ignore this flag; see
      // [_onParentScroll] for the rationale.
      onVisibilityChanged: (info) {
        final visible = info.visibleFraction > 0.1;
        if (visible != _isVisibleOnScreen && mounted) {
          setState(() => _isVisibleOnScreen = visible);
          if (visible) {
            _fillController.forward();
          } else {
            _fillController.stop();
          }
        }
      },
      child: FocusableActionDetector(
        focusNode: _carouselFocusNode,
        // Only auto-focus on TV where D-pad is the primary input. On desktop
        // we skip autofocus so the focus ring doesn't appear on app launch
        // (Flutter defaults to 'traditional' highlight mode until a mouse
        // event arrives, which would show the ring immediately).
        autofocus: false,
        mouseCursor: SystemMouseCursors.click,
        // Arrow keys are wired as explicit Shortcuts/Actions at this level so
        // they fire when _carouselFocusNode has focus. Using a nested
        // Focus(onKeyEvent:) for arrows is unreliable here — that child Focus
        // is a descendant of _carouselFocusNode, and key events only propagate
        // UP from the focused node, so the child's handler never runs. Worse,
        // unhandled arrow keys fall through to Flutter's default ScrollAction
        // which then scrolls the outer vertical CustomScrollView — exactly the
        // "Right pages carousel AND scrolls page vertically" bug we saw.
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.arrowUp): _CarouselUpIntent(),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _CarouselPrevIntent(),
          SingleActivator(LogicalKeyboardKey.arrowRight): _CarouselNextIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activateCurrent();
              return null;
            },
          ),
          _CarouselUpIntent: CallbackAction<_CarouselUpIntent>(
            onInvoke: (_) {
              widget.onNavigateUp?.call();
              return null;
            },
          ),
          _CarouselPrevIntent: CallbackAction<_CarouselPrevIntent>(
            onInvoke: (_) {
              _goToPreviousSlide();
              return null;
            },
          ),
          _CarouselNextIntent: CallbackAction<_CarouselNextIntent>(
            onInvoke: (_) {
              _goToNextSlide();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (show) =>
            setState(() => _isFocusHighlighted = show),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity == null) return;
            if (details.primaryVelocity! < -300) {
              _goToNextSlide();
            } else if (details.primaryVelocity! > 300) {
              _goToPreviousSlide();
            }
          },
          // Edge to edge at every size: the artwork is the page's opening,
          // not a card on it. Focus is the app's neutral ring, drawn inside
          // because there is no edge outside a full-bleed hero to draw on.
          child: RepaintBoundary(
            child: AnimatedContainer(
              duration: AppFocus.duration,
              foregroundDecoration: BoxDecoration(
                border: AppFocus.border(
                  context,
                  focused: _isFocusHighlighted,
                ),
              ),
              child: SizedBox(
                height: heroHeight,
                child: _buildCarouselStack(heroHeight, isDesktop: isDesktop),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Custom carousel with crossfade + scale transition
  // Entry: scale 0.8→1, opacity 0→1  |  Exit: scale 1→1.2, opacity 1→0  |  400ms
  // ---------------------------------------------------------------------------

  // The transitions animate layers, not widgets: each slide is built once
  // per change, and the fade and scale move only its opacity and transform.
  // Driven from a builder, both full slides - artwork, gradients, title and
  // buttons - were rebuilt on every frame of every change, every five
  // seconds, which low-end TV boxes felt on Home (upstream #166).
  Widget _buildCarouselStack(double height, {required bool isDesktop}) {
    final current = _buildSlideForIndex(
      height,
      _currentSlide,
      isDesktop: isDesktop,
    );
    return Stack(
      children: [
        // Previous slide (exiting) — only during transition
        if (_isTransitioning && _previousSlide != null)
          FadeTransition(
            opacity: ReverseAnimation(_transitionAnimation),
            child: ScaleTransition(
              scale: _exitScale,
              child: _buildSlideForIndex(
                height,
                _previousSlide!,
                isDesktop: isDesktop,
              ),
            ),
          ),

        // Current slide (entering or static)
        _isTransitioning
            ? FadeTransition(
                opacity: _transitionAnimation,
                child: ScaleTransition(scale: _enterScale, child: current),
              )
            : current,

        // Story-style progress, under the slide's buttons.
        if (widget.movies.length > 1)
          Positioned(
            bottom: 22,
            left: _contentInset(isDesktop),
            child: RepaintBoundary(child: _buildProgressIndicators()),
          ),
      ],
    );
  }

  Widget _buildProgressIndicators() {
    return ValueListenableBuilder<int>(
      valueListenable: _currentIndexNotifier,
      builder: (context, currentIndex, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in widget.movies.asMap().entries)
              _ProgressDot(
                key: ValueKey('hcd_${entry.key}'),
                isActive: currentIndex == entry.key,
                fillController: _fillController,
              ),
          ],
        );
      },
    );
  }

  Widget _buildSlideForIndex(
    double height,
    int index, {
    required bool isDesktop,
  }) {
    final movie = widget.movies[index];
    if (widget.scrollController == null) {
      return _buildStaticItem(context, movie, height, isDesktop: isDesktop);
    }
    return _buildCarouselItem(context, movie, height, isDesktop: isDesktop);
  }

  void _navigateToDetails(BuildContext context, MultimediaItem movie) {
    // Standardize media type mapping (prevents TMDB ID collisions)
    final String mediaType = movie.tmdbMediaType;

    TmdbDetailsRoute(
      movieId: movie.id,
      mediaType: mediaType,
      heroTag: 'hero_${movie.id}',
      source: movie.source,
    ).push<void>(context);
  }

  Widget _buildCarouselItem(
    BuildContext context,
    MultimediaItem movie,
    double height, {
    bool isDesktop = false,
  }) {
    final theme = Theme.of(context);
    final scaffoldColor = theme.scaffoldBackgroundColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.onTap != null) {
          widget.onTap!(movie);
        } else {
          _navigateToDetails(context, movie);
        }
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder<double>(
          valueListenable: _scrollOffset,
          builder: (context, scrollOffset, child) {
            final parallaxOffset = scrollOffset * 0.1;
            final contentOffset = -scrollOffset * 0.2;
            final opacity = (1.0 - (scrollOffset / (height * 0.5))).clamp(
              0.0,
              1.0,
            );

            return _buildSlideBase(
              context: context,
              movie: movie,
              height: height,
              isDesktop: isDesktop,
              parallaxOffset: parallaxOffset,
              contentOffset: contentOffset,
              opacity: opacity,
              scaffoldColor: scaffoldColor,
              theme: theme,
            );
          },
        ),
      ),
    );
  }

  Widget _buildStaticItem(
    BuildContext context,
    MultimediaItem movie,
    double height, {
    bool isDesktop = false,
  }) {
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.onTap != null) {
          widget.onTap!(movie);
        } else {
          _navigateToDetails(context, movie);
        }
      },
      child: _buildSlideBase(
        context: context,
        movie: movie,
        height: height,
        isDesktop: isDesktop,
        parallaxOffset: 0,
        contentOffset: 0,
        opacity: 1.0,
        scaffoldColor: theme.scaffoldBackgroundColor,
        theme: theme,
      ),
    );
  }

  Widget _buildSlideBase({
    required BuildContext context,
    required MultimediaItem movie,
    required double height,
    required bool isDesktop,
    required double parallaxOffset,
    required double contentOffset,
    required double opacity,
    required Color scaffoldColor,
    required ThemeData theme,
  }) {
    final imageUrl = movie.backdropImageUrl;
    final title = movie.title;

    const bleed = 60.0;

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Background Image
          Positioned(
            top: -bleed + parallaxOffset,
            bottom: -bleed - parallaxOffset,
            left: 0,
            right: 0,
            // The box is the slide plus its parallax bleed, and it is not the
            // window: the wide layout pads the carousel, so only the
            // constraints know how big this backdrop is actually painted.
            // They are stable while a slide is up — parallax moves `top` and
            // `bottom` by the same amount, so the height does not change —
            // which matters because a decode bound that changed per frame
            // would be a new image-cache key per frame.
            child: LayoutBuilder(
              builder: (context, constraints) => CachedNetworkImage(
                imageUrl: imageUrl,
                httpHeaders: artworkHeadersFor(imageUrl),
                fit: BoxFit.cover,
                // TV and desktop fetch `original` backdrops (tmdb_config.dart
                // :78-80) — 1920x1080 at best, 3840x2160 for popular titles,
                // i.e. 8.3-33 MB decoded each, seven of them cycling every
                // 5 s against a 50 MB image cache. Bound to what is painted.
                memCacheWidth: ImageUtils.coverDecodeWidth(
                  context,
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  sourceAspectRatio: ImageUtils.backdropAspectRatio,
                ),
                placeholder: (context, url) =>
                    Container(color: theme.colorScheme.surfaceContainerHighest),
                errorWidget: (_, _, _) =>
                    ThumbnailErrorPlaceholder(label: title, isBackdrop: true),
              ),
            ),
          ),

          // 2. Parallax Gradients
          Positioned(
            top: -bleed + parallaxOffset,
            bottom: -bleed - parallaxOffset,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDesktop
                      ? [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.45),
                          Colors.black.withValues(alpha: 0.75),
                        ]
                      : [
                          Colors.black.withValues(alpha: 0.3),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.4),
                          Colors.black.withValues(alpha: 0.8),
                        ],
                  stops: isDesktop
                      ? const [0.0, 0.35, 0.75, 1.0]
                      : const [0.0, 0.4, 0.6, 1.0],
                ),
              ),
            ),
          ),

          // 2.25. The side the text sits on, darkened, on the wide layout.
          if (isDesktop)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        scaffoldColor.withValues(alpha: 0.85),
                        scaffoldColor.withValues(alpha: 0.35),
                        scaffoldColor.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 0.4, 0.7],
                    ),
                  ),
                ),
              ),
            ),

          // 2.5. Fixed Bottom Feather (eased page transition scrim)
          Positioned(
            bottom: -1,
            left: 0,
            right: 0,
            height: 120,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      scaffoldColor.withValues(alpha: 0.0),
                      scaffoldColor.withValues(alpha: 0.15),
                      scaffoldColor.withValues(alpha: 0.45),
                      scaffoldColor.withValues(alpha: 0.8),
                      scaffoldColor,
                    ],
                    stops: const [0.0, 0.5, 0.75, 0.9, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 3. Content
          Positioned(
            left: _contentInset(isDesktop),
            right: _contentInset(isDesktop),
            bottom: 44,
            child: Transform.translate(
              offset: Offset(0, contentOffset),
              child: opacity >= 0.999
                  ? _buildCarouselContent(
                      isDesktop: isDesktop,
                      movie: movie,
                      theme: theme,
                      context: context,
                    )
                  : Opacity(
                      opacity: opacity,
                      child: _buildCarouselContent(
                        isDesktop: isDesktop,
                        movie: movie,
                        theme: theme,
                        context: context,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// The left edge the slide's text, buttons and progress share.
  double _contentInset(bool isDesktop) =>
      isDesktop ? LayoutConstants.dashboardContentPadding : 20;

  Widget _buildCarouselContent({
    required bool isDesktop,
    required MultimediaItem movie,
    required ThemeData theme,
    required BuildContext context,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final logoUrl = movie.logoUrl;
    final title = movie.title;
    final provider = movie.provider;
    final genres = movie.tags ?? const <String>[];
    final description = movie.description?.trim() ?? '';

    String? type;
    final mType = movie.mediaType.toLowerCase();
    if (mType == 'movie') {
      type = "Movie";
    } else if (mType == 'series' || mType == 'tv') {
      type = "TV Show";
    } else if (mType == 'anime') {
      type = "Anime";
    } else if (mType == 'livestream') {
      type = "Live Stream";
    } else {
      type = mType.isNotEmpty
          ? mType[0].toUpperCase() + mType.substring(1)
          : null;
    }

    final score = movie.score;
    final meta = <String>[
      if (movie.year != null) '${movie.year}',
      ?type,
    ];
    final metaStyle = TextStyle(
      color: Colors.white.withValues(alpha: 0.85),
      fontSize: isDesktop ? 15 : 13.5,
      fontWeight: FontWeight.w600,
    );

    return Align(
      alignment: Alignment.bottomLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (provider != null && provider.isNotEmpty)
                  GlassTag(provider, dot: theme.colorScheme.primary),
                for (final genre in genres.take(isDesktop ? 3 : 2))
                  GlassTag(genre),
              ],
            ),
            const SizedBox(height: 12),
            if (logoUrl != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildLogo(logoUrl, title, isDesktop: isDesktop),
              )
            else
              _buildTitleFallback(title, isDesktop: isDesktop),
            if (score != null || meta.isNotEmpty)
              Row(
                children: [
                  if (score != null && score > 0) ...[
                    const Icon(
                      Icons.star_rounded,
                      size: 17,
                      color: Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 3),
                    Text(score.toStringAsFixed(1), style: metaStyle),
                    const SizedBox(width: 12),
                  ],
                  Flexible(
                    child: Text(
                      meta.join('   '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaStyle.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ],
              ),
            if (isDesktop && description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 18),
            // Not focus stops: on a remote the carousel is one target, and
            // Select on it is this Play. A slide's buttons come and go with
            // the slide, and focus inside one would fall out of the page
            // every five seconds.
            ExcludeFocus(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomButton(
                    isPrimary: true,
                    onPressed: _activateCurrent,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isDesktop ? 18 : 22,
                        vertical: isDesktop ? 12 : 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.play_arrow_rounded, size: 24),
                          const SizedBox(width: 6),
                          Text(
                            l10n.play,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (widget.showListButton) ...[
                    const SizedBox(width: 10),
                    _ListButton(item: movie),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo(String logoUrl, String title, {bool isDesktop = false}) {
    final height = isDesktop ? 120.0 : 92.0;
    final width = isDesktop ? 360.0 : 260.0;
    if (logoUrl.toLowerCase().endsWith('.svg')) {
      return SvgPicture.network(
        logoUrl,
        height: height,
        width: width,
        fit: BoxFit.contain,
        alignment: Alignment.bottomLeft,
        placeholderBuilder: (context) => SizedBox(height: height, width: width),
        errorBuilder: (context, error, stackTrace) =>
            _buildTitleFallback(title, isDesktop: isDesktop),
      );
    }
    return CachedNetworkImage(
      imageUrl: logoUrl,
      httpHeaders: artworkHeadersFor(logoUrl),
      height: height,
      width: width,
      fit: BoxFit.contain,
      alignment: Alignment.bottomLeft,
      placeholder: (context, url) => SizedBox(height: height, width: width),
      errorWidget: (context, url, error) =>
          _buildTitleFallback(title, isDesktop: isDesktop),
    );
  }

  Widget _buildTitleFallback(String title, {bool isDesktop = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontSize: isDesktop ? 52 : 38,
          fontWeight: FontWeight.w800,
          height: 1.02,
          letterSpacing: isDesktop ? -1.5 : -1,
          shadows: const [Shadow(color: Colors.black54, blurRadius: 16)],
        ),
      ),
    );
  }
}

/// The hero's My list toggle: the same library the details page bookmarks
/// into, keyed by the item's address.
class _ListButton extends ConsumerWidget {
  const _ListButton({required this.item});

  final MultimediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inList = ref.watch(
      libraryProvider.select(
        (state) =>
            state is LibrarySuccess && state.items.any((i) => i.url == item.url),
      ),
    );
    return GlassCircleButton(
      icon: inList ? Icons.check_rounded : Icons.add_rounded,
      iconColor: inList ? Theme.of(context).colorScheme.primary : null,
      tooltip: AppLocalizations.of(context)!.library,
      onTap: () {
        final library = ref.read(libraryProvider.notifier);
        if (inList) {
          library.removeItem(item.url);
        } else {
          library.addItem(item);
        }
      },
    );
  }
}

/// A single progress dot whose width animates with spring physics.
///
/// When [isActive] toggles the dot springs between inactive (11 px) and active
/// (35 px) width. The active dot also renders a fill bar driven by
/// [fillController] that grows from 0 % → 100 % over the auto-advance interval.
///
/// Each dot manages its own [AnimationController] for the spring width
/// transition — only two dots tick per toggle. The fill bar is a separate
/// [AnimatedBuilder] that exists only on the active dot, so per-frame fill
/// rebuilds are limited to exactly one dot.
class _ProgressDot extends StatefulWidget {
  final bool isActive;
  final AnimationController fillController;

  const _ProgressDot({
    super.key,
    required this.isActive,
    required this.fillController,
  });

  @override
  State<_ProgressDot> createState() => _ProgressDotState();
}

class _ProgressDotState extends State<_ProgressDot>
    with SingleTickerProviderStateMixin {
  static const double _activeWidth = 40.0;
  static const double _inactiveWidth = 16.0;
  static const double _height = 3.0;

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _controller.value = widget.isActive ? 1.0 : 0.0;
  }

  @override
  void didUpdateWidget(_ProgressDot old) {
    super.didUpdateWidget(old);
    if (widget.isActive != old.isActive) {
      _animateToTarget();
    }
  }

  void _animateToTarget() {
    _controller.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 300, damping: 30),
        _controller.value,
        widget.isActive ? 1.0 : 0.0,
        0,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final width = _inactiveWidth + (_activeWidth - _inactiveWidth) * t;

        return Container(
          width: width,
          height: _height,
          margin: const EdgeInsets.only(right: 6.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: Colors.white.withValues(alpha: widget.isActive ? 0.3 : 0.25),
          ),
          child: widget.isActive
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: AnimatedBuilder(
                    animation: widget.fillController,
                    builder: (context, _) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: _activeWidth * widget.fillController.value,
                          height: _height,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      );
                    },
                  ),
                )
              : null,
        );
      },
    );
  }
}
