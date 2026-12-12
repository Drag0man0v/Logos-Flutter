import 'models.dart';

// це інтерфейс для текстів біблії. весь застосунок знає тільки його, а не sqlite.
// тому базу можна замінити (json, інтернет), а екрани не чіпати. в тестах тут стоїть фейк.
/// Читання текстів. Застосунок залежить лише від цього інтерфейсу:
/// реалізацію (SQLite, JSON у пам'яті, мережа) можна замінити без змін в UI.
abstract class TextsRepository {
  // всі книги для списку вибору
  /// Книги, які є хоча б в одному перекладі.
  Future<List<Book>> books();

  // всі доступні переклади (вбудовані і завантажені)
  Future<List<Translation>> translations();

  // скільки глав в книзі, треба для кнопок вибору глави
  /// Кількість глав книги (максимум серед перекладів).
  Future<int> chapterCount(int bookId);

  // вірші однієї глави одного перекладу: номер вірша -> текст
  /// Вірші глави одного перекладу: номер -> текст.
  Future<Map<int, String>> chapter(String translationId, int bookId, int chapter);

  // кусок глави для карток на головній (від вірша до вірша). вже є готовий код через chapter, тому реалізовувати його окремо не треба
  /// Уривок для картки: діапазон віршів (або перші [limit] віршів глави).
  Future<List<MapEntry<int, String>>> passage(
      String translationId, int bookId, BibleRef ref, {int limit = 8}) async {
    final all = await chapter(translationId, bookId, ref.chapter);
    final from = ref.from ?? 1;
    final to = ref.to ?? (from + limit - 1);
    return all.entries
        .where((e) => e.key >= from && e.key <= to)
        .take(limit)
        .toList();
  }
}

// інтерфейс для того що належить користувачу: збережені цитати, нотатки і колекції.
// теж можна замінити іншою базою без змін в екранах.
/// Збережені цитати, нотатки й колекції користувача.
abstract class UserRepository {
  // всі збережені, нові зверху
  Future<List<SavedItem>> all();

  // додає запис і повертає його id (id потрібен щоб одразу покласти в колекцію)
  /// Додає запис і повертає його id.
  Future<int> insert(SavedItem item);

  // міняє тільки нотатку і колір
  /// Змінює нотатку і колір запису [item.id].
  Future<void> update(SavedItem item);

  // видаляє запис, з колекцій він теж зникає
  /// Видаляє запис і прибирає його з усіх колекцій.
  Future<void> delete(int id);

  // ----- колекції -----
  // список колекцій
  Future<List<Playlist>> playlists();
  // створює колекцію, повертає її id
  Future<int> createPlaylist(String name, int createdAt);
  // міняє назву колекції
  Future<void> renamePlaylist(int id, String name);

  // видаляє колекцію, але самі цитати лишаються
  /// Видаляє колекцію; самі збережені записи лишаються.
  Future<void> deletePlaylist(int id);

  // хто в якій колекції: id колекції -> набір id записів
  /// id колекції -> id збережених записів у ній.
  Future<Map<int, Set<int>>> playlistItems();
  // додає запис в колекцію (member = true) або забирає з неї (false)
  Future<void> setMembership(int playlistId, int savedId, bool member);
}
