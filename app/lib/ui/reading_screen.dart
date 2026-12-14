import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../data/models.dart';
import '../providers.dart';
import 'collections.dart';
import 'common.dart';

// вкладка "читання": зверху шапка (книга, глава, стрілки), посередині вірші, знизу підпис перекладів.
// цей клас тільки збирає частини, а кожна частина нижче це окремий клас.
class ReadingScreen extends ConsumerWidget {
  const ReadingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // loc це де ми зараз: книга, глава, вірші що підсвічені
    final loc = ref.watch(readerProvider);
    final books = ref.watch(booksProvider).valueOrNull;
    final eff = ref.watch(effectiveSettingsProvider).valueOrNull;
    if (books == null || eff == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // знаходимо книгу по id, якщо нема то першу (щоб не впасти)
    final book = books.firstWhere((b) => b.id == loc.bookId,
        orElse: () => books.first);
    // ключ для провайдера глави: якщо два переклади то додаємо id другого, інакше null
    final key = ChapterKey(
        book.id, loc.chapter, eff.t1.id, eff.dual ? eff.t2!.id : null);
    final data = ref.watch(chapterProvider(key));

    return Column(
      children: [
        // шапка з вибором книги і глави
        _Header(book: book, loc: loc, eff: eff, books: books),
        // жовтуватий рядок-попередження: показується коли нумерація псалмів у перекладів різна і другий переклад взято з іншої глави
        if (data.valueOrNull?.t2Chapter != null)
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.tertiaryContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              'Інша нумерація: другий переклад показано з глави '
              '${data.valueOrNull!.t2Label ?? data.valueOrNull!.t2Chapter} '
              '(Септуагінта ↔ масоретський текст). '
              '${data.valueOrNull!.t2Remapped ? 'Вірші зіставлено за таблицею відповідності.' : 'Вірші можуть не збігатися.'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: data.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Помилка: $e')),
            // коли глави нема в вибраних перекладах показуємо текст замість пустого екрану
            data: (d) => d.numbers.isEmpty
                ? const Center(
                    child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('У вибраних перекладах цієї глави немає.'),
                  ))
                : _VerseList(
                    // новий ключ => список створюється заново і прокручується до вірша
                    // коли ключ змінився (інша глава, інший переклад) то flutter створює список заново і він прокручується до потрібного вірша. це головне навіщо тут key
                    key: ValueKey(
                        '${book.id}.${loc.chapter}.${loc.from}.${eff.dual}.${eff.t1.id}.${eff.t2?.id}'),
                    book: book,
                    loc: loc,
                    data: d,
                    eff: eff,
                  ),
          ),
        ),
        // смужка внизу з назвами перекладів
        _Footer(eff: eff),
      ],
    );
  }
}

// верхня смужка: стрілка назад, назва "книга глава" (по ній відкривається вибір), стрілка вперед, кнопка перекладів
class _Header extends ConsumerWidget {
  const _Header(
      {required this.book,
      required this.loc,
      required this.eff,
      required this.books});
  final Book book;
  final ReaderLocation loc;
  final EffectiveSettings eff;
  final List<Book> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          IconButton(
            // step(-1) йде на попередню главу, в кінці книги на наступну книгу, і навпаки
            tooltip: 'Попередня глава',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => ref.read(readerProvider.notifier).step(-1),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              // натиснули на назву: відкриваємо вибір книги, потім глави
              onTap: () => _pick(context, ref),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text('${book.nameUk} ${loc.chapter}',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Наступна глава',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => ref.read(readerProvider.notifier).step(1),
          ),
          IconButton(
            // кнопка перекладів: значок інший коли показуємо два (vertical_split), відкриває TranslationSheet
            tooltip: 'Переклади',
            icon: Icon(eff.dual ? Icons.vertical_split : Icons.translate),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => const TranslationSheet(),
            ),
          ),
        ],
      ),
    );
  }

  // вибір книги, потім вибір глави (два вікна одне за одним). після кожного await перевіряємо context.mounted, бо екран міг закритись
  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final b = await showModalBottomSheet<Book>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BookList(books: books),
    );
    if (b == null || !context.mounted) return;
    final count = await (await ref.read(textsRepoProvider.future)).chapterCount(b.id);
    if (!context.mounted) return;
    final ch = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (_) => _ChapterGrid(book: b, count: count),
    );
    if (ch != null) {
      ref.read(readerProvider.notifier).goTo(ReaderLocation(b.id, ch));
    }
  }
}

