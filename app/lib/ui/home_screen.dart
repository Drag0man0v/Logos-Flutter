import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../data/psalms.dart';
import '../data/readings.dart';
import '../providers.dart';
import 'common.dart';
import 'settings_sheet.dart';

// головний екран: дата з шестернею і три картки (вірш дня, євангеліє, апостол).
// самі дані не рахує, бере з провайдерів. тому він простий.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // daily це вірш і запасні читання, readings це читання з календаря угкц
    final daily = ref.watch(dailyProvider);
    final readings = ref.watch(dayReadingsProvider);
    final today = ref.watch(clockProvider)();
    if (daily.hasError) {
      return Center(child: Text('Помилка: ${daily.error}'));
    }
    final d = daily.valueOrNull;
    // поки дані не готові показуємо колесо завантаження
    if (d == null) return const Center(child: CircularProgressIndicator());

    final r = readings.valueOrNull;
    final loading = readings.isLoading;

    // розкладає список читань в один список посилань (одне читання може бути з кількох кусків)
    List<BibleRef> refsOf(List<ReadingItem> items) =>
        [for (final i in items) ...i.refs];

    // Підпис лише тоді, коли читання не з календаря (у JSON немає запису).
    // підпис показуємо тільки коли читання НЕ з календаря. поки вантажиться теж без підпису
    String? hint(bool fromCalendar) => (fromCalendar || loading)
        ? null
        : 'Просто пораховано: у календарі на цю дату читання немає, '
            'тому сьогодні інше читання.';

    final gospel = refsOf(r?.gospel ?? const []);
    final epistle = refsOf(r?.epistle ?? const []);

    // потягнути вниз щоб оновити читання. onRefresh скидає провайдер і чекає нове значення
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dayReadingsProvider);
        await ref.read(dayReadingsProvider.future);
      },
      child: ListView(
        // без цього потягнути вниз не вийде коли контенту мало і він не скролиться
        physics: const AlwaysScrollableScrollPhysics(),
        // відступ 16 з усіх боків від краю екрану
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Expanded(
              child: Text(ukDate(today),
                  style: Theme.of(context).textTheme.headlineSmall),
            ),
            IconButton(
              // шестерня справа зверху. tooltip це підказка при довгому натисканні, onPressed відкриває налаштування
              tooltip: 'Налаштування',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => showSettingsSheet(context),
            ),
          ]),
          const SizedBox(height: 4),
          // картки: title заголовок, passages уривки. якщо в календарі нема, беремо запасне (d.gospel / d.epistle)
          PassageCard(title: 'Вірш дня', passages: [d.verse]),
          const SizedBox(height: 12),
          PassageCard(
              title: 'Євангеліє дня',
              passages: gospel.isNotEmpty ? gospel : [d.gospel],
              hint: hint(gospel.isNotEmpty)),
          const SizedBox(height: 12),
          PassageCard(
              title: 'Апостол дня',
              passages: epistle.isNotEmpty ? epistle : [d.epistle],
              hint: hint(epistle.isNotEmpty)),
        ],
      ),
    );
  }
}

// картка з одним або кількома уривками. тап по ній відкриває перший уривок у вкладці "читання". hint це маленький підпис знизу (не обов'язковий)
/// Картка з одним або кількома уривками; тап відкриває перший у «Читанні».
class PassageCard extends ConsumerWidget {
  const PassageCard({
    super.key,
    required this.title,
    required this.passages,
    this.hint,
  });
  final String title;
  final List<BibleRef> passages;
  final String? hint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final books = ref.watch(booksProvider).valueOrNull;
    final eff = ref.watch(effectiveSettingsProvider).valueOrNull;
    // поки книги чи налаштування не готові, показуємо пусту картку такої ж висоти (щоб не стрибало)
    if (books == null || eff == null) {
      return const Card(child: SizedBox(height: 96));
    }
    // шукає книгу по коду usfm (немає то null)
    Book? bookOf(BibleRef p) {
      final m = books.where((b) => b.usfm == p.usfm);
      return m.isEmpty ? null : m.first;
    }

    // показуємо максимум 3 куски, решта як "… ще N"
    final shown = passages.take(3).toList();
    final first = bookOf(passages.first);
    // підпис над текстом: назви всіх кусків через "; "
    final label = passages
        .map((p) => p.label(bookOf(p)?.nameUk ?? p.usfm))
        .join('; ');

    return Card(
      // обрізає вміст по закруглених кутах картки, щоб хвиля від натискання не вилазила
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // InkWell робить картку натискною. при тапі відкриваємо читання з номером глави в нумерації вибраного перекладу (convertChapter, для псалмів)
        onTap: first == null
            ? null
            : () => ref.read(readerProvider.notifier).open(
                first.id,
                convertChapter(passages.first.usfm, passages.first.chapter,
                    kMasoretic, eff.t1.versification),
                from: passages.first.from,
                to: passages.first.to),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(title, style: t.labelLarge)),
              ]),
              Text(label, style: t.titleMedium),
              const SizedBox(height: 8),
              for (final p in shown)
                _Segment(passage: p, book: bookOf(p), eff: eff, many: shown.length > 1),
              if (passages.length > shown.length)
                Text('… ще ${passages.length - shown.length}', style: t.bodySmall),
              if (hint != null) ...[
                const SizedBox(height: 8),
                Text(hint!, style: t.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// один кусок тексту в картці. підкреслення в назві означає що клас тільки для цього файла. показує тільки перший переклад
class _Segment extends ConsumerWidget {
  const _Segment(
      {required this.passage,
      required this.book,
      required this.eff,
      required this.many});
  final BibleRef passage;
  final Book? book;
  final EffectiveSettings eff;
  final bool many;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    if (book == null) return Text('${passage.usfm}: книги немає в базі');
    // На головній завжди один переклад (перший), навіть якщо в «Читанні» увімкнено два.
    // беремо вірші цього куска з бази через passageProvider (maxLines нижче: 3 рядки якщо кусків кілька, інакше 6)
    final p1 = ref.watch(passageProvider(PassageKey(eff.t1.id, book!.id, passage)));
    final ap = ref.watch(appearanceProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (many) Text(passage.label(book!.nameUk), style: t.labelMedium),
          VersesText(p1.valueOrNull ?? const [],
              style: ap.scripture(t.bodyLarge), maxLines: many ? 3 : 6),
        ],
      ),
    );
  }
}
