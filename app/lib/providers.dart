// ignore_for_file: avoid_renaming_method_parameters
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:sqflite/sqflite.dart' show Database;

import 'data/appearance.dart';
import 'data/daily.dart';
import 'data/models.dart';
import 'data/downloads.dart';
import 'data/psalms.dart';
import 'data/readings.dart';
import 'data/repositories.dart';
import 'data/settings_store.dart';
import 'data/texts_db.dart';
import 'data/user_db.dart';

// ---------- Бази та довідники ----------

// providers (riverpod) це "склад" об'єктів: екран просить у провайдера що йому треба.
// а тут, в одному файлі, вибирається яка саме реалізація стоїть за інтерфейсом. це завантажені переклади.
/// Єдине місце, де вибирається реалізація сховища. Для іншої бази (або
/// тестового фейку) підміни ці провайдери через `overrides`.
final downloadsProvider =
    FutureProvider<DownloadedTexts>((ref) => SqfliteDownloads.open());
// тексти біблії: вбудована база + завантажені переклади склеєні в один репозиторій (Composite)
final textsRepoProvider = FutureProvider<TextsRepository>((ref) async {
  final base = await SqfliteTextsRepository.open();
  final extra = await ref.watch(downloadsProvider.future);
  return CompositeTextsRepository(base, extra); // вбудовані + завантажені
});
// файл user.db (збережене і колекції). з підкресленням, значить тільки для цього файла
final _userDatabaseProvider =
    FutureProvider<Database>((ref) => openUserDatabase());
// збережене і колекції через інтерфейс UserRepository
final userRepoProvider = FutureProvider<UserRepository>(
    (ref) async => SqfliteUserRepository(await ref.watch(_userDatabaseProvider.future)));

// звідки беремо читання дня. зараз тільки календар угкц, нове джерело додається в цей список
/// Джерело літургійних читань: офіційний календар УГКЦ (локальний файл).
/// Підміняється в тестах; інше джерело додається в цей список без змін в екранах.
final readingsSourceProvider = Provider<ReadingsSource>((ref) =>
    FirstAvailableReadingsSource([
      UgccReadingsSource(() => rootBundle.loadString('assets/readings_ugcc.json')),
    ]));

// читання на сьогодні. null якщо в календарі нема, тоді екран покаже запасне
/// Читання дня; null — на цю дату в календарі немає читань.
final dayReadingsProvider = FutureProvider<DayReadings?>((ref) async {
  final now = ref.watch(clockProvider)();
  try {
    final src = ref.watch(readingsSourceProvider);
    return await src.forDate(now);
  } catch (_) {
    return null;
  }
});

// список книг (кеш щоб не питати базу кожен раз)
final booksProvider = FutureProvider<List<Book>>(
    (ref) async => (await ref.watch(textsRepoProvider.future)).books());

// список перекладів. після завантаження чи видалення перекладу цей провайдер скидаємо (invalidate)
final translationsProvider = FutureProvider<List<Translation>>(
    (ref) async => (await ref.watch(textsRepoProvider.future)).translations());

// джерело свят і пулу віршів (інтерфейс DailyAssetsSource)
final dailyAssetsSourceProvider =
    Provider<DailyAssetsSource>((ref) => BundledDailyAssets());
// самі завантажені дані свят і пулу
final dailyAssetsProvider =
    FutureProvider((ref) => ref.watch(dailyAssetsSourceProvider).load());

// поточний час. окремо щоб в тестах підставити будь-яку дату
/// Поточний час. У тестах підміняється.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

// ---------- Налаштування ----------

// сховище налаштувань. в main.dart сюди підставляється shared_preferences, а в тестах пам'ять
/// Сховище налаштувань; у main.dart підставляється реалізація на shared_preferences.
final settingsStoreProvider =
    Provider<SettingsStore>((ref) => throw UnimplementedError());

// налаштування перекладів: t1 перший, t2 другий, dual показувати два чи один
class Settings {
  const Settings({this.t1, this.t2, this.dual = false});
  final String? t1; // id першого перекладу
  final String? t2; // id другого
  final bool dual; // показувати два переклади

  Settings copyWith({String? t1, String? t2, bool? dual}) => Settings(
      t1: t1 ?? this.t1, t2: t2 ?? this.t2, dual: dual ?? this.dual);
}

