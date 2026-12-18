import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:collection/collection.dart';

import '../downloaded_file_provider.dart';

import 'package:aeroflix/core/domain/entity/multimedia_item.dart';
import 'package:aeroflix/core/storage/history_repository.dart';
import 'package:aeroflix/core/utils/layout_constants.dart';
import 'package:aeroflix/shared/widgets/custom_widgets.dart';

import '../details_controller.dart';

import 'package:aeroflix/core/extensions/extension_manager.dart';
import 'package:aeroflix/core/services/download_service.dart';

import '../download_launcher.dart';
import 'download_progress_dialog.dart';
import 'download_management_dialog.dart';
import 'episode_card.dart';
import '../../../../shared/focus/app_focus.dart';
import '../../../../shared/widgets/aero_controls.dart';

import 'package:aeroflix/core/providers/device_info_provider.dart';
import 'package:aeroflix/core/utils/responsive_breakpoints.dart';
import 'package:aeroflix/features/library/presentation/library_provider.dart';
import 'package:aeroflix/features/library/presentation/widgets/collections_sheet.dart';
import 'package:aeroflix/features/library/presentation/library_state.dart';
import 'package:aeroflix/l10n/generated/app_localizations.dart';

/// A season chip's label: the extension's own name for the season when it
/// gave one (CloudStream's `SeasonData`), else "Season N".
String seasonChipLabel(
  AppLocalizations l10n,
  int season,
  List<SeasonName>? names,
) {
  final named = names?.firstWhereOrNull((s) => s.season == season);
  final name = named?.name?.trim();
  if (named == null || name == null || name.isEmpty) {
    return l10n.seasonWithNumber(named?.displaySeason ?? season);
  }
  final number = named.displaySeason;
  return number == null ? name : l10n.seasonNumberAndName(number, name);
}

class DetailsSeasonListWrapper extends ConsumerWidget {
  const DetailsSeasonListWrapper({
    super.key,
    required this.itemUrl,
    this.inline = false,
  });
  final String itemUrl;

  /// Wraps the chips instead of scrolling them: the wide episode header lays
  /// them out in a row of its own controls, where a fixed-height list would
  /// need a width it is not given.
  final bool inline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seasonMap = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.seasonMap),
    );
    if (seasonMap.keys.length <= 1) return const SizedBox.shrink();

    final selectedSeason = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.selectedSeason),
    );
    final seasonNames = ref.watch(
      detailsControllerProvider(itemUrl)
          .select((s) => s.details.value?.seasonNames),
    );
    final seasons = seasonMap.keys.toList()..sort();
    final l10n = AppLocalizations.of(context)!;

    Widget chip(int s) => AeroChip(
      label: seasonChipLabel(l10n, s, seasonNames),
      selected: s == selectedSeason,
      height: inline ? 40 : 36,
      onTap: () =>
          ref.read(detailsControllerProvider(itemUrl).notifier).setSeason(s),
    );

    if (inline) {
      return Wrap(
        spacing: LayoutConstants.spacingXs,
        runSpacing: LayoutConstants.spacingXs,
        children: [for (final s in seasons) chip(s)],
      );
    }

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: 2),
        itemCount: seasons.length,
        separatorBuilder: (_, _) =>
            const SizedBox(width: LayoutConstants.spacingXs),
        itemBuilder: (context, index) => chip(seasons[index]),
      ),
    );
  }
}

class DetailsActionButtons extends HookConsumerWidget {
  final MultimediaItem item;
  final MultimediaItem? details;
  final String itemUrl;
  final bool vertical;

  /// The My list toggle, laid in the row beside Download - see
  /// [DetailsListButton]. A slot rather than built here, so these buttons
  /// keep needing nothing but the details they play.
  final Widget? listButton;

  /// The trailer, beside My list - see [DetailsTrailerButton]. Left out when
  /// the title has none.
  final Widget? trailerButton;

