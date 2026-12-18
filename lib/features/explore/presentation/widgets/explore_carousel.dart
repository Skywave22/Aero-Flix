import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../../core/router/app_router.dart';

import 'package:cached_network_image/cached_network_image.dart';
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

import 'package:aeroflix/l10n/generated/app_localizations.dart';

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

  /// Home's spotlight: on a phone an inset, rounded card with its pills
  /// under it; on the wide layout the full-bleed slide gains chips, a More
  /// info button, the source it plays from and an "Up next" column.
  final bool spotlight;

  /// Room the page keeps over the hero for its own top bar. The phone card
  /// starts under it; the wide layout's Up next column too.
  final double topInset;

  /// How far the content below laps over the hero's foot. The slide's text
  /// and buttons are raised by as much, so nothing sits under it.
  final double bottomOverlap;

  /// What Play does. Unset, Play opens the item as a tap on the slide does.
  final void Function(MultimediaItem)? onPlay;

  /// The source's name for "Available on" in the wide spotlight.
  final String? sourceName;

  const ExploreCarousel({
    super.key,
    required this.movies,
    this.scrollController,
    this.onTap,
    this.onNavigateUp,
    this.onControllerReady,
    this.showListButton = false,
    this.spotlight = false,
    this.topInset = 0,
    this.bottomOverlap = 0,
    this.onPlay,
    this.sourceName,
  });

  /// The height of the full-bleed spotlight in a window of [size]: the page
  /// lays its tonal sheet over the foot of it.
  static double spotlightWideHeight(Size size) =>
      (size.height * 0.74).clamp(480.0, 900.0);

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

  /// Whether the wide spotlight has room for its Up next column. Settled at
  /// layout, before the slide stack under it is built.
  bool _upNextVisible = false;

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
    _exitScale = Tween<double>(
      begin: 1,
      end: 1.2,
    ).animate(_transitionAnimation);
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

  void _playCurrent() {
    final onPlay = widget.onPlay;
    if (onPlay == null) return _activateCurrent();
    onPlay(widget.movies[_currentSlide]);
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
    final spotlightCard = widget.spotlight && !isDesktop;
    final double heroHeight;
    if (spotlightCard) {
      heroHeight = ((size.width - 32) * 0.8).clamp(260.0, 460.0);
    } else if (widget.spotlight) {
      heroHeight = ExploreCarousel.spotlightWideHeight(size);
    } else {
      heroHeight = size.height * (isDesktop ? 0.66 : 0.62);
    }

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
          child: spotlightCard
              ? _buildSpotlightCard(heroHeight)
              : RepaintBoundary(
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
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          _upNextVisible =
                              widget.spotlight &&
                              isDesktop &&
                              widget.movies.length > 1 &&
                              constraints.maxWidth >= _upNextMinWidth;
                          return _buildCarouselStack(
                            heroHeight,
                            isDesktop: isDesktop,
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

  /// The phone spotlight: the slides in an inset, rounded card under the
  /// page's top bar, and the pills centred under the card.
  Widget _buildSpotlightCard(double cardHeight) {
    const radius = BorderRadius.all(Radius.circular(28));
    return Padding(
      padding: EdgeInsets.fromLTRB(16, widget.topInset + 8, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: AnimatedContainer(
              duration: AppFocus.duration,
              foregroundDecoration: BoxDecoration(
                border: AppFocus.border(context, focused: _isFocusHighlighted),
                borderRadius: radius,
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: SizedBox(
                  height: cardHeight,
                  child: _buildCarouselStack(cardHeight, isDesktop: false),
                ),
              ),
            ),
          ),
          if (widget.movies.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: RepaintBoundary(child: _buildProgressIndicators()),
            ),
        ],
      ),
    );
  }

  /// The narrowest hero that holds the slide's text beside the Up next
  /// column.
  static const double _upNextMinWidth = 1000;
  static const double _upNextWidth = 340;

  /// The wide spotlight's Up next column: the slide on screen and the three
  /// after it. The one on screen is ringed and fills as it dwells; a click
  /// on another brings it up. Not focus stops, as the slide's buttons are
  /// not: a remote pages the carousel with Left and Right.
  Widget _buildUpNext() {
    final l10n = AppLocalizations.of(context)!;
    final n = widget.movies.length;
    final count = math.min(4, n);
    return ExcludeFocus(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.upNextInSpotlight,
            style: const TextStyle(
              color: _heroInk,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
            ),
          ),
          const SizedBox(height: 12),
          for (var k = 0; k < count; k++)
            Padding(
              key: ValueKey('upnext_${(_currentSlide + k) % n}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: _UpNextTile(
                movie: widget.movies[(_currentSlide + k) % n],
                active: k == 0,
                fill: _fillController,
                onTap: () => _startTransitionTo((_currentSlide + k) % n),
              ),
            ),
        ],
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

        // Story-style progress, in line with the slide's buttons. The row
        // lays out an invisible copy of the buttons ahead of the dots, so the
        // dots start where the real ones end in any language, while staying
        // out of the slide - which fades and scales on every change - and so
        // holding still while the slides cross.
        if (widget.movies.length > 1 && !widget.spotlight ||
            widget.spotlight && isDesktop && !_upNextVisible)
          Positioned(
            bottom: _contentBottomFor(isDesktop),
            left: _contentInset(isDesktop),
            right: _contentInset(isDesktop),
            child: Row(
              children: [
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: _buildActions(
                    widget.movies[_currentSlide],
                    isDesktop: isDesktop,
                  ),
                ),
                const SizedBox(width: 20),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RepaintBoundary(child: _buildProgressIndicators()),
                  ),
                ),
              ],
            ),
          ),

        if (_upNextVisible)
          Positioned(
            top: widget.topInset + 8,
            right: LayoutConstants.dashboardContentPadding,
            width: _upNextWidth,
            child: RepaintBoundary(child: _buildUpNext()),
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
                onTap: () => _startTransitionTo(entry.key),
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

          // 2.5. Fixed Bottom Feather (eased page transition scrim). Not in
          // the phone spotlight: a card has an edge of its own to end on.
          if (!widget.spotlight || isDesktop)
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
            right: _upNextVisible
                ? _upNextWidth + LayoutConstants.dashboardContentPadding + 40
                : _contentInset(isDesktop),
            bottom: _contentBottomFor(isDesktop),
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
  double _contentInset(bool isDesktop) => !isDesktop
      ? 20
      : widget.spotlight
      ? 40
      : LayoutConstants.dashboardContentPadding;

  /// Where the slide's buttons, and the progress beside them, sit above the
  /// hero's bottom edge.
  double _contentBottomFor(bool isDesktop) {
    if (widget.spotlight && !isDesktop) return 20;
    return 36 + widget.bottomOverlap;
  }

  /// The cream the hero's title is set in: the page's text colour, fixed,
  /// because the hero is always dark artwork under a scrim - on the light
  /// theme as well.
  static const Color _heroInk = Color(0xFFF5F1E8);

  Widget _buildCarouselContent({
    required bool isDesktop,
    required MultimediaItem movie,
    required ThemeData theme,
    required BuildContext context,
  }) {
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
    // One line under the title on the wide layout: year, kind, the first
    // genre and the source, the way a guide lists a programme.
    final meta = <String>[
      if (movie.year != null) '${movie.year}',
      ?type,
      if (genres.isNotEmpty) genres.first,
      if (provider != null && provider.isNotEmpty) provider,
    ];
    final metaStyle = TextStyle(
      color: _heroInk.withValues(alpha: 0.78),
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );

    if (widget.spotlight && isDesktop) {
      return _buildSpotlightContent(
        movie: movie,
        type: type,
        genres: genres,
        description: description,
      );
    }
    final phoneSpotlight = widget.spotlight;

    return Align(
      alignment: Alignment.bottomLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: isDesktop ? 720 : 620),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitle(
              title,
              isDesktop: isDesktop,
              fontSize: phoneSpotlight ? 30 : null,
            ),
            SizedBox(height: phoneSpotlight ? 10 : 12),
            if (isDesktop) ...[
              if (score != null && score > 0 || meta.isNotEmpty)
                Row(
                  children: [
                    if (score != null && score > 0) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 17,
                        color: Color(0xFFFEBD00),
                      ),
                      const SizedBox(width: 4),
                      Text(score.toStringAsFixed(1), style: metaStyle),
                      const SizedBox(width: 14),
                    ],
                    Flexible(
                      child: Text(
                        meta.join('   '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: metaStyle,
                      ),
                    ),
                  ],
                ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _heroInk.withValues(alpha: 0.8),
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
              ],
            ] else
              // The phone's meta as outlined chips under the title.
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if ((widget.sourceName ?? provider) case final source?
                      when source.isNotEmpty)
                    GlassTag(source, dot: theme.colorScheme.primary),
                  if (movie.year != null) GlassTag('${movie.year}'),
                  if (type != null) GlassTag(type),
                  if (genres.isNotEmpty) GlassTag(genres.first),
                ],
              ),
            if (phoneSpotlight && description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _heroInk.withValues(alpha: 0.82),
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ],
            SizedBox(height: isDesktop ? 22 : (phoneSpotlight ? 16 : 18)),
            _buildActions(movie, isDesktop: isDesktop),
          ],
        ),
      ),
    );
  }

  /// Play and, where offered, the My list toggle. Not focus stops: on a remote
  /// the carousel is one target, and Select on it is this Play. A slide's
  /// buttons come and go with the slide, and focus inside one would fall out
  /// of the page every five seconds.
  Widget _buildActions(MultimediaItem movie, {required bool isDesktop}) {
    final l10n = AppLocalizations.of(context)!;
    return ExcludeFocus(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomButton(
            isPrimary: true,
            onPressed: _playCurrent,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 22 : 24,
                vertical: isDesktop ? 14 : 12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.play_arrow_rounded, size: 26),
                  const SizedBox(width: 6),
                  Text(
                    l10n.play,
                    style: TextStyle(
                      fontSize: isDesktop ? 17 : 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.spotlight && isDesktop) ...[
            const SizedBox(width: 12),
            _HeroPillButton(
              icon: Icons.info_outline_rounded,
              label: l10n.moreInfo,
              onTap: _activateCurrent,
            ),
          ],
          if (widget.showListButton) ...[
            const SizedBox(width: 12),
            _ListButton(
              item: movie,
              size: isDesktop ? 52 : 48,
              labelled: widget.spotlight && isDesktop,
            ),
          ],
        ],
      ),
    );
  }

  /// The wide spotlight's text: the title, a row of chips, the synopsis,
  /// Play, More info and My list, and the source the title plays from.
  Widget _buildSpotlightContent({
    required MultimediaItem movie,
    required String? type,
    required List<String> genres,
    required String description,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final accent = Theme.of(context).colorScheme.primary;
    final score = movie.score;
    final rating = movie.contentRating?.trim() ?? '';
    final source = (widget.sourceName ?? movie.provider)?.trim() ?? '';
    return Align(
      alignment: Alignment.bottomLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitle(movie.title, isDesktop: true),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (score != null && score > 0)
                  _HeroChip(
                    score.toStringAsFixed(1),
                    icon: Icons.star_rounded,
                    iconColor: const Color(0xFFFEBD00),
                  ),
                if (movie.year != null) _HeroChip('${movie.year}'),
                if (type != null) _HeroChip(type),
                if (genres.isNotEmpty) _HeroChip(genres.first),
                if (rating.isNotEmpty) _HeroChip(rating),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _heroInk.withValues(alpha: 0.85),
                    fontSize: 16,
                    height: 1.5,
                    shadows: const [
                      Shadow(color: Colors.black54, blurRadius: 10),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            _buildActions(movie, isDesktop: true),
            if (source.isNotEmpty) ...[
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${l10n.availableOn}:',
                    style: TextStyle(
                      color: _heroInk.withValues(alpha: 0.7),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: GlassTag(source, dot: accent)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The title as the hero's headline: heavy, tight and in cream.
  Widget _buildTitle(String title, {bool isDesktop = false, double? fontSize}) {
    return Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: _heroInk,
        fontSize: fontSize ?? (isDesktop ? 60 : 38),
        fontWeight: FontWeight.w800,
        height: 1.04,
        letterSpacing: isDesktop ? -1.8 : -1.1,
        shadows: const [Shadow(color: Colors.black45, blurRadius: 18)],
      ),
    );
  }
}

/// The hero's My list toggle: the same library the details page bookmarks
/// into, keyed by the item's address.
class _ListButton extends ConsumerWidget {
  const _ListButton({
    required this.item,
    this.size = 48,
    this.labelled = false,
  });

  final MultimediaItem item;
  final double size;

  /// A pill with "My list" written on it instead of a round icon button.
  final bool labelled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inList = ref.watch(
      libraryProvider.select(
        (state) =>
            state is LibrarySuccess &&
            state.items.any((i) => i.url == item.url),
      ),
    );
    void toggle() {
      final library = ref.read(libraryProvider.notifier);
      if (inList) {
        library.removeItem(item.url);
      } else {
        library.addItem(item);
      }
    }

    final accent = Theme.of(context).colorScheme.primary;
    final l10n = AppLocalizations.of(context)!;
    if (labelled) {
      return _HeroPillButton(
        icon: inList ? Icons.check_rounded : Icons.add_rounded,
        iconColor: inList ? accent : null,
        label: inList ? l10n.inMyList : l10n.myList,
        onTap: toggle,
      );
    }
    return GlassCircleButton(
      size: size,
      icon: inList ? Icons.check_rounded : Icons.add_rounded,
      iconColor: inList ? accent : null,
      tooltip: l10n.library,
      onTap: toggle,
    );
  }
}

/// A secondary hero action: an outlined, translucent pill over the artwork.
class _HeroPillButton extends StatelessWidget {
  const _HeroPillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    const ink = _ExploreCarouselState._heroInk;
    return Material(
      color: Colors.black.withValues(alpha: 0.32),
      shape: StadiumBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: iconColor ?? ink),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A fact about the spotlight title (year, kind, rating) as an outlined chip.
class _HeroChip extends StatelessWidget {
  const _HeroChip(this.label, {this.icon, this.iconColor});

  final String label;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    const ink = _ExploreCarouselState._heroInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: iconColor ?? ink),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the wide spotlight's Up next column.
class _UpNextTile extends StatelessWidget {
  const _UpNextTile({
    required this.movie,
    required this.active,
    required this.fill,
    required this.onTap,
  });

  final MultimediaItem movie;
  final bool active;

  /// The dwell clock; the active row's bar fills with it.
  final Animation<double> fill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = _ExploreCarouselState._heroInk;
    final accent = Theme.of(context).colorScheme.primary;
    final url = movie.backdropImageUrl;
    final meta = movie.year?.toString() ?? '';
    const thumbWidth = 106.0;
    final track = Colors.white.withValues(alpha: 0.22);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          height: 76,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: active ? 0.58 : 0.40),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active ? accent : Colors.white.withValues(alpha: 0.10),
              width: active ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: thumbWidth,
                  height: double.infinity,
                  child: CachedNetworkImage(
                    imageUrl: url,
                    httpHeaders: artworkHeadersFor(url),
                    fit: BoxFit.cover,
                    memCacheWidth: ImageUtils.thumbDecodeWidth(
                      context,
                      thumbWidth,
                    ),
                    placeholder: (_, _) =>
                        const ColoredBox(color: Colors.black26),
                    errorWidget: (_, _, _) =>
                        const ColoredBox(color: Colors.black26),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movie.title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: SizedBox(
                              height: 4,
                              child: active
                                  ? AnimatedBuilder(
                                      animation: fill,
                                      builder: (context, _) =>
                                          LinearProgressIndicator(
                                            value: fill.value,
                                            backgroundColor: track,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  accent,
                                                ),
                                          ),
                                    )
                                  : ColoredBox(color: track),
                            ),
                          ),
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Text(
                            meta,
                            style: TextStyle(
                              color: ink.withValues(alpha: 0.7),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// A single progress dot whose width animates with spring physics.
///
/// When [isActive] toggles the dot springs between a small round dot and an
/// accent pill. The active pill also renders a fill driven by
/// [fillController] that grows from 0 % to 100 % over the auto-advance
/// interval. A pointer can pick a slide by its dot; a remote pages with Left
/// and Right, so the dots are not focus stops.
///
/// Each dot manages its own [AnimationController] for the spring width
/// transition - only two dots tick per toggle. The fill is a separate
/// [AnimatedBuilder] that exists only on the active dot, so per-frame fill
/// rebuilds are limited to exactly one dot.
class _ProgressDot extends StatefulWidget {
  final bool isActive;
  final AnimationController fillController;
  final VoidCallback onTap;

  const _ProgressDot({
    super.key,
    required this.isActive,
    required this.fillController,
    required this.onTap,
  });

  @override
  State<_ProgressDot> createState() => _ProgressDotState();
}

class _ProgressDotState extends State<_ProgressDot>
    with SingleTickerProviderStateMixin {
  static const double _activeWidth = 30.0;
  static const double _inactiveWidth = 8.0;
  static const double _height = 8.0;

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
    final accent = Theme.of(context).colorScheme.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        // A taller target than the dot itself, so it can be hit at all.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final width =
                  _inactiveWidth + (_activeWidth - _inactiveWidth) * t;

              return Container(
                width: width,
                height: _height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_height / 2),
                  color: widget.isActive
                      ? accent.withValues(alpha: 0.35)
                      : Colors.white.withValues(alpha: 0.38),
                ),
                child: widget.isActive
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(_height / 2),
                        child: AnimatedBuilder(
                          animation: widget.fillController,
                          builder: (context, _) {
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width:
                                    _activeWidth * widget.fillController.value,
                                height: _height,
                                color: accent,
                              ),
                            );
                          },
                        ),
                      )
                    : null,
              );
            },
          ),
        ),
      ),
    );
  }
}
