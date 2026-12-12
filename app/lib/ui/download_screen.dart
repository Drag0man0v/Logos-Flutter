import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/downloads.dart';
import '../data/psalms.dart';
import '../providers.dart';

// відкриває екран завантаження як нову сторінку поверх (push). назад повертаємось стрілкою
/// Екран «Завантаження перекладів»: список з сервісу, завантажені переклади.
Future<void> showDownloadTranslations(BuildContext context) =>
    Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const DownloadScreen()));

// екран завантаження перекладів. Stateful бо тут є поле пошуку (TextEditingController), яке треба тримати і потім закрити
class DownloadScreen extends ConsumerStatefulWidget {
  const DownloadScreen({super.key});

  @override
  ConsumerState<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends ConsumerState<DownloadScreen> {
  // поле пошуку, на старті в ньому "Ukrain" щоб одразу були українські переклади
  final _filter = TextEditingController(text: 'Ukrain');

  // коли екран закривається, контролер треба вимкнути, інакше витік пам'яті
  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  // діалог з трьох варіантів. повертає "masoretic" або "lxx". через відповідь про псалом 23 ми розуміємо яка там нумерація
  /// Нумерація Псалмів не передається сервісом, тому питаємо користувача.
  Future<String?> _askVersification(RemoteTranslation t) => showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('Нумерація Псалмів у ${t.code}'),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                  'Відкрийте Псалом, що починається словами «Господь — Пастир мій». '
                  'Який у нього номер у цьому перекладі?'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, kMasoretic),
              child: const Text('Псалом 23 (масоретська нумерація)'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, kLxx),
              child: const Text('Псалом 22 (Септуагінта)'),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, kMasoretic),
              child: const Text('Не знаю (буде масоретська)'),
            ),
          ],
        ),
      );

  // спочатку питаємо нумерацію, потім качаємо. mounted перевіряє що екран ще відкритий (після await його могли закрити)
  Future<void> _install(RemoteTranslation t) async {
    final v = await _askVersification(t);
    if (v == null || !mounted) return;
    final ok =
        await ref.read(downloadControllerProvider.notifier).install(t, v);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Завантажено: ${t.name}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // список з сервера (завантаження/помилка/дані), dl це стан того що качається зараз
    final list = ref.watch(remoteTranslationsProvider);
    final dl = ref.watch(downloadControllerProvider);
    // вже завантажені переклади: беремо з усіх тих у яких id починається на "dl-"
    final installed = (ref.watch(translationsProvider).valueOrNull ?? const [])
        .where((x) => x.id.startsWith(kDownloadedPrefix))
        .toList();
    // те що ввели в пошук, малими літерами щоб шукати без різниці регістру
    final q = _filter.text.trim().toLowerCase();

    return Scaffold(
      // верхня смужка з заголовком і стрілкою назад (вона сама з'являється)
      appBar: AppBar(title: const Text('Завантаження перекладів')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
              'Тексти беруться з bolls.life і зберігаються на пристрої, далі їх '
              'можна читати без інтернету.',
              style: t.bodySmall),
          const SizedBox(height: 12),
          if (installed.isNotEmpty) ...[
            Text('Завантажено', style: t.titleSmall),
            for (final x in installed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(x.name),
                subtitle: Text(x.short),
                trailing: IconButton(
                  // кошик: видаляє завантажений переклад (не вбудований)
                  tooltip: 'Видалити з пристрою',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () =>
                      ref.read(downloadControllerProvider.notifier).remove(x.id),
                ),
              ),
            const Divider(),
          ],
          TextField(
            // onChanged: на кожну букву перемальовуємо екран щоб список фільтрувався одразу
            controller: _filter,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Мова або назва (наприклад, Ukrain)',
              border: OutlineInputBorder(),
            ),
          ),
          // якщо була помилка при завантаженні, показуємо її червоним (cs.error)
          if (dl.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(dl.error!, style: TextStyle(color: cs.error)),
            ),
          const SizedBox(height: 8),
          // when розбирає три стани: loading (колесо), error (текст і кнопка ще раз), data (сам список). три крапки "..." вставляють список віджетів в список
          ...list.when(
            loading: () => const [
              Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator())),
            ],
            error: (e, _) => [
              Text('Не вдалося отримати список: $e'),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: () => ref.invalidate(remoteTranslationsProvider),
                    child: const Text('Спробувати ще раз')),
              ),
            ],
            data: (all) {
              // фільтр: лишаємо ті де запит є в мові, назві або коді
              final shown = all
                  .where((x) =>
                      q.isEmpty ||
                      x.language.toLowerCase().contains(q) ||
                      x.name.toLowerCase().contains(q) ||
                      x.code.toLowerCase().contains(q))
                  .toList();
              if (shown.isEmpty) {
                return const [
                  Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Нічого не знайдено. Спробуйте очистити пошук.')),
                ];
              }
              return [
                for (final x in shown)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(x.name),
                    subtitle: Text('${x.code} · ${x.language}'),
                    // якщо цей переклад зараз качається то колесо, інакше кнопка завантажити. поки щось качається інші кнопки вимкнені (onPressed = null)
                    trailing: dl.busy == x.code
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 3))
                        : IconButton(
                            tooltip: 'Завантажити',
                            icon: const Icon(Icons.download),
                            onPressed: dl.busy != null ? null : () => _install(x),
                          ),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}
