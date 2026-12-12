// одна книга біблії (рядок з таблиці books).
// usfm це короткий код книги, типу JHN чи GEN, його ми юзаємо всюди в коді.
// section: OT старий завіт, NT новий, DC другоканонічні.
/// Книга Біблії (рядок таблиці books).
class Book {
  const Book(this.id, this.usfm, this.nameUk, this.section);
  final int id;
  final String usfm;
  final String nameUk;
  final String section; // OT | NT | DC

  // робить Book з рядка бази (там ключі name_uk, usfm і так далі)
  factory Book.fromMap(Map<String, Object?> m) => Book(
        m['id'] as int,
        m['usfm'] as String,
        m['name_uk'] as String,
        m['section'] as String,
      );
}

// один переклад (огієнко, хоменко, турконяк або завантажений).
// versification каже яка нумерація псалмів: masoretic чи lxx (септуагінта).
// short це коротка назва для підписів внизу екрану.
class Translation {
  const Translation(this.id, this.name, this.short, this.versification);
  final String id;
  final String name;
  final String short;
  final String versification; // masoretic | lxx

  // теж з рядка бази в об'єкт
  factory Translation.fromMap(Map<String, Object?> m) => Translation(
      m['id'] as String,
      m['name'] as String,
      m['short'] as String,
      m['versification'] as String);
}

// посилання на місце в біблії: книга (usfm), глава і вірші від-до.
// якщо from пусте то це вся глава.
// тут ніякого тексту нема, тільки адреса. текст береться з бази по цій адресі.
/// Посилання: книга (USFM), глава, [from..to] віршів. from == null — вся глава.
class BibleRef {
  const BibleRef(this.usfm, this.chapter, [this.from, this.to]);
  final String usfm;
  final int chapter;
  final int? from;
  final int? to;

  // з рядка типу "JHN.3.16" або "ROM.8.38-39" або "PSA.23" робить посилання. звідти беруться вірші дня і читання з json
  /// "JHN.3.16", "ROM.8.38-39", "PSA.23" (вся глава).
  factory BibleRef.parse(String s) {
    final p = s.split('.');
    final ch = int.parse(p[1]);
    if (p.length < 3) return BibleRef(p[0], ch);
    final v = p[2].split('-');
    final a = int.parse(v[0]);
    final b = v.length > 1 ? int.parse(v[1]) : a;
    return BibleRef(p[0], ch, a, b);
  }

  // красивий підпис для екрану, типу "Від Йоана 3:16" (назву книги треба передати)
  String label(String bookName) {
    if (from == null) return '$bookName $chapter';
    return from == to
        ? '$bookName $chapter:$from'
        : '$bookName $chapter:$from-$to';
  }
}

// збережена цитата або нотатка.
// тут лежить копія тексту вірша (text), з якого перекладу (translationId), колір і нотатка.
// нотатка пуста (null) то це просто цитата.
/// Рядок збереженого (цитата з необов'язковою нотаткою).
class SavedItem {
  const SavedItem({
    this.id,
    required this.bookId,
    required this.chapter,
    required this.verseFrom,
    required this.verseTo,
    required this.translationId,
    required this.text,
    this.note,
    this.color = 0,
    required this.createdAt,
  });
  final int? id;
  final int bookId;
  final int chapter;
  final int verseFrom;
  final int verseTo;
  final String translationId;
  final String text;
  final String? note;
  final int color; // індекс у палітрі kSavedColors
  final int createdAt; // мс від епохи

  // копія запису з новою нотаткою і кольором, все інше те саме. юзаємо коли міняємо нотатку
  SavedItem edited(String? n, int c) => SavedItem(
        id: id,
        bookId: bookId,
        chapter: chapter,
        verseFrom: verseFrom,
        verseTo: verseTo,
        translationId: translationId,
        text: text,
        note: n,
        color: c,
        createdAt: createdAt,
      );

  // з рядка бази в об'єкт
  factory SavedItem.fromMap(Map<String, Object?> m) => SavedItem(
        id: m['id'] as int,
        bookId: m['book_id'] as int,
        chapter: m['chapter'] as int,
        verseFrom: m['verse_from'] as int,
        verseTo: m['verse_to'] as int,
        translationId: m['translation_id'] as String,
        text: m['text'] as String,
        note: m['note'] as String?,
        color: (m['color'] as int?) ?? 0,
        createdAt: m['created_at'] as int,
      );

  // навпаки: з об'єкта в рядок для запису в базу (id не пишемо, його база сама ставить)
  Map<String, Object?> toMap() => {
        'book_id': bookId,
        'chapter': chapter,
        'verse_from': verseFrom,
        'verse_to': verseTo,
        'translation_id': translationId,
        'text': text,
        'note': note,
        'color': color,
        'created_at': createdAt,
      };
}

// колекція цитат, типу "про любов".
// в колекції може бути багато записів, а один запис може бути в кількох колекціях.
/// Колекція цитат («плейлист»): названий список збережених записів,
/// наприклад «Про любов». Запис може входити в кілька колекцій.
class Playlist {
  const Playlist(this.id, this.name, this.createdAt);
  final int id;
  final String name;
  final int createdAt; // мс від епохи

  factory Playlist.fromMap(Map<String, Object?> m) => Playlist(
      m['id'] as int, m['name'] as String, m['created_at'] as int);
}
