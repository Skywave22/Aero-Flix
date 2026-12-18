import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aeroflix/features/library/presentation/library_collections_provider.dart';

/// The viewer's My list collections, with no storage behind them: the
/// notifier then keeps them for the session, which is what a widget test that
/// fakes only the library relies on.
void main() {
  late ProviderContainer container;
  LibraryCollections notifier() =>
      container.read(libraryCollectionsProvider.notifier);
  List<LibraryCollection> state() => container.read(libraryCollectionsProvider);

  setUp(() => container = ProviderContainer());
  tearDown(() => container.dispose());

  test('starts empty without storage', () {
    expect(state(), isEmpty);
  });

  test('a blank name makes nothing', () async {
    expect(await notifier().create('   '), isNull);
    expect(state(), isEmpty);
  });

  test('create, toggle, rename and delete', () async {
    final id = await notifier().create(' Weekend binge ', firstUrl: 'u1');
    expect(id, isNotNull);
    expect(state().single.name, 'Weekend binge');
    expect(state().single.urls, ['u1']);

    await notifier().toggle(id!, 'u2');
    expect(state().single.urls, ['u1', 'u2']);
    await notifier().toggle(id, 'u1');
    expect(state().single.urls, ['u2']);

    await notifier().rename(id, 'With family');
    expect(state().single.name, 'With family');
    await notifier().rename(id, '');
    expect(state().single.name, 'With family', reason: 'blank is ignored');

    await notifier().delete(id);
    expect(state(), isEmpty);
  });

  test('round-trips through its stored shape and rejects junk', () {
    const c = LibraryCollection(id: 'a', name: 'A', urls: ['x']);
    final back = LibraryCollection.fromJson(c.toJson())!;
    expect(back.id, 'a');
    expect(back.name, 'A');
    expect(back.urls, ['x']);
    expect(LibraryCollection.fromJson({'name': 'no id'}), isNull);
    expect(
      LibraryCollection.fromJson({
        'id': 'b',
        'name': 'B',
        'urls': [1, 'y'],
      })!.urls,
      ['y'],
    );
  });
}
