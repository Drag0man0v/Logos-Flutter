import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logos_reader/data/downloads.dart';
import 'package:logos_reader/providers.dart';

import 'fakes.dart';

ProviderContainer makeContainer() {
  final c = ProviderContainer(overrides: [
    downloadsProvider.overrideWith((ref) async => FakeDownloads()),
    textsRepoProvider.overrideWith((ref) async => CompositeTextsRepository(
        FakeTextsRepository(), await ref.watch(downloadsProvider.future))),
    translationCatalogProvider.overrideWithValue(FakeCatalog()),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('очищення тексту вірша від розмітки', () {
    expect(cleanVerseText('На початку<br/>було <i>Слово</i>&nbsp;і &amp; все'),
        'На початку було Слово і & все');
    expect(cleanVerseText('Слово<S>3056</S> було'), 'Слово було');
    expect(cleanVerseText('  a   b  '), 'a b');
  });

  test('список перекладів: мови зі списками і плаский список', () {
    final grouped = parseTranslationList([
      {
        'language': 'Ukrainian',
        'translations': [
          {'short_name': 'UBIO', 'full_name': 'Огієнко'},
          {'short_name': 'HOM'},
        ]
      },
      {'language': 'English', 'translations': []},
    ]);
    expect(grouped.map((t) => t.code), ['UBIO', 'HOM']);
    expect(grouped.first.language, 'Ukrainian');
    expect(grouped.first.name, 'Огієнко');
    expect(grouped.last.name, 'HOM'); // без full_name — код

    final flat = parseTranslationList([
      {'short_name': 'KJV', 'full_name': 'King James'},
      {'nonsense': 1},
    ]);
    expect(flat.map((t) => t.code), ['KJV']);
  });

  test('вбудовані переклади не пропонуються для завантаження', () async {
    final c = ProviderContainer(overrides: [
      translationCatalogProvider.overrideWithValue(_ListCatalog()),
    ]);
    addTearDown(c.dispose);
    final list = await c.read(remoteTranslationsProvider.future);
    expect(list.map((t) => t.code), ['XYZ']);
  });

  test('вірші: числа як рядки, сміття пропускається', () {
    final v = parseVerses([
      {'pk': 1, 'book': 43, 'chapter': 3, 'verse': 16, 'text': 'Бог <i>так</i> полюбив'},
      {'book': '1', 'chapter': '1', 'verse': '1', 'text': 'На початку'},
      {'book': 1, 'chapter': 1, 'verse': 2, 'text': '   '}, // порожній
      {'book': 1, 'chapter': 1, 'text': 'без номера вірша'},
      'сміття',
    ]);
    expect(v.length, 2);
    expect(v.first.text, 'Бог так полюбив');
    expect(v.last.book, 1);
    expect(parseVerses({'verses': [
      {'book': 1, 'chapter': 1, 'verse': 1, 'text': 'x'}
    ]}).length, 1);
    expect(parseVerses(null), isEmpty);
  });

  test('завантаження: з\'являється в списку, читається, видаляється', () async {
    final c = makeContainer();
    final before = await c.read(translationsProvider.future);
    expect(before.map((t) => t.id), ['mt', 'lx']);

    final n = c.read(downloadControllerProvider.notifier);
    final ok = await n.install(
        const RemoteTranslation('XYZ', 'Тестовий', 'Ukrainian'), 'masoretic');
    expect(ok, isTrue);
    expect(c.read(downloadControllerProvider).error, isNull);

    final after = await c.read(translationsProvider.future);
    expect(after.map((t) => t.id), ['mt', 'lx', 'dl-XYZ']);
    expect(after.last.short, 'XYZ');

    // читається через спільний репозиторій; неканонічна книга 99 відкинута
    final repo = await c.read(textsRepoProvider.future);
    expect((await repo.chapter('dl-XYZ', 43, 3))[16], 'Так');
    expect(await repo.chapter('dl-XYZ', 99, 1), isEmpty);
    expect((await repo.chapter('mt', 43, 3))[16], 'mt-john-3-v16'); // вбудований як і був
    expect(await repo.chapterCount(43), 21);

    await n.remove('dl-XYZ');
    final gone = await c.read(translationsProvider.future);
    expect(gone.map((t) => t.id), ['mt', 'lx']);
  });

  test('завантаження: помилка сервісу показується, застосунок не падає', () async {
    final c = ProviderContainer(overrides: [
      downloadsProvider.overrideWith((ref) async => FakeDownloads()),
      translationCatalogProvider.overrideWithValue(_BrokenCatalog()),
    ]);
    addTearDown(c.dispose);
    final ok = await c.read(downloadControllerProvider.notifier).install(
        const RemoteTranslation('BAD', 'Зламаний', 'x'), 'masoretic');
    expect(ok, isFalse);
    expect(c.read(downloadControllerProvider).error, contains('BAD'));
    expect(c.read(downloadControllerProvider).busy, isNull);
  });
}

class _BrokenCatalog implements TranslationCatalog {
  @override
  Future<List<RemoteTranslation>> list() async => throw Exception('немає мережі');
  @override
  Future<List<RemoteVerse>> download(String code) async =>
      throw Exception('немає мережі');
}

class _ListCatalog implements TranslationCatalog {
  @override
  Future<List<RemoteTranslation>> list() async => const [
        RemoteTranslation('UBIO', 'Огієнко', 'Ukrainian'),
        RemoteTranslation('HOM', 'Хоменко', 'Ukrainian'),
        RemoteTranslation('UTT', 'Турконяк', 'Ukrainian'),
        RemoteTranslation('XYZ', 'Інший', 'Ukrainian'),
      ];
  @override
  Future<List<RemoteVerse>> download(String code) async => const [];
}
