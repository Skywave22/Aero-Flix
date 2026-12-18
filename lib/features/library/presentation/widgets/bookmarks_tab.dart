import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/generated/app_localizations.dart';
import '../../../../core/domain/entity/multimedia_item.dart';
import '../../../../core/providers/device_info_provider.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/image_fallbacks.dart';
import '../../../../core/utils/layout_constants.dart';
import '../../../../core/utils/responsive_breakpoints.dart';
import '../../../../shared/widgets/aero_controls.dart';
import '../../../../shared/widgets/multimedia_card.dart';
import '../library_collections_provider.dart';
import '../library_provider.dart';

import '../library_state.dart';
import '../../../../shared/widgets/loading_indicator.dart';

/// Hands the D-pad highlight back to the cell a viewer opened, when they come
/// back to a lazily built collection — a grid, or a rail.
///
/// A route's focus scope remembers its own focused child, but that restoration
/// stops working the moment the collection rebuilds its cells while the viewer
/// is away: a bookmark toggled on the details page leaves the list one item
/// shorter, `SliverChildBuilderDelegate` sees a different [ValueKey] at that
/// index, the tile element is torn down and its [FocusNode] disposed, and the
/// next D-pad press starts from the top-left card.
///
/// The node lives here, owned by the collection's [State], so it outlives any
/// number of tile rebuilds. A per-tile node is disposed by the very rebuild it
/// would have to survive, and calling `requestFocus` on it afterwards throws.
/// One node, not one per cell: only one cell is ever the return target, and a
/// map keyed by item would have to be pruned on every list change.
///
/// Usage:
/// ```dart
/// late final _focusReturn = GridFocusReturn(onTargetChanged: () => setState(() {}));
/// // ... in the item builder:
/// Card(focusNode: _focusReturn.nodeFor(item.id), onTap: () => _open(item));
/// // ... after the push future completes, on a focus-driven device only:
/// _focusReturn.restoreTo(item.id);
/// ```
/// The cell must forward the node to whatever draws its focus ring
/// (`CardsWrapper` via `MultimediaCard.focusNode` here) and must not dispose
/// it: the node belongs to this object, which disposes it with the collection.
///
/// Nothing here is specific to bookmarks. Lift it into `lib/shared/widgets/`
/// as soon as a second collection needs it.
class GridFocusReturn {
  GridFocusReturn({required VoidCallback onTargetChanged, String? debugLabel})
    : _onTargetChanged = onTargetChanged,
      _node = FocusNode(debugLabel: debugLabel ?? 'GridFocusReturn');

  /// Rebuilds the collection so the target cell picks the node up. Normally
  /// `() => setState(() {})`.
  final VoidCallback _onTargetChanged;

  final FocusNode _node;

  /// Identity of the cell the highlight is owed to — an item id, a URL, any
  /// value that is stable across a rebuild. Never an index: an index is the
  /// one thing that moves when the list changes.
  Object? _target;

  bool _disposed = false;

  /// The node the cell identified by [id] should install, or null for every
  /// other cell.
  FocusNode? nodeFor(Object id) => _target == id ? _node : null;

  /// Aims at [id] and puts the highlight back on it after the next frame.
  ///
  /// Call it when the pushed route has been popped. A safe no-op when the cell
  /// is not there — scrolled out of the build, removed from the list, or
  /// disposed — all of which leave [FocusNode.context] null or unmounted.
  ///
  /// The null check is not decoration. `FocusNode.requestFocus` on a node with
  /// no parent does not fail loudly; it sets an internal
  /// `_requestFocusWhenReparented` flag and steals the highlight the instant
  /// that cell is built again, which on a grid is when the viewer scrolls past
  /// it long after they stopped caring.
  void restoreTo(Object id) {
    if (_disposed) return;
    _target = id;
    _onTargetChanged();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      final BuildContext? cell = _node.context;
      if (cell == null || !cell.mounted) return;
      if (!_node.canRequestFocus) return;
      _node.requestFocus();
    });
  }

  /// Call from the collection's `dispose`. The [_disposed] latch matters as
  /// much as the disposal: the viewer can leave the whole screen while a
  /// details page is open, and the pending post-frame callback would otherwise
  /// touch a dead node.
  void dispose() {
    _disposed = true;
    _node.dispose();
  }
}

class BookmarksTab extends ConsumerStatefulWidget {
  const BookmarksTab({super.key});

  @override
  ConsumerState<BookmarksTab> createState() => _BookmarksTabState();
}