  const DetailsActionButtons({
    super.key,
    required this.item,
    required this.details,
    required this.itemUrl,
    this.vertical = false,
    this.listButton,
    this.trailerButton,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyRepo = ref.watch(historyRepositoryProvider);
    final targetEpisode = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.targetEpisode),
    );
    final isLaunching = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.isLaunching),
    );
    final isMovie = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.isMovie),
    );
    final seasonMap = ref.watch(
      detailsControllerProvider(itemUrl).select((s) => s.seasonMap),
    );
    final isSingleSeason = seasonMap.keys.length <= 1;

    final playFocusNode = useFocusNode();
    final isTv = ref.watch(deviceProfileProvider).asData?.value.isTv ?? false;
    final isMobile = context.isMobile;

    // A phone's pills share one row with the round trailer button, so they
    // lean on the button's own side padding rather than adding more.
    final btnPadding = EdgeInsets.symmetric(
      vertical: isMobile
          ? LayoutConstants.spacingSm
          : LayoutConstants.spacingMd,
      horizontal: isMobile ? 0 : LayoutConstants.spacingMd,
    );

    final pos = targetEpisode != null
        ? historyRepo.getEpisodePosition(
            targetEpisode.url,
            mainUrl: item.url,
            season: targetEpisode.season,
            episode: targetEpisode.episode,
          )
        : historyRepo.getPosition(item.url);
    final dur = targetEpisode != null
        ? historyRepo.getEpisodeDuration(
            targetEpisode.url,
            mainUrl: item.url,
            season: targetEpisode.season,
            episode: targetEpisode.episode,
          )
        : historyRepo.getDuration(item.url);

    final l10n = AppLocalizations.of(context)!;
    final bool isResuming = pos > 5000;

    String playLabel = isResuming ? l10n.resume : l10n.play;
    if (targetEpisode != null && !isMovie) {
      if (isSingleSeason) {
        playLabel = l10n.playEpisodeOnly(playLabel, targetEpisode.episode);
      } else {
        playLabel = l10n.playEpisode(
          playLabel,
          targetEpisode.season,
          targetEpisode.episode,
        );
      }
    }

    final playBtn = CustomButton(
      isPrimary: true,
      focusNode: playFocusNode,
      autofocus: true,
      onPressed:
          (details != null &&
              details!.episodes != null &&
              details!.episodes!.isNotEmpty)
          ? () async {
              await ref
                  .read(detailsControllerProvider(item.url).notifier)
                  .handlePlayPress(context, details!);

              // Phase 10 Fix: TV Focus restoration on return from player
              if (context.mounted && isTv) {
                playFocusNode.requestFocus();
              }
            }
          : null,
      child: Padding(
        // The one bright pill on the page, a little wider than the others.
        padding: isMobile
            ? btnPadding
            : btnPadding.copyWith(left: 28, right: 32),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: isLaunching
              ? [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: LayoutConstants.spacingXs),
                  Text(AppLocalizations.of(context)!.resolving),
                ]
              : [
                  const Icon(Icons.play_arrow_rounded),
                  const SizedBox(width: LayoutConstants.spacingXs),
                  Text(playLabel),
                ],
        ),
      ),
    );

    // Download feature: single-target VOD content. A movie is one downloadable
    // title however many entries its provider puts in `episodes` - some return
    // none at all, some return one per mirror - so gate on the controller's
    // `isMovie` verdict as well as the one-episode series case. `details`
    // resolves a frame or more after the item is handed to us, so fall back to
    // whatever episodes the item already carries.
    final isLivestream = item.contentType == MultimediaContentType.livestream;
    final episodeList = details?.episodes ?? item.episodes;
    final showDownload =
        !isLivestream &&
        (isMovie || (episodeList != null && episodeList.length == 1));

    final episodeUrl =
        details?.episodes?.firstOrNull?.url ??
        item.episodes?.firstOrNull?.url ??
        item.url;
    final activeDownloads = ref.watch(activeDownloadsProvider);
    final isDownloading = activeDownloads.contains(episodeUrl);
    final progressMap = ref.watch(downloadProgressProvider);
    final downloadProgressData =
        progressMap[episodeUrl] ?? progressMap[item.url];
    final downloadProgress = downloadProgressData?.progress ?? 0.0;

    final downloadedFile = ref.watch(downloadedFilesProvider)[episodeUrl];

    // Check for downloaded file on load
    useEffect(() {
      if (details != null && !isDownloading) {
        Future.microtask(() {
          ref
              .read(downloadedFilesProvider.notifier)
              .checkFile(
                details!,
                episode: details?.episodes?.firstWhereOrNull(
                  (e) => e.url == episodeUrl,
                ),
              );
        });
      }
      return null;
    }, [details, episodeUrl, isDownloading]);

    final downloadBtn = !showDownload
        ? const SizedBox.shrink()
        : downloadedFile != null
        ? CustomButton(
            isPrimary: false,
            isOutlined: true,
            onPressed: () {
              DownloadManagementDialog.show(
                context,
                details ?? item,
                downloadedFile,
                episode: details?.episodes?.firstWhereOrNull(
                  (e) => e.url == episodeUrl,
                ),
              );
            },
            child: Padding(
              padding: btnPadding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.download_done_sharp, color: Colors.green),
                  const SizedBox(width: LayoutConstants.spacingXs),
                  Text(AppLocalizations.of(context)!.downloaded),
                ],
              ),
            ),
          )
        : CustomButton(
            isPrimary: false,
            isOutlined: true,
            onPressed: isDownloading
                ? () => DownloadProgressDialog.show(
                    context,
                    details?.title ?? item.title,
                    episodeUrl,
                  )
                : () {
                    ref
                        .read(downloadLauncherProvider)
                        .launch(
                          context,
                          details ?? item,
                          episodeUrl: episodeUrl,
                        );
                  },
            child: Padding(
              padding: btnPadding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: isDownloading
                    ? [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child:
                              downloadProgressData?.status == TaskStatus.paused
                              ? Icon(
                                  Icons.pause_rounded,
                                  size: 18,
                                  color: Theme.of(context).colorScheme.primary,
                                )
                              : CircularProgressIndicator(
                                  value: downloadProgress > 0
                                      ? downloadProgress
                                      : null,
                                  strokeWidth: 2,
                                ),
                        ),
                        const SizedBox(width: LayoutConstants.spacingXs),
                        Text(
                          downloadProgressData?.status == TaskStatus.paused
                              ? AppLocalizations.of(context)!.paused
                              : downloadProgress > 0
                              ? '${(downloadProgress * 100).toInt()}%'
                              : AppLocalizations.of(context)!.starting,
                        ),
                      ]
                    : [
                        const Icon(Icons.download_rounded),
                        const SizedBox(width: LayoutConstants.spacingXs),
                        Text(AppLocalizations.of(context)!.download),
                      ],
              ),
            ),
          );

    Widget progressWidget = const SizedBox.shrink();
    if (pos > 0 && dur > 0 && !isLivestream) {
      final progress = (pos / dur).clamp(0.0, 1.0);
      progressWidget = Padding(
        padding: const EdgeInsets.only(bottom: 16.0, left: 8.0, right: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(100), // Stadium style
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.1),
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 14,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  "${AppLocalizations.of(context)!.percentWatched((progress * 100).toInt())}${!isMovie && targetEpisode != null ? (isSingleSeason ? ' • E${targetEpisode.episode}' : ' • S${targetEpisode.season} E${targetEpisode.episode}') : ''}",
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // A phone: Play across the width, the rest in a row under it, halves of
    // it. Wider: one row of pills, each as wide as its label.
    // Filing a title into a collection only means something once it is in
    // My list, which is where collections draw their titles from.
    // Only asked where the button could show: these buttons otherwise need
    // nothing but the details they play.
    final inList =
        listButton != null &&
        !isMobile &&
        ref.watch(
          libraryProvider.select(
            (state) =>
                state is LibrarySuccess &&
                state.items.any((i) => i.url == item.url),
          ),
        );
    final secondary = <Widget>[
      ?listButton,
      ?trailerButton,
      // A phone's row has no room for a fourth button; there the In My list
      // pill opens the same sheet instead - see [DetailsListButton].
      if (inList) DetailsCollectionsButton(item: item),
      if (showDownload) downloadBtn,
    ];
    final Widget actionRow;
    if (isMobile) {
      actionRow = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          playBtn,
          if (secondary.isNotEmpty) ...[
            const SizedBox(height: LayoutConstants.spacingSm),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, button) in secondary.indexed) ...[
                    if (i > 0) const SizedBox(width: LayoutConstants.spacingSm),
                    // The trailer is a round icon on a phone, as wide as it
                    // is tall; the labelled pills share the rest.
                    if (button is DetailsTrailerButton)
                      button
                    else
                      Expanded(child: button),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    } else {
      actionRow = Align(
        alignment: Alignment.centerLeft,
        child: Wrap(
          spacing: LayoutConstants.spacingSm,
          runSpacing: LayoutConstants.spacingSm,
          children: [playBtn, ...secondary],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [progressWidget, actionRow],
    );
  }
}

/// The details page's My list toggle: an outlined pill that says which way it
/// goes - add, or already in and tap to take out.
class DetailsListButton extends ConsumerWidget {
  const DetailsListButton({super.key, required this.item});

  final MultimediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final inList = ref.watch(
      libraryProvider.select(
        (state) =>
            state is LibrarySuccess &&
            state.items.any((i) => i.url == item.url),
      ),
    );
    final isMobile = context.isMobile;
    return CustomButton(
      isPrimary: false,
      isOutlined: true,
      onPressed: () {
        final library = ref.read(libraryProvider.notifier);
        if (!inList) {
          library.addItem(item);
        } else if (isMobile) {
          // No room for a collections button beside this one on a phone, so
          // In My list opens the sheet: its collections, and Remove.
          showAddToCollectionSheet(context, ref, item, offerRemove: true);
        } else {
          library.removeItem(item.url);
        }
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: isMobile
              ? LayoutConstants.spacingSm
              : LayoutConstants.spacingMd,
          horizontal: isMobile ? 0 : LayoutConstants.spacingMd,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              inList ? Icons.check_rounded : Icons.add_rounded,
              color: inList ? Theme.of(context).colorScheme.primary : null,
            ),
            const SizedBox(width: LayoutConstants.spacingXs),
            Flexible(
              child: Text(
                inList ? l10n.inMyList : l10n.myList,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Files the title into the viewer's My list collections - see
/// [showAddToCollectionSheet]. A round icon, built on wide layouts only; a
/// phone reaches the same sheet from the In My list pill.
class DetailsCollectionsButton extends ConsumerWidget {
  const DetailsCollectionsButton({super.key, required this.item});

  final MultimediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    void open() => showAddToCollectionSheet(context, ref, item);
    // Round, so the row of pills still fits on one line beside it.
    return Tooltip(
      message: l10n.addToCollection,
      child: CustomButton(
        isPrimary: false,
        isOutlined: true,
        shape: const CircleBorder(),
        onPressed: open,
        child: const SizedBox(
          width: 24,
          height: 52,
          child: Icon(Icons.playlist_add_rounded),
        ),
      ),
    );
  }
}

/// Opens the title's first trailer, the way the trailers row does: in
/// whatever app plays that link. A labelled pill on a wide layout; a round
/// icon button beside the pills on a phone.
class DetailsTrailerButton extends StatelessWidget {
  const DetailsTrailerButton({super.key, required this.trailers});

  final List<Trailer> trailers;

  Future<void> _open() async {
    final uri = Uri.tryParse(trailers.first.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (context.isMobile) {
      return Tooltip(
        message: l10n.trailer,
        child: CustomButton(
          isPrimary: false,
          isOutlined: true,
          shape: const CircleBorder(),
          onPressed: _open,
          child: const SizedBox(
            width: 24,
            height: 40,
            child: Icon(Icons.movie_creation_outlined, size: 20),
          ),
        ),
      );
    }
    return CustomButton(
      isPrimary: false,
      isOutlined: true,
      onPressed: _open,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: LayoutConstants.spacingMd,
          horizontal: LayoutConstants.spacingMd,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.movie_creation_outlined),
            const SizedBox(width: LayoutConstants.spacingXs),
            Text(l10n.trailer),
          ],
        ),
      ),
    );
  }
}

class SliverDetailsDesktopEpisodeGrid extends ConsumerWidget {
  final MultimediaItem parentItem;
  final String itemUrl;
  final bool isMovie;

  const SliverDetailsDesktopEpisodeGrid({
    super.key,
    required this.parentItem,
    required this.itemUrl,
    required this.isMovie,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isMovie) return const SliverToBoxAdapter(child: SizedBox.shrink());

    final detailsState = ref.watch(detailsControllerProvider(itemUrl));
    var episodes = detailsState.seasonMap[detailsState.selectedSeason] ?? [];

    if (episodes.isEmpty) {
      // Still loading or already reported as an error: nothing to add here.
      // Loaded with nothing to list: say so — with the source's own reason
      // when it gave one — instead of a greyed-out Play and no explanation.
      if (detailsState.details.isLoading || detailsState.details.hasError) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final l10n = AppLocalizations.of(context)!;
      final failure = parentItem.episodesError;
      final hasFailure = failure != null && failure.isNotEmpty;
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: LayoutConstants.spacingMd,
          ),
          child: Text(
            hasFailure ? l10n.errorPrefix(failure) : l10n.noEpisodesFound,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: hasFailure
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final hasDub = episodes.any((e) => e.dubStatus == DubStatus.dubbed);
    final hasSub = episodes.any((e) => e.dubStatus == DubStatus.subbed);
    final isMixed = hasDub && hasSub;

    // Apply Language Filter
    if (isMixed && detailsState.selectedDubStatus != DubStatus.none) {
      episodes = episodes
          .where((e) => e.dubStatus == detailsState.selectedDubStatus)
          .toList();
    }

    // Apply Batching (FIRST)
    const int batchSize = 20;
    final int start = detailsState.selectedRangeIndex * batchSize;
    final int end = (start + batchSize).clamp(0, episodes.length);
    List<Episode> displayedEpisodes = episodes.sublist(start, end);

    // Apply Sorting (SECOND - only on the batch)
    if (!detailsState.isAscending) {
      displayedEpisodes = displayedEpisodes.reversed.toList();
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: LayoutConstants.spacingMd),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 12,
              children: [
                Text(
                  AppLocalizations.of(context)!.episodes,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                DetailsEpisodeFilterBar(
                  itemUrl: itemUrl,
                  totalEpisodes: episodes.length,
                  batchSize: batchSize,
                ),
              ],
            ),
          ),
        ),
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final double crossAxisExtent = constraints.crossAxisExtent;
            final int crossAxisCount = (crossAxisExtent / 480).ceil().clamp(
              1,
              5,
            );
            final int rowCount = (displayedEpisodes.length / crossAxisCount)
                .ceil();

            return SliverList.separated(
              itemCount: rowCount,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, rowIndex) {
                final int startIndex = rowIndex * crossAxisCount;
                final int endIndex = (startIndex + crossAxisCount).clamp(
                  0,
                  displayedEpisodes.length,
                );
                final rowEpisodes = displayedEpisodes.sublist(
                  startIndex,
                  endIndex,
                );

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < crossAxisCount; i++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              left: i == 0 ? 0 : 8,
                              right: i == crossAxisCount - 1 ? 0 : 8,
                            ),
                            child: i < rowEpisodes.length
                                ? EpisodeCard(
                                    episode: rowEpisodes[i],
                                    parentItem: parentItem,
                                  ) as Widget
                                : const SizedBox.shrink(),
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class SliverDetailsEpisodeList extends ConsumerStatefulWidget {
  final MultimediaItem parentItem;
  final String itemUrl;
  final bool isMovie;

  const SliverDetailsEpisodeList({
    super.key,
    required this.parentItem,
    required this.itemUrl,
    required this.isMovie,
  });

  @override
  ConsumerState<SliverDetailsEpisodeList> createState() =>
      _SliverDetailsEpisodeListState();
}

class _SliverDetailsEpisodeListState
    extends ConsumerState<SliverDetailsEpisodeList> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  MultimediaItem get parentItem => widget.parentItem;
  String get itemUrl => widget.itemUrl;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isMovie) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final detailsState = ref.watch(detailsControllerProvider(itemUrl));
    var episodes = detailsState.seasonMap[detailsState.selectedSeason] ?? [];

    if (episodes.isEmpty) {
      // Still loading or already reported as an error: nothing to add here.
      // Loaded with nothing to list: say so — with the source's own reason
      // when it gave one — instead of a greyed-out Play and no explanation.
      if (detailsState.details.isLoading || detailsState.details.hasError) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      final l10n = AppLocalizations.of(context)!;
      final failure = parentItem.episodesError;
      final hasFailure = failure != null && failure.isNotEmpty;
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: LayoutConstants.spacingMd,
          ),
          child: Text(
            hasFailure ? l10n.errorPrefix(failure) : l10n.noEpisodesFound,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: hasFailure
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final hasDub = episodes.any((e) => e.dubStatus == DubStatus.dubbed);
    final hasSub = episodes.any((e) => e.dubStatus == DubStatus.subbed);
    final isMixed = hasDub && hasSub;

    // Apply Language Filter
    if (isMixed && detailsState.selectedDubStatus != DubStatus.none) {
      episodes = episodes
          .where((e) => e.dubStatus == detailsState.selectedDubStatus)
          .toList();
    }

    // Apply Batching (FIRST). A search looks through the whole season, as on
    // the wide layout: typing "48" finds episode 48 wherever it is.
    const int batchSize = 20;
    List<Episode> displayedEpisodes;
    if (_query.trim().isNotEmpty) {
      displayedEpisodes = DetailsDesktopEpisodeColumn.matching(
        episodes,
        _query,
      );
    } else {
      final int start = detailsState.selectedRangeIndex * batchSize;
      final int end = (start + batchSize).clamp(0, episodes.length);
      displayedEpisodes = episodes.sublist(start.clamp(0, end), end);
    }

    // Apply Sorting (SECOND - only on the batch)
    if (!detailsState.isAscending) {
      displayedEpisodes = displayedEpisodes.reversed.toList();
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: LayoutConstants.spacingMd),
            // The wide layout's header, stacked: how many there are, the
            // order spelled out, and a search under them.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 12,
                  children: [
                    Text(
                      AppLocalizations.of(context)!
                          .episodeCountLabel(episodes.length),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    DetailsEpisodeFilterBar(
                      itemUrl: itemUrl,
                      totalEpisodes: episodes.length,
                      batchSize: batchSize,
                      labelledSort: true,
                    ),
                  ],
                ),
                const SizedBox(height: LayoutConstants.spacingSm),
                _EpisodeSearchField(
                  controller: _search,
                  hint: AppLocalizations.of(context)!.searchEpisodes,
                  onChanged: (value) => setState(() => _query = value),
                ),
              ],
            ),
          ),
        ),
        SliverList.separated(
          itemCount: displayedEpisodes.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final ep = displayedEpisodes[index];
            return EpisodeCard(episode: ep, parentItem: parentItem) as Widget;
          },
        ),
      ],
    );
  }
}

