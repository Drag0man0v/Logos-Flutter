import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/appearance.dart';
import '../providers.dart';
import 'common.dart';

// відкриває нижнє вікно. isScrollControlled дозволяє вікну бути високим, showDragHandle малює смужку зверху щоб тягнути
/// Налаштування вигляду: тема, розмір і шрифт тексту Писання з прикладом.
Future<void> showSettingsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const SettingsSheet(),
    );

// саме вікно налаштувань: тема, розмір, шрифт, колір. всі зміни одразу зберігаються (appearanceProvider) і працюють на всьому застосунку
class SettingsSheet extends ConsumerWidget {
  const SettingsSheet({super.key});

  // приклад тексту щоб бачити як виглядатиме шрифт, розмір і колір
  static const _sample = 'Слово твоє — світильник нозі моїй і світло стежці моїй.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ap = ref.watch(appearanceProvider);
    final n = ref.read(appearanceProvider.notifier);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    // номер вибраного шрифта в списку (для стрілок і "2 з 5"). toInt бо clamp вертає num
    final fontIndex = kFonts.indexWhere((f) => f.key == ap.fontKey).clamp(0, kFonts.length - 1).toInt();

    return SafeArea(
      child: ConstrainedBox(
        // вікно не вище 88% екрану, далі скрол
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: ListView(
          // список займає стільки місця скільки треба, а не весь екран
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Налаштування', style: t.titleLarge),
            const SizedBox(height: 12),
            Card(
              // картка з прикладом тексту, трохи інший фон щоб виділялась
              color: cs.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_sample, style: ap.scripture(t.bodyLarge)),
              ),
            ),
            const SizedBox(height: 12),
            Text('Тема', style: t.titleSmall),
            const SizedBox(height: 8),
            // три кнопки в ряд: авто, світла, темна. selected це що вибрано, onSelectionChanged записує вибір
            SegmentedButton<AppTheme>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                    value: AppTheme.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('Авто')),
                ButtonSegment(
                    value: AppTheme.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Світла')),
                ButtonSegment(
                    value: AppTheme.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Темна')),
              ],
              selected: {ap.theme},
              onSelectionChanged: (s) => n.setTheme(s.first),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Text('Розмір тексту', style: t.titleSmall)),
              Text('${ap.fontSize.round()}', style: t.titleSmall),
            ]),
            Row(children: [
              const Text('A', style: TextStyle(fontSize: 14)),
              Expanded(
                // повзунок розміру. divisions це кроки по 1, щоб розмір був цілим
                child: Slider(
                  min: kFontSizeMin,
                  max: kFontSizeMax,
                  divisions: (kFontSizeMax - kFontSizeMin).round(),
                  value: ap.fontSize,
                  onChanged: n.setFontSize,
                ),
              ),
              const Text('A', style: TextStyle(fontSize: 26)),
            ]),
            const SizedBox(height: 8),
            Text('Шрифт', style: t.titleSmall),
            const SizedBox(height: 4),
            Row(children: [
              IconButton.filledTonal(
                // стрілка вліво: попередній шрифт. % length щоб після першого йшов останній (по колу)
                tooltip: 'Попередній шрифт',
                icon: const Icon(Icons.chevron_left),
                onPressed: () => n.setFont(kFonts[(fontIndex - 1 + kFonts.length) % kFonts.length].key),
              ),
              Expanded(
                child: Column(children: [
                  Text(ap.font.label, textAlign: TextAlign.center, style: t.labelLarge),
                  const SizedBox(height: 4),
                  Text('Спочатку було Слово',
                      textAlign: TextAlign.center,
                      style: fontStyleFor(ap.font, const TextStyle(fontSize: 22))),
                  Text('${fontIndex + 1} з ${kFonts.length}', style: t.bodySmall),
                ]),
              ),
              IconButton.filledTonal(
                // стрілка вправо: наступний шрифт, після останнього знову перший
                tooltip: 'Наступний шрифт',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => n.setFont(kFonts[(fontIndex + 1) % kFonts.length].key),
              ),
            ]),
            const SizedBox(height: 8),
            const SizedBox(height: 8),
            Text('Колір тексту', style: t.titleSmall),
            const SizedBox(height: 8),
            // кружечки кольорів, Wrap переносить на новий рядок якщо не влазять. spacing це відступ між ними
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in kTextColors)
                Tooltip(
                  message: c.name,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    // натиснули кружечок: зберігаємо колір. null це "за темою" (там буква A)
                    onTap: () => n.setTextColor(c.argb),
                    child: Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.argb == null ? cs.surface : Color(c.argb!),
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 3,
                          color: ap.textColor == c.argb
                              ? cs.primary
                              : cs.outlineVariant,
                        ),
                      ),
                      child: c.argb == null
                          ? Text('A', style: TextStyle(color: cs.onSurface))
                          : null,
                    ),
                  ),
                ),
            ]),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  // кнопка "готово" просто закриває вікно (зміни вже збережені)
                  child: const Text('Готово')),
            ),
          ],
        ),
      ),
    );
  }
}
