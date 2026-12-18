import 'package:collection/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/tmdb_config.dart';
import '../../../core/utils/error_classification.dart';
import '../../settings/presentation/widgets/settings_dialogs.dart';
import '../../../shared/widgets/aero_controls.dart';
import '../../../shared/widgets/no_scrollbar_behavior.dart';
import '../data/explore_tmdb_provider.dart';
import '../data/explore_mode_provider.dart';
import 'anilist_explore_screen.dart';
import 'view_all_screen.dart';
import 'widgets/explore_carousel.dart';
import 'widgets/explore_header_bar.dart';
import 'widgets/media_horizontal_list.dart';
import 'widgets/unified_filter_dialog.dart';
import '../data/explore_filter_provider.dart';
import 'delegates/explore_search_delegate.dart';
import '../../../../core/utils/layout_constants.dart';
import '../../../../core/utils/responsive_breakpoints.dart';
import '../../../../core/providers/device_info_provider.dart';
import '../../../../shared/widgets/shimmer_placeholder.dart';
import '../../../../core/domain/entity/multimedia_item.dart';
import '../../addons/presentation/addons_screen.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../core/router/app_router.dart';

import 'dart:async';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen>
    with AutomaticKeepAliveClientMixin {
  late ScrollController _scrollController;
  final ValueNotifier<bool> _isScrolledNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<double> _appBarOpacityNotifier = ValueNotifier<double>(0);
  final ValueNotifier<bool> _showBottomFade = ValueNotifier(false);
  final FocusNode _firstActionFocusNode = FocusNode();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    // Track gradient edge hint visibility — fades away near the bottom.
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    final showFade = maxScroll > 0 && currentScroll < maxScroll - 10;
    if (showFade != _showBottomFade.value) {
      _showBottomFade.value = showFade;
    }

    // Both layouts fade the page colour in behind their header as the rows
    // scroll up under it: the phone's app bar, the wide floating header.
    final offset = _scrollController.offset * 0.8;
    final opacity = (offset / 300).clamp(0.0, 1.0);
    if (opacity != _appBarOpacityNotifier.value) {
      _appBarOpacityNotifier.value = opacity;
    }
    final isScrolled = _scrollController.offset > 200;
    if (isScrolled != _isScrolledNotifier.value) {
      _isScrolledNotifier.value = isScrolled;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _isScrolledNotifier.dispose();
    _appBarOpacityNotifier.dispose();
    _showBottomFade.dispose();
    _firstActionFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin

    final profile = ref.watch(deviceProfileProvider).asData?.value;
    // Use profile?.isLargeScreen so this matches AppScaffold's sidebar
    // decision even when the ExploreScreen's context width is narrowed
    // by the sidebar (e.g. iPad portrait). A television needs no clause of
    // its own: isLargeScreen already ORs in DeviceProfile.isTv, and 960 dp
    // clears the tablet breakpoint regardless.
    final isWidescreen =
        profile?.isLargeScreen == true || context.isTabletOrLarger;

    if (isWidescreen) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: _buildWidescreenBody(context),
      );
    }

    // Mobile layout: existing AppBar
    return ValueListenableBuilder<bool>(
      valueListenable: _isScrolledNotifier,
      builder: (context, isScrolled, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark;

        return Scaffold(
          backgroundColor: Theme.of(context)
              .scaffoldBackgroundColor, // Base background
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            systemOverlayStyle: overlayStyle,
            forceMaterialTransparency: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: ValueListenableBuilder<double>(
              valueListenable: _appBarOpacityNotifier,
              // See home_screen.dart for why we fade via color alpha rather
              // than Opacity — same saveLayer-per-frame issue.
              builder: (context, opacity, child) {
                return Container(
                  color: Theme.of(context).scaffoldBackgroundColor
                      .withValues(alpha: opacity),
                );
              },
            ),
            titleSpacing: 16,
            title: const Align(
              alignment: Alignment.centerLeft,
              child: ExploreModePill(),
            ),
            centerTitle: false,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Consumer(
                  builder: (context, ref, _) {
                    final l10n = AppLocalizations.of(context)!;
                    final isStremio =
                        ref.watch(exploreModeProvider) ==
                        ExploreModeType.stremio;
                    final filters = ref.watch(exploreFilterProvider);
                    final hasActiveFilter =
                        filters.selectedGenre != null ||
                        filters.selectedYear != null ||
                        filters.minRating != null;
                    return PillActionGroup(
                      actions: [
                        PillAction(
                          icon: isStremio
                              ? Icons.dashboard_customize_rounded
                              : Icons.tune_rounded,
                          tooltip: isStremio
                              ? l10n.addonSettings
                              : l10n.filters,
                          active: !isStremio && hasActiveFilter,
                          onTap: () {
                            if (isStremio) {
                              const AddonsRoute().go(context);
                            } else {
                              unawaited(
                                showDialog<void>(
                                  context: context,
                                  builder: (context) =>
                                      const UnifiedFilterDialog(),
                                ),
                              );
                            }
                          },
                        ),
                        PillAction(
                          icon: Icons.search_rounded,
                          tooltip: l10n.search,
                          focusNode: _firstActionFocusNode,
                          onTap: () => unawaited(showExploreSearch(context)),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          body: _withGradientEdgeHint(_buildActiveExploreBody(context)),
        );
      },
    );
  }

  Widget _buildActiveExploreBody(BuildContext context) {
    final mode = ref.watch(exploreModeProvider);
    switch (mode) {
      case ExploreModeType.movies:
        return _buildScrollView(context);
      case ExploreModeType.anime:
        return AnilistExploreScreen(
          scrollController: _scrollController,
          firstActionFocusNode: _firstActionFocusNode,
        );
      case ExploreModeType.stremio:
        return AddonCatalogsTabView(
          scrollController: _scrollController,
          firstActionFocusNode: _firstActionFocusNode,
        );
    }
  }

  Widget _buildWidescreenBody(BuildContext context) {
    // The header floats over the hero, which runs to the top of the window
    // (Home's arrangement). The body is told the header is there through its
    // top padding, so a page with no hero starts below it, not under it.
    final media = MediaQuery.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(top: ExploreHeaderBar.extent),
            ),
            child: _withGradientEdgeHint(_buildActiveExploreBody(context)),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _appBarOpacityNotifier,
            builder: (context, opacity, child) => ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor
                  .withValues(alpha: opacity),
              child: child,
            ),
            child: ExploreHeaderBar(searchFocusNode: _firstActionFocusNode),
          ),
        ),
      ],
    );
  }

  Widget _withGradientEdgeHint(Widget scrollView) {
    return Stack(
      children: [
        ScrollConfiguration(
          behavior: const NoScrollbarBehavior(),
          child: scrollView,
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 48, // Taller height for smoother blend
          child: ValueListenableBuilder<bool>(
            valueListenable: _showBottomFade,
            builder: (context, show, _) {
              if (!show) return const SizedBox.shrink();
              final surfaceColor = Theme.of(context).colorScheme.surface;
              return IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        surfaceColor.withValues(alpha: 0.0),
                        surfaceColor.withValues(alpha: 0.15),
                        surfaceColor.withValues(alpha: 0.45),
                        surfaceColor.withValues(alpha: 0.8),
                        surfaceColor,
                      ],
                      stops: const [0.0, 0.5, 0.75, 0.9, 1.0],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _refreshAll() {
    ref.invalidate(exploreHeroMovieProvider);
    ref.invalidate(trendingTVProvider);
    ref.invalidate(popularMoviesProvider);
    ref.invalidate(popularTVProvider);
    ref.invalidate(nowPlayingMoviesProvider);
    ref.invalidate(onTheAirTVProvider);
    ref.invalidate(topRatedMoviesProvider);
    ref.invalidate(topRatedTVProvider);
    ref.invalidate(airingTodayTVProvider);
    ref.invalidate(genresProvider);
  }

  Widget _buildScrollView(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (TmdbConfig.apiKey.isEmpty) {
      return _buildNeedsKeyOrErrorState(
        context,
        icon: Icons.vpn_key_rounded,
        title: 'TMDB API key needed',
        subtitle:
            'TMDB is used to discover movies and series on Explore. '
            'Please configure a free TMDB API key in Settings or Nuvio plugins.',
        showApiKeyButton: true,
      );
    }

    final heroMoviesAsync = ref.watch(exploreHeroMovieProvider);
    final trendingTVAsync = ref.watch(trendingTVProvider);
    final popularMoviesAsync = ref.watch(popularMoviesProvider);
    final popularTVAsync = ref.watch(popularTVProvider);
    final nowPlayingAsync = ref.watch(nowPlayingMoviesProvider);
    final onTheAirAsync = ref.watch(onTheAirTVProvider);
    final topRatedMoviesAsync = ref.watch(topRatedMoviesProvider);
    final topRatedTVAsync = ref.watch(topRatedTVProvider);
    final airingTodayAsync = ref.watch(airingTodayTVProvider);

    final allSections = [
      heroMoviesAsync,
      trendingTVAsync,
      popularMoviesAsync,
      popularTVAsync,
      nowPlayingAsync,
      onTheAirAsync,
      topRatedMoviesAsync,
      topRatedTVAsync,
      airingTodayAsync,
    ];

    final isAnyLoading = allSections.any((s) => s.isLoading);
    final isAllFailedOrEmpty =
        !isAnyLoading &&
        allSections.every((s) {
          if (s.hasError) return true;
          if (s.hasValue && (s.value?.isEmpty ?? true)) return true;
          return false;
        });

    if (isAllFailedOrEmpty) {
      final firstError = allSections.firstWhereOrNull((s) => s.hasError)?.error;
      final details = firstError?.toString();
      // A TMDB-key problem is a setup ask, not a dead site: name it as one
      // and the key button below is the obvious next step.
      final kind = details == null
          ? ContentErrorKind.empty
          : classifyContentError(details, noInternet: l10n.noInternetError);
      return _buildNeedsKeyOrErrorState(
        context,
        icon: Icons.cloud_off_rounded,
        title: switch (kind) {
          ContentErrorKind.setup => l10n.extensionNeedsSetup,
          ContentErrorKind.empty => l10n.noContentFromSite,
          _ => l10n.siteNotReachable,
        },
        subtitle: l10n.exploreLoadFailed,
        errorDetails: details,
        showApiKeyButton: true,
      );
    }

    final isNone = heroMoviesAsync.maybeWhen(
      data: (list) => list.isEmpty,
      error: (_, _) => true,
      orElse: () => false,
    );
    final topPadding = isNone
        ? (MediaQuery.paddingOf(context).top +
              (context.isTabletOrLarger ? 0 : kToolbarHeight))
        : 0.0;

    return RefreshIndicator(
      onRefresh: () async => _refreshAll(),
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          if (topPadding > 0)
            SliverToBoxAdapter(child: SizedBox(height: topPadding)),
          ..._buildContentSlivers(context).map((sliver) {
            return SliverSafeArea(
              top: false,
              bottom: false,
              left: true,
              right: true,
              sliver: sliver,
            );
          }),
        ],
      ),
    );
  }

  Widget _buildNeedsKeyOrErrorState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    String? errorDetails,
    bool showApiKeyButton = false,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 80, color: theme.colorScheme.error),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (errorDetails != null && errorDetails.isNotEmpty) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  errorDetails,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 32),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _refreshAll,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l10n.retry),
                ),
                if (showApiKeyButton)
                  ElevatedButton.icon(
                    onPressed: () => showTmdbApiKeyDialog(context, ref),
                    icon: const Icon(Icons.vpn_key_rounded),
                    label: const Text('TMDB API Key'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.secondaryContainer,
                      foregroundColor: theme.colorScheme.onSecondaryContainer,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContentSlivers(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return [
      SliverToBoxAdapter(
        child: Consumer(
          builder: (context, ref, _) {
            final heroMoviesAsync = ref.watch(exploreHeroMovieProvider);
            return switch (heroMoviesAsync) {
              AsyncData(:final value) =>
                value.isEmpty
                    ? const SizedBox.shrink()
                    : ExploreCarousel(
                        movies: value,
                        scrollController: _scrollController,
                        onNavigateUp: () =>
                            _firstActionFocusNode.requestFocus(),
                      ),
              AsyncLoading() => _buildCarouselShimmer(context),
              AsyncError() => Container(
                height: 500,
                margin: const EdgeInsets.only(
                  bottom: LayoutConstants.spacingLg,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context)!.couldNotLoadTrending,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            ref.invalidate(exploreHeroMovieProvider),
                        icon: const Icon(Icons.refresh),
                        label: Text(AppLocalizations.of(context)!.retry),
                      ),
                    ],
                  ),
                ),
              ),
            };
          },
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(popularMoviesProvider),
          l10n.popularMovies,
          ViewAllCategory.popularMovies,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(trendingTVProvider),
          'Trending TV Shows',
          ViewAllCategory.trendingTV,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(popularTVProvider),
          l10n.popularTVShows,
          ViewAllCategory.popularTV,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(nowPlayingMoviesProvider),
          l10n.newMovies,
          ViewAllCategory.nowPlayingMovies,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(onTheAirTVProvider),
          l10n.newTVShows,
          ViewAllCategory.onTheAirTV,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(topRatedMoviesProvider),
          l10n.featuredMovies,
          ViewAllCategory.topRatedMovies,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(topRatedTVProvider),
          l10n.featuredTVShows,
          ViewAllCategory.topRatedTV,
        ),
      ),

      SliverToBoxAdapter(
        child: _buildSection(
          context,
          ref.watch(airingTodayTVProvider),
          l10n.lastVideosTVShows,
          ViewAllCategory.airingTodayTV,
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.only(
          bottom: LayoutConstants.shellBottomContentPadding(context),
        ),
      ),
    ];
  }

  Widget _buildSection(
    BuildContext context,
    AsyncValue<List<MultimediaItem>> asyncValue,
    String title,
    ViewAllCategory category,
  ) {
    return switch (asyncValue) {
      AsyncData(:final value) =>
        value.isEmpty
            ? const SizedBox.shrink()
            : MediaHorizontalList(
                title: title,
                mediaList: value,
                category: category,
                heroTagPrefix: 'explore',
              ),
      AsyncLoading() => _buildListShimmer(context),
      AsyncError() => const SizedBox.shrink(),
    };
  }

  Widget _buildCarouselShimmer(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final heroHeight = size.height * 0.60;
    final isDesktop =
        size.width > LayoutConstants.exploreCarouselDesktopBreakpoint;

    if (isDesktop) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: LayoutConstants.dashboardContentPadding,
          vertical: LayoutConstants.spacingSm,
        ),
        child: SizedBox(
          height: heroHeight,
          width: double.infinity,
          child: ShimmerPlaceholder(borderRadius: 18),
        ),
      );
    } else {
      return SizedBox(
        height: heroHeight,
        width: double.infinity,
        child: ShimmerPlaceholder.rectangular(
          width: double.infinity,
          height: heroHeight,
          borderRadius: 0,
        ),
      );
    }
  }

  Widget _buildListShimmer(BuildContext context) {
    final isDesktop = context.isDesktop;
    final cardWidth = isDesktop ? 200.0 : 130.0;
    final imageHeight = cardWidth / (2 / 3);
    final listHeight = imageHeight + 40.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title Placeholder
        Padding(
          padding: EdgeInsets.fromLTRB(
            isDesktop
                ? LayoutConstants.dashboardContentPadding
                : LayoutConstants.spacingMd,
            LayoutConstants.spacingLg,
            isDesktop
                ? LayoutConstants.dashboardContentPadding
                : LayoutConstants.spacingMd,
            LayoutConstants.spacingSm,
          ),
          child: ShimmerPlaceholder.rectangular(
            width: 150,
            height: 24,
            borderRadius: 4,
          ),
        ),
        const SizedBox(height: LayoutConstants.spacingMd),
        // List Placeholder
        SizedBox(
          height: listHeight,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop
                  ? LayoutConstants.dashboardContentPadding
                  : LayoutConstants.spacingMd,
            ),
            scrollDirection: Axis.horizontal,
            itemCount: 10,
            separatorBuilder: (_, _) => SizedBox(
              width: isDesktop
                  ? LayoutConstants.spacingLg
                  : LayoutConstants.spacingSm,
            ),
            itemBuilder: (context, index) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerPlaceholder.rectangular(
                    width: cardWidth,
                    height: imageHeight,
                    borderRadius: 12,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
