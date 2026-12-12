# Logos Reader (app)

Flutter-застосунок: 3 екрани (Головна, Читання, Збережене), 1 або 2 переклади поруч.

## Перший запуск
```
cd app
flutter create --project-name logos_reader --platforms=android,ios .
git checkout -- lib pubspec.yaml 2>/dev/null   # якщо create щось перезаписав
rm -f test/widget_test.dart                     # шаблонний тест не потрібен
flutter pub get
flutter analyze
flutter test
flutter run
```
Android: `minSdkVersion` у `android/app/build.gradle` має бути не нижче 21 (sqflite).

## Дані
`assets/texts.db` збирається з `../data/translations/*.json`:
```
python tools/build_texts.py
```
Після перезбирання збільш `kTextsDbRevision` у `lib/data/texts_db.dart`,
інакше застосунок лишить стару копію бази.

## Відомі обмеження MVP
- Євангеліє й Апостол дня беруться з календаря УГКЦ на 2026 рік (assets/readings_ugcc.json); поза 2026 роком і в дні, коли читань Літургії немає, показується тимчасове послідовне читання.
- Пошуку, сповіщень і завантаження перекладів немає.

## Іконка, заставка, шрифти
- Логотип: `assets/icon/` (`icon.png`, `icon_fg.png`, `splash.png`). Після зміни логотипу:
  `dart run flutter_launcher_icons` і `dart run flutter_native_splash:create`
  (налаштування в кінці `pubspec.yaml`, фон `#BF8C60`).
- Шрифти тексту Писання: `assets/fonts/` (ліцензії в `LICENSES.txt`), вибір у шестерні на головній.
- Колекції цитат лежать у `user.db` (версія 3: таблиці `playlists`, `playlist_items`).