// підрозділи списку книг (п'ятикнижжя, пророки і т.д.). ключ це назва підрозділу, значення коди книг. порядок книг береться з бази, тут тільки в яку групу яка книга
/// Підрозділи списку книг (за кодом USFM). Другоканонічні книги стоять
/// у своїх підрозділах, як у Септуагінті.
const _bookGroups = <String, List<String>>{
  'П’ятикнижжя': ['GEN', 'EXO', 'LEV', 'NUM', 'DEU'],
  'Історичні книги': [
    'JOS', 'JDG', 'RUT', '1SA', '2SA', '1KI', '2KI', '1CH', '2CH', //
    'EZR', 'NEH', 'EST', 'JDT', 'TOB', '1MA', '2MA', '3MA',
  ],
  'Поетичні й навчальні книги': [
    'PSA', 'JOB', 'PRO', 'ECC', 'SNG', 'WIS', 'SIR',
  ],
  'Пророчі книги': [
    'ISA', 'JER', 'BAR', 'LAM', 'LJE', 'EZK', 'DAN', 'HOS', 'JOL', 'AMO', //
    'OBA', 'JON', 'MIC', 'NAM', 'HAB', 'ZEP', 'HAG', 'ZEC', 'MAL',
  ],
  'Євангелія': ['MAT', 'MRK', 'LUK', 'JHN'],
  'Діяння': ['ACT'],
  'Послання апостола Павла': [
    'ROM', '1CO', '2CO', 'GAL', 'EPH', 'PHP', 'COL', '1TH', '2TH', '1TI', //
    '2TI', 'TIT', 'PHM', 'HEB',
  ],
  'Соборні послання': ['JAS', '1PE', '2PE', '1JN', '2JN', '3JN', 'JUD'],
  'Об’явлення': ['REV'],
};

// в якій групі книга. якщо ніде то пустий рядок (тоді заголовок групи не показуємо)
String _groupOf(String usfm) {
  for (final e in _bookGroups.entries) {
    if (e.value.contains(usfm)) return e.key;
  }
  return '';
}

// вікно зі списком усіх книг. додає великі заголовки "старий/новий завіт" і підзаголовки груп коли вони змінюються
class _BookList extends StatelessWidget {
  const _BookList({required this.books});
  final List<Book> books;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final items = <Widget>[];
    // тут пам'ятаємо в якому завіті і групі ми зараз, щоб заголовок додати один раз при зміні
    bool? nt;
    String? group;
    for (final b in books) {
      final isNt = b.section == 'NT';
      if (isNt != nt) {
        nt = isNt;
        group = null;
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(isNt ? 'Новий Завіт' : 'Старий Завіт',
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        ));
      }
      final g = _groupOf(b.usfm);
      if (g != group) {
        group = g;
        if (g.isNotEmpty) {
          items.add(Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(g,
                style: t.titleSmall
                    ?.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
          ));
        }
      }
      items.add(ListTile(
        dense: true,
        title: Text(b.nameUk),
        // вибрали книгу: закриваємо вікно і віддаємо її тому хто відкрив (_pick)
        onTap: () => Navigator.pop(context, b),
      ));
    }
    return SizedBox(
      // вікно на 75% висоти екрану
      height: MediaQuery.of(context).size.height * 0.75,
      child: ListView(children: items),
    );
  }
}

