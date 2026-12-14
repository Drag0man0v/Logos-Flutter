import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logos_reader/data/appearance.dart';
import 'package:logos_reader/data/models.dart';
import 'package:logos_reader/data/settings_store.dart';
import 'package:logos_reader/providers.dart';

import 'fakes.dart';

ProviderContainer makeContainer() {
  final c = ProviderContainer(overrides: [
    textsRepoProvider.overrideWith((ref) async => FakeTextsRepository()),
    userRepoProvider.overrideWith((ref) async => FakeUserRepository()),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('глава читається з будь-якої реалізації TextsRepository', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(43, 3, 'mt', null)).future);
    expect(d.numbers, [16]);
    expect(d.text1[16], 'mt-john-3-v16');
  });

  test('псалом MT 23 у LXX-перекладі береться з глави 22', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 23, 'mt', 'lx')).future);
    expect(d.text1[1], 'mt-psalm-23-v1');
    expect(d.text2[1], 'lx-psalm-22-v1');
    expect(d.t2Chapter, 22);
  });

  test('псалом MT 10 поруч із LXX 9:22 (а не 9:1)', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 10, 'mt', 'lx')).future);
    expect(d.text1[1], 'mt-psalm-10-v1');
    expect(d.text2[1], 'lx-psalm-9-v22');
    expect(d.t2Chapter, 9);
    expect(d.t2Remapped, isTrue);
  });

  test('псалом MT 115:1 поруч із LXX 113:9', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 115, 'mt', 'lx')).future);
    expect(d.text2[1], 'lx-psalm-113-v9');
  });

  test('псалом MT 116: вірші 10-19 беруться з LXX 115', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 116, 'mt', 'lx')).future);
    expect(d.text2[9], 'lx-psalm-114-v9');
    expect(d.text2[10], 'lx-psalm-115-v1');
    expect(d.text2[19], 'lx-psalm-115-v10');
    expect(d.t2Label, '114-115');
  });

  test('псалом MT 147: вірші 12-20 беруться з LXX 147', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 147, 'mt', 'lx')).future);
    expect(d.text2[11], 'lx-psalm-146-v11');
    expect(d.text2[12], 'lx-psalm-147-v1');
  });

  test('зворотний бік: LXX 9 охоплює MT 9 і MT 10', () async {
    final c = makeContainer();
    final d = await c.read(chapterProvider(const ChapterKey(19, 9, 'lx', 'mt')).future);
    expect(d.text2[21], 'mt-psalm-9-v21');
    expect(d.text2[22], 'mt-psalm-10-v1');
    expect(d.t2Label, '9-10');
  });

  test('картка дня: посилання в MT-нумерації переводиться для LXX', () async {
    final c = makeContainer();
    const ref = BibleRef('PSA', 23, 1, 1);
    final p = await c.read(passageProvider(const PassageKey('lx', 19, ref)).future);
    expect(p.single.value, 'lx-psalm-22-v1');
  });

  test('збережене: додати, змінити нотатку, видалити', () async {
    final c = makeContainer();
    final n = c.read(savedProvider.notifier);
    await c.read(savedProvider.future);
    await n.add(const SavedItem(
        bookId: 43, chapter: 3, verseFrom: 16, verseTo: 16,
        translationId: 'mt', text: 'x', createdAt: 1));
    var list = c.read(savedProvider).value!;
    expect(list.length, 1);
    await n.edit(list.first.edited('моя нотатка', 3));
    list = c.read(savedProvider).value!;
    expect(list.first.note, 'моя нотатка');
    expect(list.first.color, 3);
    await n.remove(list.first.id!);
    expect(c.read(savedProvider).value, isEmpty);
  });

  const quote = SavedItem(
      bookId: 43, chapter: 3, verseFrom: 16, verseTo: 16,
      translationId: 'mt', text: 'x', createdAt: 1);

  test('колекції: створити, додати цитату, видалення цитати чистить колекцію', () async {
    final c = makeContainer();
    final saved = c.read(savedProvider.notifier);
    final lists = c.read(playlistsProvider.notifier);
    await c.read(savedProvider.future);
    await c.read(playlistsProvider.future);

    final id = await saved.add(quote);
    final love = await lists.create('  Про любов ');
    await lists.setMember(love, id, true);

    var st = c.read(playlistsProvider).value!;
    expect(st.lists.single.name, 'Про любов'); // пробіли обрізано
    expect(st.contains(love, id), isTrue);
    expect(st.of(id).map((p) => p.name), ['Про любов']);

    await lists.setMember(love, id, false);
    expect(c.read(playlistsProvider).value!.contains(love, id), isFalse);

    await lists.setMember(love, id, true);
    await saved.remove(id);
    st = await c.read(playlistsProvider.future);
    expect(st.members[love] ?? <int>{}, isEmpty);
  });

  test('колекції: перейменування і видалення лишає цитати', () async {
    final c = makeContainer();
    final saved = c.read(savedProvider.notifier);
    final lists = c.read(playlistsProvider.notifier);
    await c.read(savedProvider.future);
    await c.read(playlistsProvider.future);

    final id = await saved.add(quote);
    final l = await lists.create('Надія');
    await lists.setMember(l, id, true);
    await lists.rename(l, 'Віра');
    expect(c.read(playlistsProvider).value!.lists.single.name, 'Віра');

    await lists.remove(l);
    expect(c.read(playlistsProvider).value!.lists, isEmpty);
    expect(c.read(savedProvider).value!.length, 1); // цитата на місці
  });

  test('вигляд: значення за замовчуванням і збереження', () async {
    final store = MemorySettingsStore();
    ProviderContainer make() {
      final c = ProviderContainer(
          overrides: [settingsStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      return c;
    }

    var c = make();
    expect(c.read(appearanceProvider).theme, AppTheme.system);
    expect(c.read(appearanceProvider).fontSize, kFontSizeDefault);
    expect(c.read(appearanceProvider).fontKey, 'manrope');
    expect(c.read(appearanceProvider).font.google, 'Manrope');
    expect(c.read(appearanceProvider).textColor, isNull);

    final n = c.read(appearanceProvider.notifier);
    n.setTheme(AppTheme.dark);
    n.setFont('book');
    n.setFontSize(99); // обмежується максимумом
    n.setTextColor(0xFF800020);

    c = make(); // «перезапуск»: читаємо з того самого сховища
    var a = c.read(appearanceProvider);
    expect(a.theme, AppTheme.dark);
    expect(a.font.family, 'DejaVuSerif');
    expect(a.fontSize, kFontSizeMax);
    expect(a.textColor, 0xFF800020);

    c.read(appearanceProvider.notifier).setTextColor(null); // назад «за темою»
    c = make();
    a = c.read(appearanceProvider);
    expect(a.textColor, isNull);
  });
}
