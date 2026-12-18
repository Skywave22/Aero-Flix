import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/storage_service.dart';

/// A named group of My list titles, made by the viewer: "Weekend binge",
/// "With family".
///
/// Holds title URLs rather than titles. My list stays the one place a title
/// lives, so removing it there takes it out of every collection on screen
/// without a second write; a URL left behind here is simply never matched.
class LibraryCollection {
  const LibraryCollection({
    required this.id,
    required this.name,
    this.urls = const [],
  });

  final String id;
  final String name;
  final List<String> urls;

  bool contains(String url) => urls.contains(url);

  LibraryCollection copyWith({String? name, List<String>? urls}) =>
      LibraryCollection(
        id: id,
        name: name ?? this.name,
        urls: urls ?? this.urls,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'urls': urls};

  static LibraryCollection? fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String || id.isEmpty) return null;
    final urls = json['urls'];
    return LibraryCollection(
      id: id,
      name: name,
      urls: urls is List
          ? [
              for (final u in urls)
                if (u is String) u,
            ]
          : const [],
    );
  }
}

final libraryCollectionsProvider =
    NotifierProvider<LibraryCollections, List<LibraryCollection>>(
      LibraryCollections.new,
    );

/// The viewer's collections, in the order they were made.
class LibraryCollections extends Notifier<List<LibraryCollection>> {
  /// Null where no storage is wired up - a widget test that fakes only the
  /// library. Collections then live for the session and are not saved.
  StorageService? _storage;

  @override
  List<LibraryCollection> build() {
    try {
      _storage = ref.read(storageServiceProvider);
      return [
        for (final json in _storage!.getLibraryCollections())
          ?LibraryCollection.fromJson(json),
      ];
    } catch (_) {
      _storage = null;
      return const [];
    }
  }

  Future<void> _save(List<LibraryCollection> next) async {
    state = next;
    await _storage?.setLibraryCollections([
      for (final collection in next) collection.toJson(),
    ]);
  }

  /// Makes an empty collection, or one holding [firstUrl], and returns its id.
  /// A blank name makes nothing and returns null.
  Future<String?> create(String name, {String? firstUrl}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    await _save([
      ...state,
      LibraryCollection(
        id: id,
        name: trimmed,
        urls: firstUrl == null ? const [] : [firstUrl],
      ),
    ]);
    return id;
  }

  Future<void> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _save([
      for (final c in state) c.id == id ? c.copyWith(name: trimmed) : c,
    ]);
  }

  Future<void> delete(String id) async {
    await _save([
      for (final c in state)
        if (c.id != id) c,
    ]);
  }

  /// Puts [url] in the collection, or takes it out if it is already there.
  Future<void> toggle(String id, String url) async {
    await _save([
      for (final c in state)
        if (c.id != id)
          c
        else
          c.copyWith(
            urls: c.contains(url)
                ? [
                    for (final u in c.urls)
                      if (u != url) u,
                  ]
                : [...c.urls, url],
          ),
    ]);
  }
}