// notifier це клас який тримає стан і має методи щоб його міняти. екран слухає стан і сам перемальовується.
// при зміні одразу пишемо в сховище налаштувань.
class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() {
    final p = ref.read(settingsStoreProvider);
    return Settings(
      t1: p.getString('t1'),
      t2: p.getString('t2'),
      dual: p.getBool('dual') ?? false,
    );
  }

  void _save() {
    final p = ref.read(settingsStoreProvider);
    if (state.t1 != null) p.setString('t1', state.t1!);
    if (state.t2 != null) p.setString('t2', state.t2!);
    p.setBool('dual', state.dual);
  }

  void setT1(String id) {
    state = state.copyWith(t1: id);
    _save();
  }

  void setT2(String id) {
    state = state.copyWith(t2: id);
    _save();
  }

  void setDual(bool v) {
    state = state.copyWith(dual: v);
    _save();
  }
}

// провайдер налаштувань перекладів
final settingsProvider =
    NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

// стан вигляду: тема, шрифт, розмір, колір тексту. кожен setSomething міняє стан і зберігає
/// Вигляд: тема, шрифт і розмір тексту Писання.
class AppearanceNotifier extends Notifier<Appearance> {
  @override
  Appearance build() {
    final p = ref.read(settingsStoreProvider);
    final theme = AppTheme.values.firstWhere(
        (t) => t.name == p.getString('theme'),
        orElse: () => AppTheme.system);
    final size = (p.getDouble('font_size') ?? kFontSizeDefault)
        .clamp(kFontSizeMin, kFontSizeMax)
        .toDouble();
    return Appearance(
        theme: theme,
        fontKey: p.getString('font') ?? 'manrope',
        fontSize: size,
        textColor: p.getInt('text_color'));
  }

  void setTheme(AppTheme t) {
    state = state.copyWith(theme: t);
    ref.read(settingsStoreProvider).setString('theme', t.name);
  }

  void setFont(String key) {
    state = state.copyWith(fontKey: key);
    ref.read(settingsStoreProvider).setString('font', key);
  }

  /// null — колір за темою.
  void setTextColor(int? argb) {
    final p = ref.read(settingsStoreProvider);
    if (argb == null) {
      state = state.copyWith(clearTextColor: true);
      p.remove('text_color');
    } else {
      state = state.copyWith(textColor: argb);
      p.setInt('text_color', argb);
    }
  }

  void setFontSize(double v) {
    final size = v.clamp(kFontSizeMin, kFontSizeMax).toDouble();
    state = state.copyWith(fontSize: size);
    ref.read(settingsStoreProvider).setDouble('font_size', size);
  }
}

// провайдер вигляду, його слухають main (тема) і екрани (шрифт)
final appearanceProvider =
    NotifierProvider<AppearanceNotifier, Appearance>(AppearanceNotifier.new);

// "справжні" налаштування перекладів: якщо збережений переклад зник (видалили) то підставляємо перший що є
/// Settings з підставленими значеннями за замовчуванням (перший і другий
/// наявні переклади). dual вимикається, якщо переклад лише один.
class EffectiveSettings {
  const EffectiveSettings(this.t1, this.t2, this.dual, this.all);
  final Translation t1;
  final Translation? t2;
  final bool dual;
  final List<Translation> all;
}

// обчислює EffectiveSettings з переліку перекладів і збереженого вибору
final effectiveSettingsProvider = Provider<AsyncValue<EffectiveSettings>>((ref) {
  final tr = ref.watch(translationsProvider);
  final s = ref.watch(settingsProvider);
  return tr.whenData((all) {
    final t1 = all.firstWhere((t) => t.id == s.t1, orElse: () => all.first);
    final others = all.where((t) => t.id != t1.id).toList();
    final t2 = others.isEmpty
        ? null
        : others.firstWhere((t) => t.id == s.t2, orElse: () => others.first);
    return EffectiveSettings(t1, t2, s.dual && t2 != null, all);
  });
});

// ---------- Навігація ----------

// яка вкладка внизу відкрита: 0 головна, 1 читання, 2 збережене
final tabProvider = NotifierProvider<TabNotifier, int>(TabNotifier.new);

class TabNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void go(int i) => state = i;
}

// де зараз читаємо: книга, глава і (не обов'язково) підсвічені вірші від-до
class ReaderLocation {
  const ReaderLocation(this.bookId, this.chapter, {this.from, this.to});
  final int bookId;
  final int chapter;
  final int? from; // підсвічений діапазон віршів
  final int? to;

