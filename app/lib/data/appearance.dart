// тема: як в системі, світла, темна
/// Тема застосунку: за системою, світла або темна.
enum AppTheme { system, light, dark }

// один варіант шрифта в налаштуваннях.
// family це шрифт вбудований в застосунок, google це шрифт з google fonts (качається один раз).
/// Шрифт тексту. [family] — шрифт, вбудований у застосунок (assets/fonts,
/// pubspec.yaml); [google] — назва шрифту Google Fonts (завантажується з
/// інтернету один раз і кешується на пристрої).
class FontChoice {
  const FontChoice(this.key, this.label, {this.family, this.google});
  final String key;
  final String label;
  final String? family;
  final String? google;
}

// список шрифтів. порядок тут це порядок стрілок в налаштуваннях
const kFonts = [
  FontChoice('manrope', 'Manrope', google: 'Manrope'),
  FontChoice('serif', 'З засічками (Liberation Serif)', family: 'LiberationSerif'),
  FontChoice('book', 'Книжковий (DejaVu Serif)', family: 'DejaVuSerif'),
  FontChoice('sans', 'Без засічок (Carlito)', family: 'Carlito'),
  FontChoice('kids', 'Дитячий (Comic Relief)', family: 'ComicRelief'),
];

// один варіант кольору тексту. argb пустий то колір бере з теми
/// Колір тексту Писання. [argb] == null — за темою.
class TextColorChoice {
  const TextColorChoice(this.name, this.argb);
  final String name;
  final int? argb;
}

// кружечки з кольорами в налаштуваннях
const kTextColors = [
  TextColorChoice('За темою', null),
  TextColorChoice('Чорний', 0xFF000000),
  TextColorChoice('Темно-коричневий', 0xFF4A3426),
  TextColorChoice('Темно-синій', 0xFF1F2A44),
  TextColorChoice('Бордовий', 0xFF800020),
  TextColorChoice('Зелений', 0xFF1E4D2B),
  TextColorChoice('Сірий', 0xFF5F6368),
  TextColorChoice('Молочний', 0xFFFFF1D6),
  TextColorChoice('Білий', 0xFFFFFFFF),
];

// межі і стандартний розмір тексту (в sp)
const kFontSizeMin = 14.0;
const kFontSizeMax = 28.0;
const kFontSizeDefault = 17.0;

// те що користувач вибрав у шестерні: тема, шрифт, розмір, колір. зберігається через SettingsStore
/// Вигляд застосунку, який вибирає користувач (зберігається в shared_preferences).
class Appearance {
  const Appearance({
    this.theme = AppTheme.system,
    this.fontKey = 'manrope',
    this.fontSize = kFontSizeDefault,
    this.textColor,
  });
  final AppTheme theme;
  final String fontKey;
  final double fontSize; // розмір тексту Писання, sp
  final int? textColor; // ARGB; null — за темою

  // повертає вибраний шрифт, а якщо ключ незнайомий то перший зі списку
  FontChoice get font =>
      kFonts.firstWhere((f) => f.key == fontKey, orElse: () => kFonts.first);

  // копія з зміненими полями. clearTextColor треба щоб повернути колір "за темою" (null через звичайний параметр не поставиш)
  Appearance copyWith({
    AppTheme? theme,
    String? fontKey,
    double? fontSize,
    int? textColor,
    bool clearTextColor = false,
  }) =>
      Appearance(
        theme: theme ?? this.theme,
        fontKey: fontKey ?? this.fontKey,
        fontSize: fontSize ?? this.fontSize,
        textColor: clearTextColor ? null : (textColor ?? this.textColor),
      );
}
