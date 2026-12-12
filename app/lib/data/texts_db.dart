import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'repositories.dart';

// версія файла texts.db. коли перезбираємо базу скриптом то цю цифру збільшуємо,
// тоді застосунок заново скопіює базу з assets. без цього лишиться стара.
/// Збільшуй, коли перезбираєш assets/texts.db (tools/build_texts.py):
/// тоді файл буде заново скопійовано з assets.
const kTextsDbRevision = '3';

// коди книг які є в базі, але в списку їх не показуємо
/// Книги, які є в базі, але не показуються в списку («3 Ездри» і «4 Ездри»:
/// неканонічна для католиків, є не в усіх перекладах).
const kHiddenBooks = {'1ES', '2ES'};

// реалізація TextsRepository на готовому sqlite файлі з assets. тільки читаємо, нічого не пишемо
/// Реалізація на готовому SQLite-файлі (assets/texts.db), лише читання.
class SqfliteTextsRepository extends TextsRepository {
  SqfliteTextsRepository._(this._db);
  final Database _db;

  // копіює базу з assets на телефон (один раз, або коли змінилась версія) і відкриває.
  // з assets напряму sqlite відкрити не можна, тому копія.
  static Future<SqfliteTextsRepository> open() async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'texts.db'));
    final rev = File(p.join(dir.path, 'texts.rev'));
    final upToDate = await file.exists() &&
        await rev.exists() &&
        (await rev.readAsString()) == kTextsDbRevision;
    if (!upToDate) {
      final data = await rootBundle.load('assets/texts.db');
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await rev.writeAsString(kTextsDbRevision, flush: true);
    }
    return SqfliteTextsRepository._(await openDatabase(file.path, readOnly: true));
  }

  // беремо книги в яких є хоч один вірш, без прихованих, у порядку sort
  /// Лише книги, які є хоча б в одному перекладі.
  @override
  Future<List<Book>> books() async {
    final hidden = kHiddenBooks.map((b) => "'$b'").join(',');
    final r = await _db.rawQuery(
        'SELECT id, usfm, name_uk, section FROM books '
        'WHERE id IN (SELECT DISTINCT book_id FROM verses) '
        'AND usfm NOT IN ($hidden) '
        'ORDER BY sort');
    return r.map(Book.fromMap).toList();
  }

  // rowid це порядок додавання, тому переклади йдуть як у скрипті збирання
  @override
  Future<List<Translation>> translations() async {
    final r = await _db
        .query('translations', columns: ['id', 'name', 'short', 'versification'], orderBy: 'rowid');
    return r.map(Translation.fromMap).toList();
  }

  // максимальна глава серед усіх перекладів цієї книги
  /// Кількість глав — максимум серед усіх перекладів.
  @override
  Future<int> chapterCount(int bookId) async {
    final r = await _db.rawQuery(
        'SELECT MAX(chapter) AS c FROM verses WHERE book_id = ?', [bookId]);
    return (r.first['c'] as int?) ?? 0;
  }

  // вибираємо вірші однієї глави, сортуємо по номеру вірша
  /// Вірші глави одного перекладу: номер -> текст.
  @override
  Future<Map<int, String>> chapter(
      String tid, int bookId, int chapter) async {
    final r = await _db.query(
      'verses',
      columns: ['verse', 'text'],
      where: 'translation_id = ? AND book_id = ? AND chapter = ?',
      whereArgs: [tid, bookId, chapter],
      orderBy: 'verse',
    );
    return {for (final m in r) m['verse'] as int: m['text'] as String};
  }
}
