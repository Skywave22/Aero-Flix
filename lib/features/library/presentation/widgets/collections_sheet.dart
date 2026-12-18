import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entity/multimedia_item.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../library_collections_provider.dart';
import '../library_provider.dart';

/// Asks for a collection's name. Null when the viewer backs out.
Future<String?> askCollectionName(
  BuildContext context, {
  required String title,
  required String confirm,
  String initial = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _CollectionNameDialog(title: title, confirm: confirm, initial: initial),
  );
}

/// Which of the viewer's collections [item] is in, as a sheet of checkboxes,
/// with a new collection to start with it - from a held press in My list or
/// the details page's collections button.
///
/// [offerRemove] adds "Remove from My list", for My list itself; the details
/// page has its own toggle for that.
Future<void> showAddToCollectionSheet(
  BuildContext context,
  WidgetRef ref,
  MultimediaItem item, {
  bool offerRemove = false,
}) async {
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
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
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
                if (offerRemove)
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
  if (!context.mounted) return;
  switch (action) {
    case 'new':
      final name = await askCollectionName(
        context,
        title: l10n.newCollection,
        confirm: l10n.create,
      );
      if (name == null) return;
      await ref
          .read(libraryCollectionsProvider.notifier)
          .create(name, firstUrl: item.url);
    case 'remove':
      await ref.read(libraryProvider.notifier).removeItem(item.url);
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