  @override
  bool operator ==(Object o) =>
      o is ReaderLocation &&
      o.bookId == bookId &&
      o.chapter == chapter &&
      o.from == from &&
      o.to == to;
  @override
  int get hashCode => Object.hash(bookId, chapter, from, to);
}

// керує тим що відкрито у вкладці "читання": відкрити уривок, стрілки наступна/попередня глава
class ReaderNotifier extends Notifier<ReaderLocation> {
  @override
  ReaderLocation build() => const ReaderLocation(43, 1); // Ін 1

  void goTo(ReaderLocation l) => state = l;

  /// Відкрити уривок з головної або з «Збереженого» у вкладці «Читання».
  void open(int bookId, int chapter, {int? from, int? to}) {
    state = ReaderLocation(bookId, chapter, from: from, to: to);
    ref.read(tabProvider.notifier).go(1);
  }

  Future<void> step(int delta) async {
    final db = await ref.read(textsRepoProvider.future);
    final books = await ref.read(booksProvider.future);
    final i = books.indexWhere((b) => b.id == state.bookId);
    if (i < 0) return;
    final ch = state.chapter + delta;
    if (ch >= 1 && ch <= await db.chapterCount(state.bookId)) {
      state = ReaderLocation(state.bookId, ch);
    } else if (delta > 0 && i + 1 < books.length) {
      state = ReaderLocation(books[i + 1].id, 1);
    } else if (delta < 0 && i > 0) {
      final prev = books[i - 1];
      state = ReaderLocation(prev.id, await db.chapterCount(prev.id));
    }
  }
}

// провайдер місця читання
final readerProvider =
    NotifierProvider<ReaderNotifier, ReaderLocation>(ReaderNotifier.new);

// ---------- Дані читання ----------

// ключ для кешу глави: книга, глава і які переклади показуємо. == і hashCode потрібні щоб riverpod розумів що ключ той самий
class ChapterKey {
  const ChapterKey(this.bookId, this.chapter, this.t1, this.t2);
  final int bookId;
  final int chapter;
  final String t1;
  final String? t2;
  @override
  bool operator ==(Object o) =>
      o is ChapterKey &&
      o.bookId == bookId &&
      o.chapter == chapter &&
      o.t1 == t1 &&
      o.t2 == t2;
  @override
  int get hashCode => Object.hash(bookId, chapter, t1, t2);
}

// готові дані глави для екрану: номери віршів і тексти першого та другого перекладу
class ChapterData {
  const ChapterData(this.numbers, this.text1, this.text2,
      {this.t2Chapter, this.t2Label, this.t2Remapped = false});
  final List<int> numbers; // об'єднані номери віршів
  final Map<int, String> text1;
  final Map<int, String> text2;
  /// Якщо глава другого перекладу має інший номер (псалми LXX ↔ MT).
  final int? t2Chapter;
  /// Номер глави (глав) другого перекладу для підпису, наприклад «114-115».
  final String? t2Label;
  /// Вірші другого перекладу зіставлено за таблицею відповідності (а не за номером).
  final bool t2Remapped;
}

// яка нумерація псалмів у перекладу по його id
/// Версифікація перекладу за id.
String versificationOf(List<Translation> all, String id) =>
    all.firstWhere((t) => t.id == id, orElse: () => all.first).versification;

