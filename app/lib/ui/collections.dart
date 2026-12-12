import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

// маленький діалог з полем для назви колекції. initial це стара назва (коли перейменовуємо). textCapitalization робить першу букву великою
/// Запитує назву колекції. null — скасовано або порожньо.
Future<String?> askCollectionName(BuildContext context,
    {String? initial, String title = 'Нова колекція'}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
            border: OutlineInputBorder(), hintText: 'Наприклад: Про любов'),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Скасувати')),
        FilledButton(
            onPressed: () {
              final t = c.text.trim();
              Navigator.pop(ctx, t.isEmpty ? null : t);
            },
            child: const Text('Зберегти')),
      ],
    ),
  );
}

// вікно для вже збереженого запису: галочки по колекціях. кожна галочка одразу пишеться в базу
/// Вікно «У які колекції входить цей запис»: галочки + створення нової.
Future<void> showAddToCollections(BuildContext context, int savedId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddToCollectionsSheet(savedId: savedId),
    );

// саме це вікно. savedId це який запис ми розкладаємо по колекціях
class _AddToCollectionsSheet extends ConsumerWidget {
  const _AddToCollectionsSheet({required this.savedId});
  final int savedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pl = ref.watch(playlistsProvider).valueOrNull ?? const PlaylistsState();
    final n = ref.read(playlistsProvider.notifier);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Додати в колекцію',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (pl.lists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Колекцій ще немає. Створіть першу, наприклад «Про любов».'),
              ),
            for (final p in pl.lists)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                // галочка стоїть якщо запис вже в цій колекції, при зміні одразу додаємо/забираємо
                value: pl.contains(p.id, savedId),
                onChanged: (v) => n.setMember(p.id, savedId, v ?? false),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add),
              title: const Text('Нова колекція'),
              onTap: () async {
                final name = await askCollectionName(context);
                if (name == null) return;
                // створили нову колекцію і одразу поклали в неї запис
                final id = await n.create(name);
                await n.setMember(id, savedId, true);
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Готово')),
            ),
          ],
        ),
      ),
    );
  }
}

// вікно ПЕРЕД збереженням. повертає набір id колекцій, порожній набір це "без колекції", null це закрили вікно (тоді не зберігаємо)
/// Перед збереженням цитати чи нотатки: у які колекції її покласти.
/// Порожній набір означає «нікуди»; null — користувач закрив вікно (скасувати).
Future<Set<int>?> pickCollections(BuildContext context) =>
    showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _PickSheet(),
    );

// Stateful бо галочки ще не в базі, їх тримаємо в _chosen поки не натиснуть "додати"
class _PickSheet extends ConsumerStatefulWidget {
  const _PickSheet();

  @override
  ConsumerState<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends ConsumerState<_PickSheet> {
  // тут id колекцій які відмітили галочками (Set щоб не було повторів)
  final _chosen = <int>{};

  @override
  Widget build(BuildContext context) {
    final pl = ref.watch(playlistsProvider).valueOrNull ?? const PlaylistsState();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Додати в колекцію?',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final p in pl.lists)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                // тут галочки міняють тільки _chosen через setState, а не базу
                value: _chosen.contains(p.id),
                onChanged: (v) => setState(() =>
                    v == true ? _chosen.add(p.id) : _chosen.remove(p.id)),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add),
              title: const Text('Нова колекція'),
              onTap: () async {
                final name = await askCollectionName(context);
                if (name == null) return;
                final id = await ref.read(playlistsProvider.notifier).create(name);
                // нова колекція одразу відмічається галочкою. mounted перевіряє що вікно ще є
                if (mounted) setState(() => _chosen.add(id));
              },
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                    // "без колекції": віддаємо порожній набір, запис зберігається нікуди не додаючись
                    onPressed: () => Navigator.pop(context, <int>{}),
                    child: const Text('Без колекції')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                    // кнопка "додати" сіра поки нічого не вибрано. Set.of робить копію щоб не віддавати наш внутрішній набір
                    onPressed: _chosen.isEmpty
                        ? null
                        : () => Navigator.pop(context, Set<int>.of(_chosen)),
                    child: const Text('Додати')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

// вікно керування: створити, перейменувати, видалити колекцію
/// Керування колекціями: створити, перейменувати, видалити.
Future<void> showCollectionsManager(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ManagerSheet(),
    );

// саме вікно керування. видалення колекції не видаляє цитати
class _ManagerSheet extends ConsumerWidget {
  const _ManagerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pl = ref.watch(playlistsProvider).valueOrNull ?? const PlaylistsState();
    final n = ref.read(playlistsProvider.notifier);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Колекції', style: t.titleLarge),
            const SizedBox(height: 4),
            Text('Видалення колекції не видаляє цитати: вони лишаються у «Збереженому».',
                style: t.bodySmall),
            const SizedBox(height: 8),
            for (final p in pl.lists)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name),
                // скільки записів в колекції (якщо нема даних то 0)
                subtitle: Text('Цитат: ${pl.members[p.id]?.length ?? 0}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Перейменувати',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      final name = await askCollectionName(context,
                          initial: p.name, title: 'Нова назва');
                      if (name != null) await n.rename(p.id, name);
                    },
                  ),
                  IconButton(
                    tooltip: 'Видалити колекцію',
                    icon: const Icon(Icons.delete_outline),
                    // видаляє колекцію (цитати лишаються в "збереженому")
                    onPressed: () => n.remove(p.id),
                  ),
                ]),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add),
              title: const Text('Нова колекція'),
              onTap: () async {
                final name = await askCollectionName(context);
                if (name != null) await n.create(name);
              },
            ),
          ],
        ),
      ),
    );
  }
}
