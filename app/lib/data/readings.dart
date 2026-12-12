import 'dart:convert';

import 'models.dart';

// одне читання (євангеліє чи апостол). може бути з кількох кусків, тому список refs
/// Одне читання (Євангеліє або Апостол): один або кілька уривків.
class ReadingItem {
  const ReadingItem(this.refs);
  final List<BibleRef> refs;
}

// читання дня: список євангелія і список апостола
/// Читання дня за літургійним календарем.
class DayReadings {
  const DayReadings({
    required this.summary,
    required this.gospel,
    required this.epistle,
    this.source = '',
  });
  final String source; // звідки взято читання, напр. 'ugcc'
  final String summary; // додатковий опис дня (може бути порожнім)
  final List<ReadingItem> gospel;
  final List<ReadingItem> epistle;
}

// інтерфейс джерела читань. зараз є одне джерело (календар угкц), але можна додати інше і екрани не зміняться
abstract class ReadingsSource {
  /// null — на цю дату читань немає.
  Future<DayReadings?> forDate(DateTime d);
}

// читає календар угкц з assets/readings_ugcc.json (його робить скрипт tools/build_ugcc_readings.py).
// в json лежать тільки адреси віршів, самих текстів там нема.
/// Читання з офіційного календаря УГКЦ: assets/readings_ugcc.json
/// (збирається скриптом tools/build_ugcc_readings.py; лише адреси уривків).
/// Немає запису на дату — null, і ланцюжок переходить до наступного джерела.
class UgccReadingsSource implements ReadingsSource {
  UgccReadingsSource(this._load);
  final Future<String> Function() _load;
  // тут json лежить в пам'яті після першого читання, щоб файл не читати щоразу
  Map<String, dynamic>? _data;

  // шукає запис по даті "рік-місяць-день". нема запису то null.
  // функція items() перетворює список рядків типу "MRK.9.42-50" на посилання
  @override
  Future<DayReadings?> forDate(DateTime d) async {
    _data ??= jsonDecode(await _load()) as Map<String, dynamic>;
    String two(int n) => n.toString().padLeft(2, '0');
    final day = _data!['${d.year}-${two(d.month)}-${two(d.day)}'];
    if (day is! Map) return null;
    List<ReadingItem> items(Object? v) => (v is List && v.isNotEmpty)
        ? [ReadingItem([for (final s in v) BibleRef.parse('$s')])]
        : const [];
    final gospel = items(day['gospel']);
    final epistle = items(day['epistle']);
    if (gospel.isEmpty && epistle.isEmpty) return null;
    return DayReadings(
        summary: '', gospel: gospel, epistle: epistle, source: 'ugcc');
  }
}

// пробує джерела по черзі і бере перше де є читання. якщо одне зламалось то йде до наступного
/// Перше джерело, яке має читання на дату. Помилка одного джерела
/// (немає файлу, немає мережі) не зупиняє перебір.
class FirstAvailableReadingsSource implements ReadingsSource {
  FirstAvailableReadingsSource(this._sources);
  final List<ReadingsSource> _sources;

  @override
  Future<DayReadings?> forDate(DateTime d) async {
    for (final s in _sources) {
      try {
        final r = await s.forDate(d);
        if (r != null) return r;
      } catch (_) {
        continue;
      }
    }
    return null;
  }
}