// дістає главу з бази. family це провайдер з параметром (ChapterKey).
// якщо два переклади то для другого міняємо номер глави (псалми) і об'єднуємо номери віршів. для псалмів зі зсувом віршів (MT 9-10, 114-116, 147) вірші зіставляємо через convertVerse.
final chapterProvider =
    FutureProvider.family<ChapterData, ChapterKey>((ref, k) async {
  final db = await ref.watch(textsRepoProvider.future);
  final all = await ref.watch(translationsProvider.future);
  final books = await ref.watch(booksProvider.future);
  final usfm = books.firstWhere((b) => b.id == k.bookId).usfm;
  final a = await db.chapter(k.t1, k.bookId, k.chapter);
  int? ch2;
  String? label;
  var remapped = false;
  Map<int, String> b = {};
  if (k.t2 != null) {
    final v1 = versificationOf(all, k.t1);
    final v2 = versificationOf(all, k.t2!);
    ch2 = convertChapter(usfm, k.chapter, v1, v2);
    if (hasVerseShift(usfm, k.chapter, v1, v2)) {
      // псалом із зсувом віршів: для кожного вірша першого перекладу шукаємо пару (глава, вірш) у другому.
      // вірші другого перекладу кладемо під номер вірша першого, щоб вони стояли поруч.
      final cache = <int, Map<int, String>>{};
      final used = <int>{};
      for (final n in a.keys) {
        final (c2, v) = convertVerse(usfm, k.chapter, n, v1, v2);
        used.add(c2);
        final m = cache[c2] ??= await db.chapter(k.t2!, k.bookId, c2);
        final text = m[v];
        if (text != null) b[n] = text;
      }
      final list = used.toList()..sort();
      if (list.isNotEmpty) ch2 = list.first;
      label = list.length > 1 ? '${list.first}-${list.last}' : null;
      remapped = true;
    } else {
      b = await db.chapter(k.t2!, k.bookId, ch2);
    }
  }
  final nums = {...a.keys, ...b.keys}.toList()..sort();
  return ChapterData(nums, a, b,
      t2Chapter: (ch2 != k.chapter || label != null) ? ch2 : null,
      t2Label: label,
      t2Remapped: remapped);
});

// ключ для уривка (картки на головній): переклад, книга і посилання
class PassageKey {
  const PassageKey(this.tid, this.bookId, this.ref);
  final String tid;
  final int bookId;
  final BibleRef ref;
  @override
  bool operator ==(Object o) =>
      o is PassageKey &&
      o.tid == tid &&
      o.bookId == bookId &&
      o.ref.usfm == ref.usfm &&
      o.ref.chapter == ref.chapter &&
      o.ref.from == ref.from &&
      o.ref.to == ref.to;
  @override
  int get hashCode => Object.hash(tid, bookId, ref.usfm, ref.chapter, ref.from, ref.to);
}

// дістає уривок для картки. посилання в json в масоретській нумерації, тому для септуагінти спочатку переводимо номер глави
final passageProvider =
    FutureProvider.family<List<MapEntry<int, String>>, PassageKey>((ref, k) async {
  final db = await ref.watch(textsRepoProvider.future);
  final all = await ref.watch(translationsProvider.future);
  // Посилання зберігаються в масоретській нумерації; для LXX-перекладу переводимо.
  final ch = convertChapter(k.ref.usfm, k.ref.chapter, kMasoretic,
      versificationOf(all, k.tid));
  final r = BibleRef(k.ref.usfm, ch, k.ref.from, k.ref.to);
  return db.passage(k.tid, k.bookId, r);
});

// вірш дня і запасні читання на сьогодні (рахується з дати)
final dailyProvider = FutureProvider<DailyInfo>((ref) async {
  final (feasts, pool) = await ref.watch(dailyAssetsProvider.future);
  return computeDaily(ref.watch(clockProvider)(), feasts, pool);
});

// ---------- Збережене ----------

// стан списку збережених. async бо читаємо з бази. після кожної зміни перечитуємо список
class SavedNotifier extends AsyncNotifier<List<SavedItem>> {
  @override
  Future<List<SavedItem>> build() async =>
      (await ref.watch(userRepoProvider.future)).all();

  Future<void> _reload() async {
    state = AsyncData(await (await ref.read(userRepoProvider.future)).all());
  }

  /// Додає запис і повертає його id.
  Future<int> add(SavedItem s) async {
    final id = await (await ref.read(userRepoProvider.future)).insert(s);
    await _reload();
    return id;
  }

  Future<void> edit(SavedItem item) async {
    await (await ref.read(userRepoProvider.future)).update(item);
    await _reload();
  }

  Future<void> remove(int id) async {
    await (await ref.read(userRepoProvider.future)).delete(id);
    await _reload();
    ref.invalidate(playlistsProvider); // запис зник і з колекцій
  }
}

// провайдер збережених записів
final savedProvider =
    AsyncNotifierProvider<SavedNotifier, List<SavedItem>>(SavedNotifier.new);

// ---------- Колекції цитат ----------

// стан колекцій: lists це самі колекції, members це хто в яких лежить
class PlaylistsState {
  const PlaylistsState({this.lists = const [], this.members = const {}});
  final List<Playlist> lists;

  /// id колекції -> id збережених записів у ній.
  final Map<int, Set<int>> members;

