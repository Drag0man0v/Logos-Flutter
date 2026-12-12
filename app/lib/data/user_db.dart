import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'repositories.dart';

// sql щоб створити таблицю saved (збережені цитати і нотатки)
const _createSaved = '''
CREATE TABLE saved(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  book_id INTEGER NOT NULL,
  chapter INTEGER NOT NULL,
  verse_from INTEGER NOT NULL,
  verse_to INTEGER NOT NULL,
  translation_id TEXT NOT NULL,
  text TEXT NOT NULL,
  note TEXT,
  color INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
)''';

// таблиця колекцій: id, назва, коли створена
const _createPlaylists = '''
CREATE TABLE IF NOT EXISTS playlists(
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL
)''';

// зв'язок "запис у колекції": пара (id колекції, id запису). пара не може повторюватись (primary key)
const _createPlaylistItems = '''
CREATE TABLE IF NOT EXISTS playlist_items(
  playlist_id INTEGER NOT NULL,
  saved_id INTEGER NOT NULL,
  PRIMARY KEY(playlist_id, saved_id)
)''';

// відкриває файл user.db (дані користувача). якщо файла нема то створює.
// version це версія схеми, при збільшенні запускається onUpgrade.
/// Відкриває user.db.
/// Версія 2: колір запису. Версія 3: колекції (playlists, playlist_items);
/// невикористана таблиця кешу читань (cache) видаляється.
Future<Database> openUserDatabase() async {
  final dir = await getDatabasesPath();
  return openDatabase(
    p.join(dir, 'user.db'),
    version: 3,
    // перший запуск: створюємо всі таблиці
    onCreate: (db, _) async {
      await db.execute(_createSaved);
      await db.execute(_createPlaylists);
      await db.execute(_createPlaylistItems);
    },
    // оновлення зі старих версій:
    // з 1 на 2 додали колір, з 2 на 3 додали колекції і прибрали таблицю cache (від orthocal, вона вже не треба)
    onUpgrade: (db, from, to) async {
      if (from < 2) {
        await db.execute(
            'ALTER TABLE saved ADD COLUMN color INTEGER NOT NULL DEFAULT 0');
      }
      if (from < 3) {
        await db.execute(_createPlaylists);
        await db.execute(_createPlaylistItems);
        await db.execute('DROP TABLE IF EXISTS cache');
      }
    },
  );
}

// реалізація UserRepository на sqlite. екрани її не бачать, тільки інтерфейс
/// Збережені цитати, нотатки й колекції на SQLite.
class SqfliteUserRepository implements UserRepository {
  SqfliteUserRepository(this._db);
  final Database _db;

  // orderBy: нові зверху, при однаковому часі більший id вище
  @override
  Future<List<SavedItem>> all() async {
    final r = await _db.query('saved', orderBy: 'created_at DESC, id DESC');
    return r.map(SavedItem.fromMap).toList();
  }

  @override
  Future<int> insert(SavedItem s) => _db.insert('saved', s.toMap());

  @override
  Future<void> update(SavedItem s) => _db.update(
      'saved', {'note': s.note, 'color': s.color},
      where: 'id = ?', whereArgs: [s.id]);

  // transaction щоб видалення з колекцій і самого запису пройшло разом, або нічого
  @override
  Future<void> delete(int id) => _db.transaction((txn) async {
        await txn.delete('playlist_items',
            where: 'saved_id = ?', whereArgs: [id]);
        await txn.delete('saved', where: 'id = ?', whereArgs: [id]);
      });

  @override
  Future<List<Playlist>> playlists() async {
    final r = await _db.query('playlists', orderBy: 'created_at, id');
    return r.map(Playlist.fromMap).toList();
  }

  @override
  Future<int> createPlaylist(String name, int createdAt) =>
      _db.insert('playlists', {'name': name, 'created_at': createdAt});

  @override
  Future<void> renamePlaylist(int id, String name) => _db.update(
      'playlists', {'name': name},
      where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> deletePlaylist(int id) => _db.transaction((txn) async {
        await txn.delete('playlist_items',
            where: 'playlist_id = ?', whereArgs: [id]);
        await txn.delete('playlists', where: 'id = ?', whereArgs: [id]);
      });

  // збираємо рядки таблиці в map: колекція -> набір записів
  @override
  Future<Map<int, Set<int>>> playlistItems() async {
    final r = await _db.query('playlist_items');
    final m = <int, Set<int>>{};
    for (final row in r) {
      (m[row['playlist_id'] as int] ??= <int>{}).add(row['saved_id'] as int);
    }
    return m;
  }

  // ConflictAlgorithm.ignore: якщо запис вже в колекції то нічого не робимо, помилки нема
  @override
  Future<void> setMembership(int playlistId, int savedId, bool member) async {
    if (member) {
      await _db.insert(
          'playlist_items', {'playlist_id': playlistId, 'saved_id': savedId},
          conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await _db.delete('playlist_items',
          where: 'playlist_id = ? AND saved_id = ?',
          whereArgs: [playlistId, savedId]);
    }
  }
}