class DetailsEpisodeFilterBar extends ConsumerStatefulWidget {
  final String itemUrl;
  final int totalEpisodes;
  final int batchSize;

  const DetailsEpisodeFilterBar({
    super.key,
    required this.itemUrl,
    required this.totalEpisodes,
    required this.batchSize,
    this.labelledSort = false,
  });

  /// Spells the order out - "Oldest first" - instead of the bare arrows; the
  /// wide header has the room, and a TV viewer cannot hover for a tooltip.
  final bool labelledSort;

  @override
  ConsumerState<DetailsEpisodeFilterBar> createState() =>
      _DetailsEpisodeFilterBarState();
}

class _DetailsEpisodeFilterBarState
    extends ConsumerState<DetailsEpisodeFilterBar> {
  final FocusNode _dropdownFocusNode = FocusNode();

  @override
  void dispose() {
    _dropdownFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detailsState = ref.watch(detailsControllerProvider(widget.itemUrl));
    final int selectedIndex = detailsState.selectedRangeIndex;
    final bool isAscending = detailsState.isAscending;
    final DubStatus selectedDub = detailsState.selectedDubStatus;

    final allEpisodes =
        detailsState.seasonMap[detailsState.selectedSeason] ?? [];
    final hasDub = allEpisodes.any((e) => e.dubStatus == DubStatus.dubbed);
    final hasSub = allEpisodes.any((e) => e.dubStatus == DubStatus.subbed);
    final isMixed = hasDub && hasSub;

    final filteredEpisodes = (isMixed && selectedDub != DubStatus.none)
        ? allEpisodes.where((e) => e.dubStatus == selectedDub).toList()
        : allEpisodes;

    final int batchCount = (filteredEpisodes.length / widget.batchSize).ceil();

    return SizedBox(
      height: 40,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isMixed) ...[
            _buildLanguageToggle(context, selectedDub),
            const SizedBox(width: 8),
          ],
          if (filteredEpisodes.length > widget.batchSize) ...[
            ListenableBuilder(
              listenable: _dropdownFocusNode,
              builder: (context, _) {
                final isFocused = showFocusIndicator(
                  context,
                  _dropdownFocusNode.hasFocus,
                );
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isFocused ? Colors.white : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: DropdownButton<int>(
                      focusNode: _dropdownFocusNode,
                      value: selectedIndex,
                      dropdownColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHigh,
                      underline: const SizedBox(),
                      elevation: 4,
                      borderRadius: BorderRadius.circular(12),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      items: List.generate(batchCount, (index) {
                        final start = index * widget.batchSize + 1;
                        final end = ((index + 1) * widget.batchSize).clamp(
                          1,
                          filteredEpisodes.length,
                        );
                        return DropdownMenuItem(
                          value: index,
                          child: Text("$start-$end"),
                        );
                      }),
                      onChanged: (val) {
                        if (val != null) {
                          ref
                              .read(
                                detailsControllerProvider(widget.itemUrl)
                                    .notifier,
                              )
                              .setRangeIndex(val);
                        }
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
          Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(
                  widget.labelledSort ? 20 : 10,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(
                  widget.labelledSort ? 20 : 10,
                ),
                onTap: () => ref
                    .read(detailsControllerProvider(widget.itemUrl).notifier)
                    .toggleSort(),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.labelledSort ? 14 : 10,
                  ),
                  child: widget.labelledSort
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.swap_vert_rounded,
                              size: 20,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isAscending
                                  ? AppLocalizations.of(context)!
                                        .episodesOldestFirst
                                  : AppLocalizations.of(context)!
                                        .episodesNewestFirst,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ],
                        )
                      : Icon(
                          Icons.swap_vert_rounded,
                          size: 22,
                          color: isAscending
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageToggle(BuildContext context, DubStatus selected) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LanguageButton(
            label: AppLocalizations.of(context)!.sub,
            isSelected: selected == DubStatus.subbed,
            onTap: () => ref
                .read(detailsControllerProvider(widget.itemUrl).notifier)
                .setDubStatus(DubStatus.subbed),
          ),
          const SizedBox(width: 4),
          _LanguageButton(
            label: AppLocalizations.of(context)!.dub,
            isSelected: selected == DubStatus.dubbed,
            onTap: () => ref
                .read(detailsControllerProvider(widget.itemUrl).notifier)
                .setDubStatus(DubStatus.dubbed),
          ),
        ],
      ),
    );
  }
}

class _LanguageButton extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_LanguageButton> createState() => _LanguageButtonState();
}

