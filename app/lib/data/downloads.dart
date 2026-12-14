import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'repositories.dart';

// до id завантажених перекладів додаємо "dl-", щоб не збігались з вбудованими
/// Префікс id завантажених перекладів (щоб не збігалися з вбудованими).
const kDownloadedPrefix = 'dl-';

// коди перекладів які вже є в застосунку, їх не пропонуємо качати вдруге.
// у репозиторії вбудований тільки Куліш (UKRK, суспільне надбання); Огієнко, Хоменко й
// Турконяк тут не вбудовані, тож їх можна завантажити з bolls.life на свій пристрій
/// Переклади, які вже вбудовані в застосунок (демобаза: Куліш, 1903):
/// їх не пропонуємо завантажувати вдруге.
const kBundledCodes = {'UKRK'};

// переклад з сервера (ще не завантажений): код, назва, мова
/// Переклад, який пропонує сервіс.
class RemoteTranslation {
  const RemoteTranslation(this.code, this.name, this.language);
  final String code; // коротка назва в сервісі, напр. UBIO
  final String name;
  final String language;
}

// один вірш з сервера: книга, глава, вірш, текст
/// Один вірш із сервісу (нумерація книг 1–66 як у нашій базі).
class RemoteVerse {
  const RemoteVerse(this.book, this.chapter, this.verse, this.text);
  final int book;
  final int chapter;
  final int verse;
  final String text;
}

// інтерфейс: де брати переклади. зараз bolls.life, але сервіс можна замінити (є фейк для тестів)
/// Звідки беруться переклади для завантаження. Сервіс можна замінити
/// (інший сайт, файл), не чіпаючи екрани.
abstract class TranslationCatalog {
  Future<List<RemoteTranslation>> list();
  Future<List<RemoteVerse>> download(String code);
}

// інтерфейс для завантажених перекладів на телефоні.
// вміє читати тексти (як TextsRepository) і ще встановити/видалити переклад.
/// Завантажені переклади на пристрої. Читання текстів — як у TextsRepository
/// (книг не віддає: список книг веде вбудована база).
abstract class DownloadedTexts extends TextsRepository {
  Future<List<Translation>> installed();
  // поставити переклад на телефон (замінює якщо вже був)
  Future<void> install(Translation t, String language, List<RemoteVerse> verses);
  // видалити переклад з телефона
  Future<void> uninstall(String id);
}

// ---------- Розбір відповідей сервісу (чисті функції, є тести) ----------

// число може прийти як число або як рядок, тому пробуємо обидва
int? _asInt(Object? o) =>
    o is int ? o : (o is num ? o.toInt() : int.tryParse('$o'));

// чистить текст вірша від html: <br>, <i>, номери стронга <S>, &nbsp; і таке. тести є в test/download_test.dart
/// Прибирає розмітку з тексту вірша: <S>номери Стронга</S>, <br>, <i>…</i>, &nbsp;.
String cleanVerseText(String s) {
  final t = s
      .replaceAll(RegExp(r'<S>.*?</S>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

// розбирає список перекладів з сервера. вміє два види: мови зі списками і просто плаский список
/// Список перекладів. Приймає і «мови зі списками перекладів», і плаский список.
List<RemoteTranslation> parseTranslationList(Object? json) {
  final out = <RemoteTranslation>[];
  void add(Object? m, String lang) {
    if (m is! Map) return;
    final code = m['short_name'];
    if (code is! String || code.isEmpty) return;
    final name = m['full_name'];
    out.add(RemoteTranslation(code, name is String && name.isNotEmpty ? name : code, lang));
  }

  void fromGroup(String lang, Object? translations) {
    if (translations is List) {
      for (final t in translations) {
        add(t, lang);
      }
    }
  }

  if (json is List) {
    for (final e in json) {
      if (e is Map && e['translations'] is List) {
        fromGroup('${e['language'] ?? ''}', e['translations']);
      } else {
        add(e, e is Map ? '${e['language'] ?? ''}' : '');
      }
    }
  } else if (json is Map) {
    for (final e in json.entries) {
      fromGroup('${e.key}', e.value);
    }
  }
  return out;
}

// розбирає файл перекладу. сміття і порожні вірші пропускає
/// Вірші перекладу: список об'єктів {book, chapter, verse, text}.
List<RemoteVerse> parseVerses(Object? json) {
  Iterable<Object?> items = const [];
  if (json is List) {
    items = json;
  } else if (json is Map) {
    for (final v in json.values) {
      if (v is List) {
        items = v;
        break;
      }
    }
  }
  final out = <RemoteVerse>[];
  for (final e in items) {
    if (e is! Map) continue;
    final b = _asInt(e['book']);
    final c = _asInt(e['chapter']);
    final v = _asInt(e['verse']);
    final t = e['text'];
    if (b == null || c == null || v == null || t is! String) continue;
    final text = cleanVerseText(t);
    if (text.isEmpty) continue;
    out.add(RemoteVerse(b, c, v, text));
  }
  return out;
}

// окрема функція щоб jsonDecode міг працювати в іншому потоці (compute)
Object? _decodeJson(String s) => jsonDecode(s);

// справжній каталог: ходить на bolls.life по https (dart:io HttpClient)
/// Сервіс bolls.life (https://bolls.life/api): список перекладів і файл
/// перекладу цілком (/static/translations/<КОД>.json).
class BollsCatalog implements TranslationCatalog {
  BollsCatalog({this.base = 'https://bolls.life'});
  final String base;

  // качає json: таймаут, перевірка коду відповіді (має бути 200). розбір великого файла в іншому потоці щоб інтерфейс не гальмував
  Future<Object?> _getJson(String path) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse('$base$path'));
      final resp = await req.close().timeout(const Duration(seconds: 120));
      if (resp.statusCode != 200) {
        throw HttpException('сервер відповів ${resp.statusCode}', uri: req.uri);
      }
      final body = await utf8.decodeStream(resp);
      return compute(_decodeJson, body); // великий файл — розбираємо окремо від інтерфейсу
    } finally {
      client.close();
    }
  }

  @override
  Future<List<RemoteTranslation>> list() async => parseTranslationList(
      await _getJson('/static/bolls/app/views/languages.json'));

  @override
  Future<List<RemoteVerse>> download(String code) async => parseVerses(
      await _getJson('/static/translations/${Uri.encodeComponent(code)}.json'));
}

