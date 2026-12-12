import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import '../providers.dart';
import 'collections.dart';
import 'common.dart';

// фільтр за видом: усі, тільки цитати (без нотатки), тільки нотатки
/// Вид запису: цитата (без нотатки) чи нотатка.
enum _Kind { all, quotes, notes }

// екран "збережене": список цитат і нотаток з фільтрами. Stateful бо вибрані фільтри (_kind, _color, ...) живуть тут, а не в провайдері
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  // вибрані фільтри. null означає "без обмеження"
  _Kind _kind = _Kind.all;
  int? _color; // null — усі кольори
  int? _bookId; // null — усі книги
  int? _listId; // null — усі колекції

  @override
  Widget build(BuildContext context) {
    // saved це AsyncValue, тому нижче saved.when(loading/error/data)
    final saved = ref.watch(savedProvider);
    final books = ref.watch(booksProvider).valueOrNull ?? const <Book>[];
    final tr = ref.watch(translationsProvider).valueOrNull;
    final pl = ref.watch(playlistsProvider).valueOrNull ?? const PlaylistsState();
    // Якщо вибрану колекцію видалили — фільтр скидається.
    // якщо вибрану колекцію видалили, фільтр скидається в null
    final listId = pl.lists.any((p) => p.id == _listId) ? _listId : null;
    final t = Theme.of(context).textTheme;

    // назва книги по id (для підписів і списку фільтра)
    String bookName(int id) {
      final m = books.where((b) => b.id == id);
      return m.isEmpty ? '?' : m.first.nameUk;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          // заголовок екрану
          child: Text('Збережене', style: t.headlineSmall),
        ),
        Expanded(
          // Expanded щоб список зайняв решту екрану під заголовком
          child: saved.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Помилка: $e')),
            data: (all) {
              // нічого не збережено: показуємо підказку по центру
              if (all.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Поки порожньо.\nУ «Читанні» торкніться вірша (або кількох), щоб зберегти цитату чи нотатку або додати її в колекцію.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              // застосовуємо всі фільтри разом: кожен return false відкидає запис. s.id ?? -1 бо id у нового запису може бути null
              final items = all.where((s) {
                if (_kind == _Kind.quotes && s.note != null) return false;
                if (_kind == _Kind.notes && s.note == null) return false;
                if (_color != null && s.color != _color) return false;
                if (_bookId != null && s.bookId != _bookId) return false;
                if (listId != null && !pl.contains(listId, s.id ?? -1)) return false;
                return true;
              }).toList();
              // які книги є в збережених, у порядку як в біблії (для випадаючого списку)
              final bookIds = {for (final s in all) s.bookId}.toList()
                ..sort((a, b) {
                  final ia = books.indexWhere((x) => x.id == a);
                  final ib = books.indexWhere((x) => x.id == b);
                  return ia.compareTo(ib);
                });

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // блок фільтрів зверху
                  _filters(context, bookIds, bookName, pl, listId),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    // лічильник: скільки показано з скількох
                    child: Text('Записів: ${items.length} з ${all.length}',
                        style: t.bodySmall),
                  ),
                  Expanded(
                    // ListView.builder малює тільки те що видно на екрані, тому швидкий навіть з сотнями записів. itemBuilder викликається для кожного елемента
                    child: items.isEmpty
                        ? const Center(child: Text('Нічого не знайдено за фільтром.'))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: items.length,
                            itemBuilder: (context, i) =>
                                _tile(context, items[i], bookName, tr, pl),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // будує всі фільтри: колекції, вид, колір, книга. метод а не клас, бо йому потрібний setState цього екрану
  Widget _filters(BuildContext context, List<int> bookIds,
      String Function(int) bookName, PlaylistsState pl, int? listId) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              // рядок колекцій гортається вбік
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    // ChoiceChip це кнопка-таблетка яку можна вибрати (selected). натиснули "усі" то фільтр знімається
                    label: const Text('Усі колекції'),
                    selected: listId == null,
                    onSelected: (_) => setState(() => _listId = null),
                  ),
                ),
                for (final p in pl.lists)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(p.name),
                      // натиснули вибрану колекцію ще раз то фільтр знімається (тоггл)
                      selected: listId == p.id,
                      onSelected: (_) =>
                          setState(() => _listId = listId == p.id ? null : p.id),
                    ),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.playlist_add, size: 18),
                  // ActionChip це кнопка без вибору. відкриває керування колекціями
                  label: const Text('Колекції'),
                  onPressed: () => showCollectionsManager(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // три кнопки: усі / цитати / нотатки
          SegmentedButton<_Kind>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Kind.all, label: Text('Усі')),
              ButtonSegment(value: _Kind.quotes, label: Text('Цитати')),
              ButtonSegment(value: _Kind.notes, label: Text('Нотатки')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 8),
          Row(children: [
            // колір: "усі" і кружечки, повторне натискання на колір знімає фільтр
            const Text('Колір: '),
            const SizedBox(width: 4),
            ChoiceChip(
              label: const Text('усі'),
              selected: _color == null,
              onSelected: (_) => setState(() => _color = null),
            ),
            const SizedBox(width: 6),
            for (var i = 0; i < kSavedColors.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _color = _color == i ? null : i),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: kSavedColors[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 3,
                        color: _color == i
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.transparent,
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          // випадаючий список книг. value перевіряємо через contains, бо вибрану книгу могли видалити зі збереженого
          DropdownButton<int?>(
            isExpanded: true,
            value: bookIds.contains(_bookId) ? _bookId : null,
            hint: const Text('Усі книги'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('Усі книги')),
              for (final id in bookIds)
                DropdownMenuItem<int?>(value: id, child: Text(bookName(id))),
            ],
            onChanged: (v) => setState(() => _bookId = v),
          ),
        ],
      ),
    );
  }

  // одна картка запису: смужка кольору, підпис, меню, текст, нотатка, колекції, дата
  Widget _tile(BuildContext context, SavedItem s, String Function(int) bookName,
      List<Translation>? tr, PlaylistsState pl) {
    final t = Theme.of(context).textTheme;
    // коротка назва перекладу з якого цитата (з кількох перекладів шукаємо потрібний)
    final tm = tr?.where((x) => x.id == s.translationId);
    final trName = (tm == null || tm.isEmpty) ? '' : tm.first.short;
    final created = DateTime.fromMillisecondsSinceEpoch(s.createdAt);
    final col = savedColor(s.color);
    final ap = ref.watch(appearanceProvider);
    // в яких колекціях лежить запис
    final inLists = s.id == null ? const <Playlist>[] : pl.of(s.id!);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // тап по картці відкриває це місце у вкладці "читання" з підсвіченими віршами
        onTap: () => ref.read(readerProvider.notifier).open(s.bookId, s.chapter,
            from: s.verseFrom, to: s.verseTo),
        // IntrinsicHeight щоб кольорова смужка зліва була на всю висоту картки
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // смужка кольору запису
              Container(width: 8, color: col),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                              '${savedLabel(s, bookName(s.bookId))}  ·  $trName',
                              style: t.labelLarge),
                        ),
                        // меню "три крапки": редагувати нотатку і колір, у колекції, видалити. v це value вибраного пункту
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              final res = await showNoteDialog(context,
                                  initial: s.note, color: s.color);
                              if (res != null) {
                                await ref
                                    .read(savedProvider.notifier)
                                    .edit(s.edited(res.note, res.color));
                              }
                            } else if (v == 'lists' && s.id != null) {
                              await showAddToCollections(context, s.id!);
                            } else if (v == 'delete' && s.id != null) {
                              await ref.read(savedProvider.notifier).remove(s.id!);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                                value: 'edit', child: Text('Нотатка і колір')),
                            PopupMenuItem(
                                value: 'lists', child: Text('У колекції…')),
                            PopupMenuItem(value: 'delete', child: Text('Видалити')),
                          ],
                        ),
                      ]),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.text,
                                style: ap.scripture(t.bodyLarge),
                                // текст обрізаємо до 6 рядків з "…" щоб картки були не гігантські
                                maxLines: 6,
                                overflow: TextOverflow.ellipsis),
                            if (s.note != null) ...[
                              const SizedBox(height: 8),
                              Text(s.note!,
                                  style: t.bodyMedium
                                      ?.copyWith(fontStyle: FontStyle.italic)),
                            ],
                            if (inLists.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              // молочні таблетки з назвами колекцій. Wrap переносить на новий рядок
                              Wrap(spacing: 6, runSpacing: 4, children: [
                                for (final p in inLists)
                                  Chip(
                                    backgroundColor: kMilk,
                                    side: BorderSide.none,
                                    label: Text(p.name,
                                        style: const TextStyle(color: kOnMilk)),
                                    avatar: const Icon(Icons.folder_outlined,
                                        size: 16, color: kOnMilk),
                                    // компактніша таблетка (менші відступи)
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                              ]),
                            ],
                            const SizedBox(height: 6),
                            Text(ukDateShort(created), style: t.bodySmall),
                          ],
                        ),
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
}
