import 'package:flutter_test/flutter_test.dart';
import 'package:logos_reader/data/daily.dart';
import 'package:logos_reader/data/models.dart';
import 'package:logos_reader/data/psalms.dart';
import 'package:logos_reader/data/readings.dart';

void main() {
  test('юліанський Великдень (перевірено незалежним розрахунком)', () {
    expect(orthodoxEaster(2024), DateTime.utc(2024, 5, 5));
    expect(orthodoxEaster(2025), DateTime.utc(2025, 4, 20));
    expect(orthodoxEaster(2026), DateTime.utc(2026, 4, 12));
    expect(orthodoxEaster(2027), DateTime.utc(2027, 5, 2));
  });

  test('BibleRef.parse', () {
    final a = BibleRef.parse('JHN.3.16');
    expect((a.usfm, a.chapter, a.from, a.to), ('JHN', 3, 16, 16));
    final b = BibleRef.parse('ROM.8.38-39');
    expect((b.from, b.to), (38, 39));
    final c = BibleRef.parse('PSA.23');
    expect((c.chapter, c.from), (23, null));
  });

  test('свята: фіксоване і рухоме', () {
    final f = FeastsData({'12-25': 'Різдво'}, {0: 'Великдень', -7: 'Вербна'});
    expect(f.forDate(DateTime(2026, 12, 25)), ['Різдво']);
    expect(f.forDate(DateTime(2027, 5, 2)), ['Великдень']);
    expect(f.forDate(DateTime(2027, 4, 25)), ['Вербна']);
    expect(f.forDate(DateTime(2026, 12, 9)), isEmpty);
  });

  test('вірш дня однаковий протягом дня і змінюється наступного', () {
    final f = FeastsData({}, {});
    final pool = List.generate(100, (i) => 'JHN.3.${i + 1}');
    final a = computeDaily(DateTime(2026, 12, 9, 8), f, pool).verse.from;
    final b = computeDaily(DateTime(2026, 12, 9, 23), f, pool).verse.from;
    final c = computeDaily(DateTime(2026, 12, 10), f, pool).verse.from;
    expect(a, b);
    expect(a, isNot(c));
  });

  test('нумерація псалмів MT <-> LXX', () {
    expect(mtToLxx(23), 22); // «Господь — мій пастир»
    expect(lxxToMt(22), 23);
    expect(mtToLxx(119), 118);
    expect(lxxToMt(118), 119);
    expect(mtToLxx(5), 5);
    expect(convertChapter('JHN', 3, 'masoretic', 'lxx'), 3);
    expect(convertChapter('PSA', 23, 'masoretic', 'lxx'), 22);
    for (var m = 1; m <= 150; m++) {
      // зворотне перетворення потрапляє в ту саму або сусідню главу MT
      expect((lxxToMt(mtToLxx(m)) - m).abs() <= 1, isTrue, reason: 'MT $m');
    }
  });

  test('календар УГКЦ: читання на дату, інакше null; ланцюжок джерел', () async {
    const json = '{"2026-12-12": {"gospel": ["LUK.12.32-40"], "epistle": ["EPH.1.16-23"]},'
        ' "2026-12-10": {"gospel": ["LUK.20.9-18"], "epistle": ["TIT.1.5-16", "TIT.2.1"]}}';
    final ugcc = UgccReadingsSource(() async => json);
    final r = await ugcc.forDate(DateTime(2026, 12, 12, 15));
    expect(r!.source, 'ugcc');
    expect(r.gospel.single.refs.single.label('Лк'), 'Лк 12:32-40');
    expect(r.epistle.single.refs.single.usfm, 'EPH');
    final two = await ugcc.forDate(DateTime(2026, 12, 10));
    expect(two!.epistle.single.refs.length, 2);
    expect(await ugcc.forDate(DateTime(2026, 12, 11)), isNull);

    final broken = UgccReadingsSource(() async => throw Exception('немає файлу'));
    final chain = FirstAvailableReadingsSource([broken, ugcc]);
    expect((await chain.forDate(DateTime(2026, 12, 12)))!.source, 'ugcc');
    expect(await chain.forDate(DateTime(2027, 1, 1)), isNull);
  });
}