class _BookmarksTabState extends ConsumerState<BookmarksTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final GridFocusReturn _focusReturn = GridFocusReturn(
    onTargetChanged: () {
      if (mounted) setState(() {});
    },
    debugLabel: 'bookmarks grid focus return',
  );

  /// The chip that is on: null is All, a [MultimediaContentType] is a kind,
  /// and a [String] is the id of one of the viewer's collections.
  Object? _selection;

  @override
  void dispose() {
    _focusReturn.dispose();
    super.dispose();
  }

  /// Whether this device draws a focus highlight worth putting back.
  ///
  /// The mobile operating systems, minus the leanback boxes and Apple TVs that
  /// run them without a touchscreen. `DeviceProfile.isTv` is the single
  /// authority for "this is a television"; window shape never reaches this
  /// decision, so a phone in landscape is still a phone.
  ///
  /// On a touchscreen nothing was visibly focused when the viewer tapped the
  /// poster, so restoring a ring would paint one they never asked for and give
  /// the next hardware key press a different starting point.
  bool get _restoresFocus {
    final platform = Theme.of(context).platform;
    final profile = ref.read(deviceProfileProvider).asData?.value;
    final isTouchDevice =
        (platform == TargetPlatform.android ||
            platform == TargetPlatform.iOS) &&
        profile?.isTv != true;
    return !isTouchDevice;
  }

  /// Opens a bookmark and, on the way back, puts the highlight where the
  /// viewer left it.
  ///
  /// The await is the mechanism: `push` completes when the details page is
  /// popped, which is the moment the viewer is looking at this grid again.
  Future<void> _openDetails(MultimediaItem item) async {
    await DetailsRoute($extra: DetailsRouteExtra(item: item))
        .push<void>(context);
    if (!mounted) return;
    if (!_restoresFocus) return;
    _focusReturn.restoreTo(item.url);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final libraryState = ref.watch(libraryProvider);
    final isLarge = context.isTabletOrLarger;
    final double totalHeight = isLarge ? 180.0 : 150.0;

    return switch (libraryState) {
      LibraryLoading() => const Center(child: AppLoadingIndicator()),
      LibraryError(message: final msg) => Center(child: Text(msg)),
      LibraryEmpty() => _buildEmpty(context),
      LibrarySuccess(items: final all) => _buildCollection(
        context,
        all,
        totalHeight,
      ),
    };
  }

  /// The chips - All, the kinds of title the library holds, the viewer's own
  /// collections and "New collection" - over the grid narrowed to the one
  /// that is on. Kind chips only appear when there is more than one kind: a
  /// choice that is already made is noise. The row itself always shows,
  /// because making a collection is always possible.
  Widget _buildCollection(
    BuildContext context,
    List<MultimediaItem> all,
    double totalHeight,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final collections = ref.watch(libraryCollectionsProvider);
    final present = {for (final item in all) item.contentType};
    final kinds = <(MultimediaContentType, String, IconData)>[
      (MultimediaContentType.movie, l10n.movies, Icons.movie_outlined),
      (MultimediaContentType.series, l10n.series, Icons.live_tv_outlined),
      (MultimediaContentType.anime, l10n.anime, Icons.animation_rounded),
      (
        MultimediaContentType.livestream,
        l10n.liveStreams,
        Icons.sensors_rounded,
      ),
    ].where((k) => present.contains(k.$1)).toList();
    final showKinds =
        kinds.length > 1 || (kinds.length == 1 && present.length > 1);

    // A chip whose kind or collection went away while it was on falls back
    // to All rather than leaving a choice behind that is gone.
    var selection = _selection;
    final MultimediaContentType? kind =
        selection is MultimediaContentType &&
            showKinds &&
            present.contains(selection)
        ? selection
        : null;
    final LibraryCollection? collection = selection is String
        ? collections.where((c) => c.id == selection).firstOrNull
        : null;
    if (kind == null && collection == null) selection = null;

    final items = kind != null
        ? all.where((i) => i.contentType == kind).toList()
        : collection != null
        ? all.where((i) => collection.contains(i.url)).toList()
        : all;

    final isDesktop = context.isDesktop;
    final double side = context.isTabletOrLarger
        ? LayoutConstants.dashboardContentPadding
        : LayoutConstants.spacingMd;

    final Widget body = items.isEmpty
        ? Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.collections_bookmark_outlined,
                    size: 56,
                    color: Theme.of(context).dividerColor,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.collectionEmptyHint,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          )
        : LayoutBuilder(
            builder: (context, constraints) => GridView.builder(
              padding: EdgeInsets.fromLTRB(
                side,
                LayoutConstants.spacingSm,
                side,
                LayoutConstants.shellBottomContentPadding(context),
              ),
              // Big 2:3 posters with the title under them: four across on a
              // desktop window (more only on a very wide one), three on a phone.
              gridDelegate: isDesktop
                  ? SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: ((constraints.maxWidth - 2 * side) / 330)
                          .floor()
                          .clamp(4, 6),
                      childAspectRatio: 2 / 3.3,
                      crossAxisSpacing: 40,
                      mainAxisSpacing: 28,
                    )
                  : SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: totalHeight,
                      childAspectRatio: 2 / 3.4,
                      crossAxisSpacing: LayoutConstants.spacingMd,
                      mainAxisSpacing: LayoutConstants.spacingMd,
                    ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return MultimediaCard(
                  key: ValueKey(item.url),
                  // Keyed by URL, not by index: the index is what moves when a
                  // bookmark is added or removed while the viewer is away.
                  focusNode: _focusReturn.nodeFor(item.url),
                  imageUrl:
                      AppImageFallbacks.poster(
                        item.posterUrl,
                        label: item.title,
                      ) ??
                      '',
                  title: item.title,
                  heroTag: 'lib_bookmark_${item.url}_$index',
                  onTap: () => _openDetails(item),
                  onLongPress: () => _showTitleSheet(item),
                );
              },
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          // Room below the chips for the focus ring, which paints outside
          // the chip and would be clipped by the list's viewport.
          height: 38 + LayoutConstants.spacingSm + 6,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(
              side,
              LayoutConstants.spacingSm,
              side,
              6,
            ),
            children: [
              AeroChip(
                label: l10n.all,
                height: 38,
                selected: selection == null,
                onTap: () => setState(() => _selection = null),
              ),
              if (showKinds)
                for (final (k, label, icon) in kinds) ...[
                  const SizedBox(width: LayoutConstants.spacingXs),
                  AeroChip(
                    label: label,
                    icon: icon,
                    height: 38,
                    selected: kind == k,
                    onTap: () => setState(() => _selection = k),
                  ),
                ],
              for (final c in collections) ...[
                const SizedBox(width: LayoutConstants.spacingXs),
                AeroChip(
                  label: c.name,
                  height: 38,
                  selected: collection?.id == c.id,
                  onTap: () => setState(() => _selection = c.id),
                  onLongPress: () => _showCollectionSheet(c),
                ),
              ],
              const SizedBox(width: LayoutConstants.spacingXs),
              AeroChip(
                label: l10n.newCollection,
                icon: Icons.add_rounded,
                height: 38,
                selected: false,
                onTap: _newCollection,
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  /// Asks for a name and makes the collection, then turns its chip on.
  Future<void> _newCollection({String? firstUrl}) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await _askName(
      title: l10n.newCollection,
      confirm: l10n.create,
    );
    if (name == null || !mounted) return;
    final id = await ref
        .read(libraryCollectionsProvider.notifier)
        .create(name, firstUrl: firstUrl);
    if (id != null && mounted && firstUrl == null) {
      setState(() => _selection = id);
    }
  }

  Future<String?> _askName({
    required String title,
    required String confirm,
    String initial = '',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _CollectionNameDialog(
        title: title,
        confirm: confirm,
        initial: initial,
      ),
    );
  }

  /// What a held press on a title offers: which collections it is in, a new
  /// one to start with it, and taking it off My list.
  Future<void> _showTitleSheet(MultimediaItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          final collections = ref.watch(libraryCollectionsProvider);
          final theme = Theme.of(context);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.7,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: Text(
                      l10n.addToCollection,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final c in collections)
                    CheckboxListTile(
                      value: c.contains(item.url),
                      title: Text(c.name),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      onChanged: (_) => ref
                          .read(libraryCollectionsProvider.notifier)
                          .toggle(c.id, item.url),
                    ),
                  ListTile(
                    leading: const Icon(Icons.add_rounded),
                    title: Text(l10n.newCollection),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    onTap: () => Navigator.of(sheetContext).pop('new'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.bookmark_remove_outlined),
                    title: Text(l10n.removeFromMyList),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    onTap: () => Navigator.of(sheetContext).pop('remove'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'new':
        await _newCollection(firstUrl: item.url);
      case 'remove':
        await ref.read(libraryProvider.notifier).removeItem(item.url);
    }
  }

  /// What a held press on a collection chip offers.
  Future<void> _showCollectionSheet(LibraryCollection collection) async {
    final l10n = AppLocalizations.of(context)!;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                collection.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(sheetContext).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.renameCollection),
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              onTap: () => Navigator.of(sheetContext).pop('rename'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: Text(l10n.deleteCollection),
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              onTap: () => Navigator.of(sheetContext).pop('delete'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (!mounted) return;
    final notifier = ref.read(libraryCollectionsProvider.notifier);
    switch (action) {
      case 'rename':
        final name = await _askName(
          title: l10n.renameCollection,
          confirm: l10n.save,
          initial: collection.name,
        );
        if (name != null) await notifier.rename(collection.id, name);
      case 'delete':
        await notifier.delete(collection.id);
        if (mounted && _selection == collection.id) {
          setState(() => _selection = null);
        }
    }
  }

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bookmark_outline_rounded,
            size: 64,
            color: Theme.of(context).dividerColor,
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context)!.libraryEmpty,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

/// Names a collection. Owns its text controller, so the controller lives
/// exactly as long as the dialog does.
class _CollectionNameDialog extends StatefulWidget {
  const _CollectionNameDialog({
    required this.title,
    required this.confirm,
    required this.initial,
  });

  final String title;
  final String confirm;
  final String initial;

  @override
  State<_CollectionNameDialog> createState() => _CollectionNameDialogState();
}

class _CollectionNameDialogState extends State<_CollectionNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: l10n.collectionName),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirm)),
      ],
    );
  }
}