// вікно з кнопками глав (сітка по 6 в ряд). count це скільки глав
class _ChapterGrid extends StatelessWidget {
  const _ChapterGrid({required this.book, required this.count});
  final Book book;
  final int count;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(book.nameUk, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Flexible(
            child: GridView.count(
              shrinkWrap: true,
              // скільки кнопок в ряду
              crossAxisCount: 6,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var i = 1; i <= count; i++)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => Navigator.pop(context, i),
                    child: Text('$i'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Список віршів. Дотик по вірші починає виділення; наступні дотики
/// розширюють діапазон від першого вибраного вірша. Збережені діапазони
/// підсвічені своїм кольором; дотик по такому віршу відкриває запис.
class _VerseList extends ConsumerStatefulWidget {
  const _VerseList(
      {super.key,
      required this.book,
      required this.loc,
      required this.data,
      required this.eff});
  final Book book;
  final ReaderLocation loc;
  final ChapterData data;
  final EffectiveSettings eff;

  @override
  ConsumerState<_VerseList> createState() => _VerseListState();
}

// тут стан виділення: _anchor перший вибраний вірш, _end другий край, _color колір для нової цитати. Stateful бо це змінюється від дотиків
class _VerseListState extends ConsumerState<_VerseList> {
  int? _anchor;
  int? _end;
  int _color = 0;

  // getter це як поле яке рахується: _selecting чи щось вибрано, _lo і _hi це менший і більший край (бо вибирати можна і вгору)
  bool get _selecting => _anchor != null;
  int get _lo => _anchor! < _end! ? _anchor! : _end!;
  int get _hi => _anchor! < _end! ? _end! : _anchor!;

  // скинути вибір
  void _clear() => setState(() {
        _anchor = null;
        _end = null;
      });

  // дотик по вірші. три випадки: 1) вже щось вибрано: повторний дотик по вибраному знімає його, дотик поза вибором розширює діапазон; 2) вірш уже збережений: показуємо запис; 3) нічого нема: починаємо вибір
  void _onTap(int n, SavedItem? covering, List<SavedItem> items) {
    if (_selecting) {
      setState(() {
        final lo = _lo, hi = _hi;
        if (n >= lo && n <= hi) {
          // повторний дотик по вибраному вірші знімає його з вибору
          if (lo == hi) {
            _anchor = null;
            _end = null;
          } else if (n == lo) {
            _anchor = lo + 1;
            _end = hi;
          } else if (n == hi) {
            _anchor = lo;
            _end = hi - 1;
          } else {
            // дотик усередині: лишається частина до цього вірша
            _anchor = lo;
            _end = n - 1;
          }
        } else {
          // дотик поза вибором розширює його в бік цього вірша
          _anchor = n < lo ? n : lo;
          _end = n > hi ? n : hi;
        }
      });
      return;
    }
    if (covering != null) {
      final all = items.where((s) => n >= s.verseFrom && n <= s.verseTo).toList();
      _showSaved(all);
      return;
    }
    setState(() {
      _anchor = n;
      _end = n;
    });
  }

  // підпис вибраного типу "Івана 3:16-18"
  String _selectionLabel() {
    final b = widget.book.nameUk;
    final c = widget.loc.chapter;
    return _lo == _hi ? '$b $c:$_lo' : '$b $c:$_lo-$_hi';
  }

  // зберігає вибране. кроки: (нотатка?) діалог нотатки -> вікно колекцій -> збираємо текст віршів -> пишемо в базу -> кладемо в колекції -> молочне повідомлення. будь-де можна вийти (return) і тоді нічого не збережеться
  Future<void> _save({required bool withNote}) async {
    final d = widget.data;
    final eff = widget.eff;
    final lo = _lo, hi = _hi;
    String? noteText;
    if (withNote) {
      final res = await showNoteDialog(context,
          color: _color, pickColor: false, title: 'Нотатка до ${_selectionLabel()}');
      if (res == null) return;
      noteText = res.note;
    }
    if (!mounted) return;
    // Куди покласти: в одну чи кілька колекцій або нікуди. null — скасовано.
    final lists = await pickCollections(context);
    if (lists == null || !mounted) return;
    final nums = d.numbers.where((n) => n >= lo && n <= hi).toList();
    final parts = <String>[];
    for (final n in nums) {
      final text = d.text1[n] ?? d.text2[n];
      if (text == null) continue;
      parts.add(lo == hi ? text : '$n $text');
    }
    if (parts.isEmpty) return;
    final firstFrom1 = d.text1[nums.first] != null;
    // з якого перекладу взято текст: з першого, а якщо там нема то з другого
    final tid = firstFrom1 ? eff.t1.id : (eff.t2?.id ?? eff.t1.id);
    // створюємо запис SavedItem. тут копія тексту, щоб запис не залежав від перекладу
    final id = await ref.read(savedProvider.notifier).add(SavedItem(
          bookId: widget.book.id,
          chapter: widget.loc.chapter,
          verseFrom: lo,
          verseTo: hi,
          translationId: tid,
          text: parts.join(' '),
          note: noteText,
          color: _color,
          createdAt: ref.read(clockProvider)().millisecondsSinceEpoch,
        ));
    if (!mounted) return;
    _clear();
    final playlists = ref.read(playlistsProvider.notifier);
    for (final l in lists) {
      await playlists.setMember(l, id, true);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(milkSnackBar(lists.isEmpty
        ? 'Збережено'
        : 'Збережено в колекціях: ${lists.length}'));
  }

  // вікно коли тапнули по вже збереженому вірші: показує записи (їх може бути кілька) з кнопками змінити і видалити
  Future<void> _showSaved(List<SavedItem> items) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final s in items)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          CircleAvatar(radius: 7, backgroundColor: savedColor(s.color)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(savedLabel(s, widget.book.nameUk),
                                style: Theme.of(context).textTheme.titleSmall),
                          ),
                          Text(ukDateShort(
                              DateTime.fromMillisecondsSinceEpoch(s.createdAt))),
                        ]),
                        const SizedBox(height: 8),
                        Text(s.text,
                            maxLines: 4, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 8),
                        Text(
                          s.note ?? 'Без нотатки (збережена цитата)',
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              fontStyle: s.note == null
                                  ? FontStyle.italic
                                  : FontStyle.normal),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () async {
                                final res = await showNoteDialog(sheetContext,
                                    initial: s.note, color: s.color);
                                if (res == null) return;
                                await ref
                                    .read(savedProvider.notifier)
                                    .edit(s.edited(res.note, res.color));
                                if (sheetContext.mounted) Navigator.pop(sheetContext);
                              },
                              child: const Text('Змінити'),
                            ),
                            TextButton(
                              onPressed: () async {
                                await ref.read(savedProvider.notifier).remove(s.id!);
                                if (sheetContext.mounted) Navigator.pop(sheetContext);
                              },
                              child: const Text('Видалити'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final d = widget.data;
    final eff = widget.eff;
    final loc = widget.loc;
    final ap = ref.watch(appearanceProvider);
    final saved = ref.watch(savedProvider).valueOrNull ?? const <SavedItem>[];
    final items = saved
        .where((s) => s.bookId == widget.book.id && s.chapter == loc.chapter)
        .toList();
    // чи є для вірша n збережений запис (щоб підсвітити його кольором запису)
    SavedItem? coverFor(int n) {
      for (final s in items) {
        if (n >= s.verseFrom && n <= s.verseTo) return s;
      }
      return null;
    }

    // Стилі рахуємо один раз, а не для кожного вірша (шрифти Google недешеві).
    final verseStyle = ap.scripture(t.bodyLarge);
    final verse2Style = ap
        .scripture(t.bodyMedium, delta: -1)
        .copyWith(color: ap.textColor == null ? cs.onSurfaceVariant : null);
    // з якого вірша починати показ: якщо відкрили конкретний вірш то його індекс, інакше з початку
    final start = loc.from == null ? 0 : d.numbers.indexOf(loc.from!);

    return Column(
      children: [
        Expanded(
          // це список який вміє одразу стрибнути до потрібного елемента (initialScrollIndex). звичайний ListView так не вміє. builder малює тільки видимі вірші
          child: ScrollablePositionedList.builder(
            initialScrollIndex: start < 0 ? 0 : start,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: d.numbers.length,
            itemBuilder: (context, i) {
              final n = d.numbers[i];
              final cover = coverFor(n);
              final opened =
                  loc.from != null && n >= loc.from! && n <= (loc.to ?? loc.from!);
              // selected: вірш у поточному виборі, cover: збережений, opened: той на який перейшли з "збереженого" чи головної
              final selected = _selecting && n >= _lo && n <= _hi;
              // колір фону вірша. пріоритет: вибраний зараз, потім збережений, потім відкритий з посилання. withValues(alpha) робить колір прозорим
              Color? bg;
              if (selected) {
                // колір обраного для нової цитати видно одразу, до збереження
                bg = savedColor(_color).withValues(alpha: 0.30);
              } else if (cover != null) {
                bg = savedColor(cover.color).withValues(alpha: 0.30);
              } else if (opened) {
                bg = cs.secondaryContainer.withValues(alpha: 0.5);
              }
              return InkWell(
                // дотик по вірші
                onTap: () => _onTap(n, cover, items),
                child: Container(
                  color: bg,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        // колонка для номера вірша фіксованої ширини, щоб текст ішов рівно
                        width: 30,
                        child: Text('$n',
                            style: t.labelMedium?.copyWith(color: cs.primary)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.text1[n] ?? '—', style: verseStyle),
                            // якщо два переклади то під першим текстом другий з бордовою смужкою зліва
                            if (eff.dual) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.only(left: 8),
                                decoration: const BoxDecoration(
                                    border: Border(
                                        left: BorderSide(
                                            color: kSecondTranslationColor,
                                            width: 4))),
                                child: Text(d.text2[n] ?? '—', style: verse2Style),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // значок нотатки справа, якщо в записі є нотатка
                      if (cover?.note != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Icon(Icons.sticky_note_2_outlined,
                              size: 18, color: savedColor(cover!.color)),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        // панель знизу показується тільки поки щось вибрано
        if (_selecting) _selectionBar(context),
      ],
    );
  }

  // панель дій над вибраним: підпис, закрити, колір, кнопки "цитата" і "нотатка". Material з elevation дає тінь зверху
  Widget _selectionBar(BuildContext context) {
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: SafeArea(
        // SafeArea тільки знизу (зверху не треба, там вже список)
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text('Вибрано: ${_selectionLabel()}',
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                IconButton(
                    tooltip: 'Скасувати',
                    icon: const Icon(Icons.close),
                    onPressed: _clear),
              ]),
              const SizedBox(height: 8),
              ColorChips(
                  selected: _color, onChanged: (i) => setState(() => _color = i)),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('Цитата'),
                      onPressed: () => _save(withNote: false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Нотатка'),
                      onPressed: () => _save(withNote: true),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// смужка внизу екрану з назвами перекладів. другий переклад бордовим як і смужка біля тексту
class _Footer extends StatelessWidget {
  const _Footer({required this.eff});
  final EffectiveSettings eff;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme.labelLarge;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: eff.dual
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(eff.t1.short, style: t),
                const SizedBox(width: 16),
                Container(width: 4, height: 18, color: kSecondTranslationColor),
                const SizedBox(width: 6),
                Text(eff.t2!.short,
                    style: t?.copyWith(
                        color: secondTranslationTextColor(context),
                        fontWeight: FontWeight.bold)),
              ],
            )
          : Text(eff.t1.short, textAlign: TextAlign.center, style: t),
    );
  }
}
