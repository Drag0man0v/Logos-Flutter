import 'package:logos_reader/data/downloads.dart';
import 'package:logos_reader/data/models.dart';
import 'package:logos_reader/data/repositories.dart';

/// Фейкова база текстів у пам'яті — доводить, що UI/логіка не залежать від SQLite.
class FakeTextsRepository extends TextsRepository {
  @override
  Future<List<Book>> books() async => const [
        Book(19, 'PSA', 'Псалми', 'OT'),
        Book(43, 'JHN', 'Від Йоана', 'NT'),
      ];

  @override
  Future<List<Translation>> translations() async => const [
        Translation('mt', 'Масоретський', 'MT', 'masoretic'),
        Translation('lx', 'Септуагінта', 'LXX', 'lxx'),
      ];

  @override
  Future<int> chapterCount(int bookId) async => bookId == 19 ? 151 : 21;

  @override
  Future<Map<int, String>> chapter(String tid, int bookId, int chapter) async {
    if (bookId == 19) {
      // «псалом N» у кожному перекладі має власну позначку з номером глави
      // 30 віршів, щоб перевіряти й зсув віршів усередині псалмів (див. psalms.dart)
      return {for (var v = 1; v <= 30; v++) v: '$tid-psalm-$chapter-v$v'};
    }
    return {16: '$tid-john-$chapter-v16'};
  }
}

class FakeUserRepository implements UserRepository {
  final _items = <SavedItem>[];
  final _lists = <Playlist>[];
  final _members = <int, Set<int>>{};
  var _nextId = 1;
  var _nextListId = 1;

  @override
  Future<List<SavedItem>> all() async => List.of(_items.reversed);

  @override
  Future<int> insert(SavedItem s) async {
    final id = _nextId++;
    _items.add(SavedItem(
      id: id,
      bookId: s.bookId,
      chapter: s.chapter,
      verseFrom: s.verseFrom,
      verseTo: s.verseTo,
      translationId: s.translationId,
      text: s.text,
      note: s.note,
      color: s.color,
      createdAt: s.createdAt,
    ));
    return id;
  }

  @override
  Future<void> update(SavedItem s) async {
    final i = _items.indexWhere((e) => e.id == s.id);
    if (i >= 0) _items[i] = s;
  }

  @override
  Future<void> delete(int id) async {
    _items.removeWhere((e) => e.id == id);
    for (final m in _members.values) {
      m.remove(id);
    }
  }

  @override
  Future<List<Playlist>> playlists() async => List.of(_lists);

  @override
  Future<int> createPlaylist(String name, int createdAt) async {
    final id = _nextListId++;
    _lists.add(Playlist(id, name, createdAt));
    return id;
  }

  @override
  Future<void> renamePlaylist(int id, String name) async {
    final i = _lists.indexWhere((p) => p.id == id);
    if (i >= 0) _lists[i] = Playlist(id, name, _lists[i].createdAt);
  }

  @override
  Future<void> deletePlaylist(int id) async {
    _lists.removeWhere((p) => p.id == id);
    _members.remove(id);
  }

  @override
  Future<Map<int, Set<int>>> playlistItems() async =>
      {for (final e in _members.entries) e.key: Set.of(e.value)};

  @override
  Future<void> setMembership(int playlistId, int savedId, bool member) async {
    final m = _members.putIfAbsent(playlistId, () => <int>{});
    member ? m.add(savedId) : m.remove(savedId);
  }
}

/// Завантажені переклади в пам'яті.
class FakeDownloads extends DownloadedTexts {
  final _tr = <Translation>[];
  final _verses = <String, Map<(int, int), Map<int, String>>>{};

  @override
  Future<List<Book>> books() async => const [];
  @override
  Future<List<Translation>> translations() async => installed();
  @override
  Future<List<Translation>> installed() async => List.of(_tr);

  @override
  Future<int> chapterCount(int bookId) async {
    var max = 0;
    for (final byBook in _verses.values) {
      for (final k in byBook.keys) {
        if (k.$1 == bookId && k.$2 > max) max = k.$2;
      }
    }
    return max;
  }

  @override
  Future<Map<int, String>> chapter(String tid, int bookId, int chapter) async =>
      Map.of(_verses[tid]?[(bookId, chapter)] ?? const {});

  @override
  Future<void> install(Translation t, String language, List<RemoteVerse> verses) async {
    _tr.removeWhere((x) => x.id == t.id);
    _tr.add(t);
    final m = <(int, int), Map<int, String>>{};
    for (final v in verses) {
      (m[(v.book, v.chapter)] ??= {})[v.verse] = v.text;
    }
    _verses[t.id] = m;
  }

  @override
  Future<void> uninstall(String id) async {
    _tr.removeWhere((x) => x.id == id);
    _verses.remove(id);
  }
}

/// Каталог для тестів: один переклад із двома віршами (один — не канонічний).
class FakeCatalog implements TranslationCatalog {
  @override
  Future<List<RemoteTranslation>> list() async =>
      const [RemoteTranslation('XYZ', 'Тестовий', 'Ukrainian')];

  @override
  Future<List<RemoteVerse>> download(String code) async => const [
        RemoteVerse(43, 3, 16, 'Так'),
        RemoteVerse(99, 1, 1, 'не канонічна книга'),
      ];
}