  bool contains(int playlistId, int savedId) =>
      members[playlistId]?.contains(savedId) ?? false;

  /// Колекції, до яких входить запис.
  List<Playlist> of(int savedId) =>
      [for (final p in lists) if (contains(p.id, savedId)) p];
}

// керує колекціями: створити, перейменувати, видалити, покласти чи забрати запис
class PlaylistsNotifier extends AsyncNotifier<PlaylistsState> {
  Future<PlaylistsState> _fetch(UserRepository r) async =>
      PlaylistsState(lists: await r.playlists(), members: await r.playlistItems());

  @override
  Future<PlaylistsState> build() async =>
      _fetch(await ref.watch(userRepoProvider.future));

  Future<void> _reload() async {
    state = AsyncData(await _fetch(await ref.read(userRepoProvider.future)));
  }

  /// Створює колекцію і повертає її id.
  Future<int> create(String name) async {
    final r = await ref.read(userRepoProvider.future);
    final id = await r.createPlaylist(
        name.trim(), ref.read(clockProvider)().millisecondsSinceEpoch);
    await _reload();
    return id;
  }

  Future<void> rename(int id, String name) async {
    await (await ref.read(userRepoProvider.future)).renamePlaylist(id, name.trim());
    await _reload();
  }

  Future<void> remove(int id) async {
    await (await ref.read(userRepoProvider.future)).deletePlaylist(id);
    await _reload();
  }

  Future<void> setMember(int playlistId, int savedId, bool member) async {
    await (await ref.read(userRepoProvider.future))
        .setMembership(playlistId, savedId, member);
    await _reload();
  }
}

// провайдер колекцій
final playlistsProvider =
    AsyncNotifierProvider<PlaylistsNotifier, PlaylistsState>(PlaylistsNotifier.new);

// ---------- Завантаження перекладів ----------

// звідки качаємо переклади (зараз bolls.life)
final translationCatalogProvider =
    Provider<TranslationCatalog>((ref) => BollsCatalog());

// список перекладів для завантаження, без тих що вже вбудовані (огієнко, хоменко, турконяк)
/// Список перекладів, які пропонує сервіс.
final remoteTranslationsProvider =
    FutureProvider<List<RemoteTranslation>>((ref) async {
  final all = await ref.watch(translationCatalogProvider).list();
  return all.where((t) => !kBundledCodes.contains(t.code)).toList();
});

// стан завантаження: busy це код перекладу що качається зараз, error це текст помилки
class DownloadState {
  const DownloadState({this.busy, this.error});
  final String? busy; // код перекладу, що завантажується зараз
  final String? error;
}

// качає і видаляє переклади. послідовність: качаємо файл -> лишаємо книги 1-66 -> пишемо в downloads.db -> скидаємо кеші, щоб екрани взяли нові дані
class DownloadController extends Notifier<DownloadState> {
  @override
  DownloadState build() => const DownloadState();

  /// Завантажує переклад і зберігає на пристрої. [versification] — нумерація
  /// Псалмів: kMasoretic або kLxx. true — успіх.
  Future<bool> install(RemoteTranslation t, String versification) async {
    if (state.busy != null) return false;
    state = DownloadState(busy: t.code);
    try {
      final all = await ref.read(translationCatalogProvider).download(t.code);
      // лише канонічні книги 1–66 (нумерація другоканонічних у сервісів різна)
      final verses = all.where((v) => v.book >= 1 && v.book <= 66).toList();
      if (verses.isEmpty) throw const FormatException('у файлі немає віршів');
      final store = await ref.read(downloadsProvider.future);
      await store.install(
          Translation('$kDownloadedPrefix${t.code}', t.name, t.code, versification),
          t.language,
          verses);
      _refresh();
      state = const DownloadState();
      return true;
    } catch (e) {
      state = DownloadState(error: 'Не вдалося завантажити ${t.code}: $e');
      return false;
    }
  }

  Future<void> remove(String id) async {
    await (await ref.read(downloadsProvider.future)).uninstall(id);
    _refresh();
  }

  void _refresh() {
    ref.invalidate(translationsProvider);
    ref.invalidate(chapterProvider);
    ref.invalidate(passageProvider);
  }
}

// провайдер завантаження
final downloadControllerProvider =
    NotifierProvider<DownloadController, DownloadState>(DownloadController.new);
