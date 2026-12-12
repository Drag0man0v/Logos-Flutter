import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

// рахує дату великодня за юліанською пасхалією (формула мейуса), результат в нашому календарі.
// від цієї дати рахуються рухомі свята (вознесіння, трійця і так далі).
/// Юліанська пасхалія (Мейус), результат — дата за григоріанським календарем.
/// Коректно для 1900–2099 (різниця календарів 13 днів).
DateTime orthodoxEaster(int y) {
  final a = y % 4, b = y % 7, c = y % 19;
  final d = (19 * c + 15) % 30;
  final e = (2 * a + 4 * b - d + 34) % 7;
  final m = (d + e + 114) ~/ 31;
  final day = (d + e + 114) % 31 + 1;
  // UTC, щоб перехід на літній час не зсунув дату.
  return DateTime.utc(y, m, day + 13);
}

// скільки днів пройшло від 2000-01-01. з цього числа вибираємо вірш дня (число % розмір пулу), тому вірш не рандомний а залежить від дати
/// Дні від 2000-01-01 (за календарною датою, без часових поясів).
int epochDay(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2000, 1, 1)).inDays;

// свята: fixed це свята з фіксованою датою (ключ "MM-DD"), easter це зсув від великодня в днях
class FeastsData {
  FeastsData(this.fixed, this.easter);
  final Map<String, String> fixed; // "MM-DD" -> назва
  final Map<int, String> easter; // зсув від Великодня -> назва

  // читає assets/feasts.json
  factory FeastsData.fromJson(Map<String, dynamic> j) => FeastsData(
        Map<String, String>.from(j['fixed'] as Map),
        {
          for (final e in (j['easter'] as Map<String, dynamic>).entries)
            int.parse(e.key): e.value as String
        },
      );

  // повертає назви свят на цю дату: фіксоване і рухоме від великодня
  List<String> forDate(DateTime d) {
    final out = <String>[];
    final key = '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final f = fixed[key];
    if (f != null) out.add(f);
    final offset =
        DateTime.utc(d.year, d.month, d.day).difference(orthodoxEaster(d.year)).inDays;
    final m = easter[offset];
    if (m != null) out.add(m);
    return out;
  }
}

// все для головного екрану на день: свята, вірш дня і запасні євангеліє та апостол
/// Усе, що показує головний екран на задану дату (власні дані, без мережі).
class DailyInfo {
  DailyInfo(this.feasts, this.verse, this.gospel, this.epistle);
  final List<String> feasts;
  final BibleRef verse;
  final BibleRef gospel; // запасний варіант, якщо в календарі УГКЦ немає читань на дату
  final BibleRef epistle;
}

// Тимчасове Євангеліє: усі глави чотирьох Євангелій по колу.
// глави чотирьох євангелій, їх по колу читаємо якщо в календарі нема читання
const _gospelChapters = [
  ('MAT', 28), ('MRK', 16), ('LUK', 24), ('JHN', 21),
];

// Тимчасовий Апостол: глави послань по колу.
// глави послань для запасного апостола (теж по колу)
const _epistleChapters = [
  ('ROM', 16), ('1CO', 16), ('2CO', 13), ('GAL', 6), ('EPH', 6), ('PHP', 4),
  ('COL', 4), ('1TH', 5), ('2TH', 3), ('1TI', 6), ('2TI', 4), ('TIT', 3),
  ('PHM', 1), ('HEB', 13), ('JAS', 5), ('1PE', 5), ('2PE', 3), ('1JN', 5),
  ('2JN', 1), ('3JN', 1), ('JUD', 1),
];

// бере день і рахує яку главу показати: номер дня % всього глав, потім шукаємо в якій книзі ця глава
BibleRef _cycle(List<(String, int)> chapters, DateTime d) {
  final total = chapters.fold<int>(0, (a, c) => a + c.$2);
  var i = epochDay(d) % total;
  for (final (usfm, n) in chapters) {
    if (i < n) return BibleRef(usfm, i + 1);
    i -= n;
  }
  return BibleRef(chapters.first.$1, 1);
}

// запасне євангеліє на день
BibleRef sequentialGospel(DateTime d) => _cycle(_gospelChapters, d);
// запасний апостол на день
BibleRef sequentialEpistle(DateTime d) => _cycle(_epistleChapters, d);

// збирає DailyInfo: вірш дня береться з пулу по номеру дня
DailyInfo computeDaily(DateTime day, FeastsData feasts, List<String> pool) {
  return DailyInfo(
    feasts.forDate(day),
    BibleRef.parse(pool[epochDay(day) % pool.length]),
    sequentialGospel(day),
    sequentialEpistle(day),
  );
}

// інтерфейс: звідки беруться свята і пул віршів. зараз з assets, але можна підставити інше
/// Джерело довідкових даних дня (свята, пул віршів дня).
abstract class DailyAssetsSource {
  Future<(FeastsData, List<String>)> load();
}

// реалізація: читає json файли вбудовані в застосунок (rootBundle)
/// Дані, вбудовані в застосунок (assets/feasts.json, assets/verse_pool.json).
class BundledDailyAssets implements DailyAssetsSource {
  @override
  Future<(FeastsData, List<String>)> load() async {
    final f = jsonDecode(await rootBundle.loadString('assets/feasts.json'))
        as Map<String, dynamic>;
    final pool = (jsonDecode(await rootBundle.loadString('assets/verse_pool.json'))
            as List)
        .cast<String>();
    return (FeastsData.fromJson(f), pool);
  }
}