// ---------- Сховище завантажених перекладів (SQLite) ----------

// зберігає завантажені переклади в окремому файлі downloads.db
class SqfliteDownloads extends DownloadedTexts {
  SqfliteDownloads._(this._db);
  final Database _db;

  // відкриває downloads.db, при першому запуску створює дві таблиці: переклади і вірші
  static Future<SqfliteDownloads> open() async {
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'downloads.db'),
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE dl_translations(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            short TEXT NOT NULL,
            versification TEXT NOT NULL,
            lang TEXT NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE dl_verses(
            translation_id TEXT NOT NULL,
            book_id INTEGER NOT NULL,
            chapter INTEGER NOT NULL,
            verse INTEGER NOT NULL,
            text TEXT NOT NULL,
            PRIMARY KEY(translation_id, book_id, chapter, verse)
          ) WITHOUT ROWID''');
      },
    );
    return SqfliteDownloads._(db);
  }

  // книг не віддаємо, список книг веде вбудована база
  @override
  Future<List<Book>> books() async => const [];

  @override
  Future<List<Translation>> translations() => installed();

  @override
  Future<List<Translation>> installed() async {
    final r = await _db.query('dl_translations',
        columns: ['id', 'name', 'short', 'versification'], orderBy: 'rowid');
    return r.map(Translation.fromMap).toList();
  }

  @override
  Future<int> chapterCount(int bookId) async {
    final r = await _db.rawQuery(
        'SELECT MAX(chapter) AS c FROM dl_verses WHERE book_id = ?', [bookId]);
    return (r.first['c'] as int?) ?? 0;
  }

  @override
  Future<Map<int, String>> chapter(String tid, int bookId, int chapter) async {
    final r = await _db.query(
      'dl_verses',
      columns: ['verse', 'text'],
      where: 'translation_id = ? AND book_id = ? AND chapter = ?',
      whereArgs: [tid, bookId, chapter],
      orderBy: 'verse',
    );
    return {for (final m in r) m['verse'] as int: m['text'] as String};
  }

  // стираємо старе (якщо було), потім одним batch в одній transaction пишемо всі вірші, це швидко
  @override
  Future<void> install(Translation t, String language, List<RemoteVerse> verses) =>
      _db.transaction((txn) async {
        await txn.delete('dl_verses', where: 'translation_id = ?', whereArgs: [t.id]);
        await txn.delete('dl_translations', where: 'id = ?', whereArgs: [t.id]);
        await txn.insert('dl_translations', {
          'id': t.id,
          'name': t.name,
          'short': t.short,
          'versification': t.versification,
          'lang': language,
        });
        final batch = txn.batch();
        for (final v in verses) {
          batch.insert(
              'dl_verses',
              {
                'translation_id': t.id,
                'book_id': v.book,
                'chapter': v.chapter,
                'verse': v.verse,
                'text': v.text,
              },
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await batch.commit(noResult: true);
      });

  // видаляє переклад і всі його вірші разом (transaction)
  @override
  Future<void> uninstall(String id) => _db.transaction((txn) async {
        await txn.delete('dl_verses', where: 'translation_id = ?', whereArgs: [id]);
        await txn.delete('dl_translations', where: 'id = ?', whereArgs: [id]);
      });
}

// склеює вбудовану базу і завантажені переклади в одне.
// екрани бачать один TextsRepository і не знають звідки текст.
/// Вбудована база + завантажені переклади як одне ціле для екранів.
class CompositeTextsRepository extends TextsRepository {
  CompositeTextsRepository(this._base, this._extra);
  final TextsRepository _base;
  final DownloadedTexts _extra;

  @override
  Future<List<Book>> books() => _base.books();

  @override
  Future<List<Translation>> translations() async =>
      [...await _base.translations(), ...await _extra.installed()];

  @override
  Future<int> chapterCount(int bookId) async {
    final a = await _base.chapterCount(bookId);
    final b = await _extra.chapterCount(bookId);
    return a > b ? a : b;
  }

  // дивимось чи переклад завантажений: тоді читаємо з downloads, інакше з вбудованої
  @override
  Future<Map<int, String>> chapter(String tid, int bookId, int chapter) async {
    final mine = (await _extra.installed()).any((t) => t.id == tid);
    return mine
        ? _extra.chapter(tid, bookId, chapter)
        : _base.chapter(tid, bookId, chapter);
  }
}
