import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/appearance.dart';
import '../data/models.dart';
import '../providers.dart';
import 'download_screen.dart';

// назви днів і місяців для української дати (в intl не лізли щоб було простіше)
const _weekdays = [
  'Понеділок', 'Вівторок', 'Середа', 'Четвер', 'Пʼятниця', 'Субота', 'Неділя'
];
const _months = [
  'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
  'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня'
];

// дата повністю: "Субота, 12 грудня 2026" (для головного екрану)
String ukDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

// коротка дата без дня тижня (для збережених)
String ukDateShort(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Палітра кольорів збережених цитат і нотаток (індекс зберігається в user.db).
const kSavedColors = [
  Color(0xFFFFB300), // жовтий
  Color(0xFF29B6F6), // блакитний
  Color(0xFFEC407A), // рожевий
  Color(0xFF9575CD), // фіолетовий
  Color(0xFFFF7043), // помаранчевий
];
// назви цих кольорів, показуються як підказка (Tooltip) при довгому натисканні
const kSavedColorNames = [
  'Жовтий', 'Блакитний', 'Рожевий', 'Фіолетовий', 'Помаранчевий'
];

// з номера кольору в базі робить справжній Color. clamp щоб не вийти за межі списку
Color savedColor(int index) => kSavedColors[index.clamp(0, kSavedColors.length - 1)];

// якщо шрифт з google то беремо через GoogleFonts, інакше звичайний вбудований (family)
/// Застосовує шрифт [f] до стилю [st].
TextStyle fontStyleFor(FontChoice f, TextStyle st) => f.google != null
    ? GoogleFonts.getFont(f.google!, textStyle: st)
    : st.copyWith(fontFamily: f.family);

// extension додає метод scripture() до Appearance. так ми беремо стиль тексту біблії в одному місці: шрифт, розмір, колір. delta це на скільки менше/більше від основного розміру
/// Стиль тексту Писання за налаштуваннями користувача (шрифт і розмір).
extension AppearanceStyle on Appearance {
  TextStyle scripture(TextStyle? base, {double delta = 0}) => fontStyleFor(
      font,
      (base ?? const TextStyle()).copyWith(
          fontSize: fontSize + delta,
          height: 1.45,
          color: textColor == null ? null : Color(textColor!)));
}

/// Колір другого перекладу (смужка збоку і його назва внизу).
const kSecondTranslationColor = Color(0xFF800020); // бордовий

/// Бордовий на темному тлі нечитабельний, тому для тексту в темній темі світліший.
Color secondTranslationTextColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFE08AA0)
        : kSecondTranslationColor;

/// Молочний колір підтверджень «Збережено…» і підписів колекцій.
const kMilk = Color(0xFFFFF4DC);
const kOnMilk = Color(0xFF4A3A28);

SnackBar milkSnackBar(String text) => SnackBar(
      backgroundColor: kMilk,
      content: Text(text, style: const TextStyle(color: kOnMilk)),
    );