class _LanguageButtonState extends State<_LanguageButton> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final showFocus = showFocusIndicator(context, _isFocused);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onFocusChange: (hasFocus) => setState(() => _isFocused = hasFocus),
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? Theme.of(context).colorScheme.primary
                      .withValues(alpha: 40 / 255)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: showFocus
                  ? AppFocus.ringColor(context)
                  : (widget.isSelected
                        ? Theme.of(context).colorScheme.primary
                              .withValues(alpha: 80 / 255)
                        : Colors.transparent),
              width: showFocus ? AppFocus.ringWidth : 1,
            ),
          ),
          child: Text(
            widget.label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: widget.isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: widget.isSelected
                  ? FontWeight.bold
                  : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }
}

class DetailsChip extends StatelessWidget {
  final String label;

  const DetailsChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(fontWeight: FontWeight.w500),
      ),
    );
  }
}

class DetailsProviderChip extends ConsumerWidget {
  final String providerName;

  const DetailsProviderChip({super.key, required this.providerName});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool isDebug = false;
    String displayName = providerName;
    try {
      final manager = ref.read(extensionManagerProvider.notifier);
      // An item can outlive the extension that produced it (library, history,
      // a deep link), so "no such provider" is an ordinary state, not an
      // error. firstWhere would throw StateError out of build on every frame
      // for those items; the try/catch below already swallowed it, but only
      // after paying for the throw and logging it once per rebuild.
      final p = manager.getAllProviders().firstWhereOrNull(
        (p) => p.packageName == providerName || p.name == providerName,
      );
      if (p != null) {
        displayName = p.name;
        isDebug = p.isDebug;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('DetailsProviderChip.build: $e');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
            Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.extension_rounded,
            size: 14,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 4),
          Text(
            displayName.toUpperCase(),
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
          if (isDebug) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'DEBUG',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Non-sliver desktop episode grid for use inside [DetailsDesktopHero]'s
/// [SingleChildScrollView]: a header with the episode count, the season
/// chips, the order and a search field, over a grid of up to three columns.
class DetailsDesktopEpisodeColumn extends ConsumerStatefulWidget {
  final MultimediaItem parentItem;
  final String itemUrl;
  final bool isMovie;

  const DetailsDesktopEpisodeColumn({
    super.key,
    required this.parentItem,
    required this.itemUrl,
    required this.isMovie,
  });

  /// Width a grid cell needs before another column fits; the grid never goes
  /// past [maxColumns], so a TV gets three roomy cards a row, not five cramped
  /// ones.
  static const double minCellWidth = 360;
  static const int maxColumns = 3;

  /// The episodes in [episodes] whose name contains [query], or whose number
  /// is [query] - "12" finds episode 12 whatever it is called. Blank finds all.
  static List<Episode> matching(List<Episode> episodes, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return episodes;
    final number = int.tryParse(q);
    return episodes
        .where(
          (e) =>
              (number != null && e.episode == number) ||
              e.name.toLowerCase().contains(q),
        )
        .toList();
  }

  @override
  ConsumerState<DetailsDesktopEpisodeColumn> createState() =>
      _DetailsDesktopEpisodeColumnState();
}

class _DetailsDesktopEpisodeColumnState
    extends ConsumerState<DetailsDesktopEpisodeColumn> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isMovie) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final detailsState = ref.watch(detailsControllerProvider(widget.itemUrl));
    var episodes = detailsState.seasonMap[detailsState.selectedSeason] ?? [];

    if (episodes.isEmpty) {
      // Same message as the phone layout: loaded, nothing to list, and the
      // source's own reason when it gave one.
      if (detailsState.details.isLoading || detailsState.details.hasError) {
        return const SizedBox.shrink();
      }
      final failure = widget.parentItem.episodesError;
      final hasFailure = failure != null && failure.isNotEmpty;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A season with nothing in it still needs the way to the others.
          DetailsSeasonListWrapper(itemUrl: widget.itemUrl, inline: true),
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: LayoutConstants.spacingMd,
            ),
            child: Text(
              hasFailure ? l10n.errorPrefix(failure) : l10n.noEpisodesFound,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: hasFailure
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      );
    }