// ряд кольорових кружечків. selected це який зараз вибраний, onChanged викликається коли тицьнули інший.
// StatelessWidget бо сам нічого не пам'ятає, все приходить ззовні.
/// Ряд кружечків для вибору кольору.
class ColorChips extends StatelessWidget {
  const ColorChips({super.key, required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < kSavedColors.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Tooltip(
              message: kSavedColorNames[i],
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onChanged(i),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: kSavedColors[i],
                    shape: BoxShape.circle,
                    border: Border.all(
                      width: 3,
                      color: i == selected
                          ? Theme.of(context).colorScheme.onSurface
                          : Colors.transparent,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// що повертає діалог нотатки: текст (null якщо пустий) і колір
class NoteResult {
  const NoteResult(this.note, this.color);
  final String? note; // null — без нотатки
  final int color;
}

// діалог нотатки. initial це текст що вже є (коли редагуємо), pickColor чи показувати вибір кольору.
// повертає null якщо натиснули "скасувати".
/// Діалог нотатки з вибором кольору. null — скасовано.
Future<NoteResult?> showNoteDialog(
  BuildContext context, {
  String? initial,
  int color = 0,
  bool pickColor = true,
  String title = 'Нотатка',
}) {
  final c = TextEditingController(text: initial);
  var col = color;
  return showDialog<NoteResult>(
    context: context,
    // StatefulBuilder потрібен щоб у діалозі працював setState (міняти колір всередині діалога)
    builder: (_) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(title),
        content: Column(
          // колонка займає тільки стільки місця скільки треба (інакше вікно було б на весь екран)
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: c,
              autofocus: true,
              // поле росте від 2 до 5 рядків
              maxLines: 5,
              minLines: 2,
              decoration: const InputDecoration(
                  border: OutlineInputBorder(), hintText: 'Ваші думки…'),
            ),
            if (pickColor) ...[
              const SizedBox(height: 16),
              const Text('Колір'),
              const SizedBox(height: 8),
              ColorChips(selected: col, onChanged: (i) => setState(() => col = i)),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Скасувати')),
          FilledButton(
              onPressed: () {
                final t = c.text.trim();
                Navigator.pop(context, NoteResult(t.isEmpty ? null : t, col));
              },
              child: const Text('Зберегти')),
        ],
      ),
    ),
  );
}

// нижнє вікно вибору перекладів: перемикач "два переклади", перший, другий і кнопка завантажити.
// ConsumerWidget це віджет який може читати провайдери через ref.
/// Перемикач 1/2 перекладів і вибір перекладів.
class TranslationSheet extends ConsumerWidget {
  const TranslationSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // watch значить екран перемалюється коли налаштування зміняться. read нижче тільки бере notifier щоб викликати методи
    final eff = ref.watch(effectiveSettingsProvider).valueOrNull;
    if (eff == null) return const SizedBox(height: 120);
    final n = ref.read(settingsProvider.notifier);
    final others = eff.all.where((t) => t.id != eff.t1.id).toList();

    // SafeArea щоб вікно не заходило під системні кнопки знизу
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Переклади', style: Theme.of(context).textTheme.titleLarge),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Показувати два переклади'),
              subtitle: eff.t2 == null
                  ? const Text('Потрібно щонайменше два переклади')
                  : null,
              value: eff.dual,
              // якщо onChanged = null то перемикач сірий і не тискається
              onChanged: eff.t2 == null ? null : n.setDual,
            ),
            const Text('Перший переклад'),
            DropdownButton<String>(
              isExpanded: true,
              value: eff.t1.id,
              items: [
                for (final t in eff.all)
                  DropdownMenuItem(value: t.id, child: Text(t.name))
              ],
              onChanged: (v) => v == null ? null : n.setT1(v),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Container(width: 4, height: 16, color: kSecondTranslationColor),
              const SizedBox(width: 6),
              const Text('Другий переклад'),
            ]),
            DropdownButton<String>(
              isExpanded: true,
              value: eff.t2?.id,
              items: [
                for (final t in others)
                  DropdownMenuItem(value: t.id, child: Text(t.name))
              ],
              onChanged:
                  eff.dual ? (v) => v == null ? null : n.setT2(v) : null,
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              icon: const Icon(Icons.download),
              // закриваємо це вікно (pop) і відкриваємо екран завантаження
              label: const Text('Завантажити переклади…'),
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                showDownloadTranslations(nav.context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// текст кількох віршів одним абзацом з маленькими номерами. maxLines обрізає з "…" (для карток на головній)
/// Номери віршів + текст одним абзацом (для карток).
class VersesText extends StatelessWidget {
  const VersesText(this.verses, {super.key, this.style, this.maxLines});
  final List<MapEntry<int, String>> verses;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.bodyMedium!;
    if (verses.isEmpty) return Text('—', style: base);
    return Text.rich(
      TextSpan(children: [
        for (final v in verses) ...[
          TextSpan(
              text: '${v.key} ',
              style: base.copyWith(
                  fontSize: (base.fontSize ?? 14) * 0.75,
                  color: Theme.of(context).colorScheme.primary)),
          TextSpan(text: '${v.value} '),
        ]
      ]),
      style: base,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

// підпис типу "Івана 3:16" або "Івана 3:16-18" для збереженого
/// Підпис «Книга глава:вірші» для збереженого запису.
String savedLabel(SavedItem s, String bookName) => s.verseFrom == s.verseTo
    ? '$bookName ${s.chapter}:${s.verseFrom}'
    : '$bookName ${s.chapter}:${s.verseFrom}-${s.verseTo}';