    final hasDub = episodes.any((e) => e.dubStatus == DubStatus.dubbed);
    final hasSub = episodes.any((e) => e.dubStatus == DubStatus.subbed);
    final isMixed = hasDub && hasSub;

    // Apply Language Filter
    if (isMixed && detailsState.selectedDubStatus != DubStatus.none) {
      episodes = episodes
          .where((e) => e.dubStatus == detailsState.selectedDubStatus)
          .toList();
    }

    // A search looks through the whole season, not the 20 the range picker
    // is showing: the viewer typing "48" wants episode 48 wherever it is.
    const int batchSize = 20;
    List<Episode> displayedEpisodes;
    if (_query.trim().isNotEmpty) {
      displayedEpisodes = DetailsDesktopEpisodeColumn.matching(
        episodes,
        _query,
      );
    } else {
      final int start = detailsState.selectedRangeIndex * batchSize;
      final int end = (start + batchSize).clamp(0, episodes.length);
      displayedEpisodes = episodes.sublist(start.clamp(0, end), end);
    }

    if (!detailsState.isAscending) {
      displayedEpisodes = displayedEpisodes.reversed.toList();
    }

    final theme = Theme.of(context);
    final title = Text(
      l10n.episodeCountLabel(episodes.length),
      style: theme.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
    );
    final controls = Wrap(
      spacing: LayoutConstants.spacingXs,
      runSpacing: LayoutConstants.spacingXs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DetailsSeasonListWrapper(itemUrl: widget.itemUrl, inline: true),
        DetailsEpisodeFilterBar(
          itemUrl: widget.itemUrl,
          totalEpisodes: episodes.length,
          batchSize: batchSize,
          labelledSort: true,
        ),
      ],
    );
    final search = _EpisodeSearchField(
      controller: _search,
      hint: l10n.searchEpisodes,
      onChanged: (value) => setState(() => _query = value),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: LayoutConstants.spacingMd),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900) {
                return Row(
                  children: [
                    title,
                    const SizedBox(width: LayoutConstants.spacingMd),
                    Expanded(child: controls),
                    const SizedBox(width: LayoutConstants.spacingMd),
                    SizedBox(width: 300, child: search),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: LayoutConstants.spacingSm),
                  controls,
                  const SizedBox(height: LayoutConstants.spacingSm),
                  search,
                ],
              );
            },
          ),
        ),
        if (displayedEpisodes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: LayoutConstants.spacingMd,
            ),
            child: Text(
              l10n.noEpisodesFound,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final int crossAxisCount =
                  (constraints.maxWidth /
                          DetailsDesktopEpisodeColumn.minCellWidth)
                      .floor()
                      .clamp(1, DetailsDesktopEpisodeColumn.maxColumns);
              final int rowCount = (displayedEpisodes.length / crossAxisCount)
                  .ceil();

              return Column(
                children: List.generate(rowCount, (rowIndex) {
                  final int startIndex = rowIndex * crossAxisCount;
                  final int endIndex = (startIndex + crossAxisCount).clamp(
                    0,
                    displayedEpisodes.length,
                  );
                  final rowEpisodes = displayedEpisodes.sublist(
                    startIndex,
                    endIndex,
                  );

                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: rowIndex < rowCount - 1 ? 14 : 0,
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < crossAxisCount; i++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: i == 0 ? 0 : 7,
                                  right: i == crossAxisCount - 1 ? 0 : 7,
                                ),
                                child: i < rowEpisodes.length
                                    ? EpisodeCard(
                                        episode: rowEpisodes[i],
                                        parentItem: widget.parentItem,
                                      ) as Widget
                                    : const SizedBox.shrink(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              );
            },
          ),
      ],
    );
  }
}

/// The episode grid's search: a pill field on the surface, as in the header.
class _EpisodeSearchField extends StatelessWidget {
  const _EpisodeSearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(LayoutConstants.radiusPill),
      borderSide: BorderSide(color: cs.outlineVariant),
    );
    return SizedBox(
      height: 44,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: TextStyle(color: cs.onSurface, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
            filled: true,
            fillColor: cs.surfaceContainer,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 20,
              color: cs.onSurfaceVariant,
            ),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    color: cs.onSurfaceVariant,
                    tooltip: MaterialLocalizations.of(context)
                        .deleteButtonTooltip,
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: cs.primary, width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
}
