# Logos Reader (app)

Flutter-застосунок: 3 екрани (Головна, Читання, Збережене), 1 або 2 переклади поруч (другий можна завантажити), колекції цитат, налаштування вигляду, завантаження додаткових перекладів.

## Запуск
```
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```
Якщо папок `android/` та `ios/` немає (свіжий клон без них), створи їх:
```
flutter create --project-name logos_reader --platforms=android,ios .
git checkout -- lib pubspec.yaml
rm -f test/widget_test.dart
```
Android: `minSdkVersion` у `android/app/build.gradle` має бути не нижче 21 (sqflite).

## Емулятор і телефон
- Емулятор: Android Studio -> Device Manager -> Create Device (Pixel 7, Android 14) -> Play. Далі `flutter devices` і `flutter run -d <id>`.
- Телефон: режим розробника, налагодження USB, кабель, `flutter run`.
- APK: `flutter build apk --release` -> `build/app/outputs/flutter-apk/app-release.apk`.
- iOS без Mac: GitHub Actions "iOS build" (файл `.github/workflows/ios.yml` у корені репозиторію), результат `Logos.ipa` ставиться через Sideloadly.

## Дані
`assets/texts.db` - демонстраційна база з одним перекладом (Куліш, 1903, суспільне надбання). Її зібрано з `../data/translations/ukr-kulish.json`:
```
python tools/fetch_bolls.py UKRK data/raw/UKRK.json
python tools/convert_flat.py data/raw/UKRK.json data/translations/ukr-kulish.json ukr-kulish "Біблія в перекладі Куліша, Пулюя, Нечуя-Левицького (1903)" masoretic "bolls.life UKRK" public-domain
python tools/build_texts.py app/assets/texts.db data/translations/ukr-kulish.json
```
Після перезбирання збільш `kTextsDbRevision` у `lib/data/texts_db.dart`, інакше застосунок лишить стару копію бази.

Повної бази з перекладами Огієнка, Хоменка й Турконяка в репозиторії немає: права на них не підтверджені (див. `../docs/TRANSLATIONS.md`). Інші переклади можна завантажити в застосунку.

## Відомі обмеження MVP
- Євангеліє й Апостол дня беруться з календаря УГКЦ на 2026 рік (`assets/readings_ugcc.json`); поза 2026 роком і в дні, коли читань Літургії немає, показується тимчасове послідовне читання.
- Повнотекстового пошуку, нагадувань і англійського інтерфейсу немає.
- Додаткові переклади завантажуються з bolls.life (потрібен інтернет лише для завантаження).

## Іконка, заставка, шрифти
- Логотип: `assets/icon/` (`icon.png`, `icon_fg.png`, `splash.png`). Після зміни логотипу:
  `dart run flutter_launcher_icons` і `dart run flutter_native_splash:create`
  (налаштування в кінці `pubspec.yaml`, фон `#BF8C60`).
- Шрифти тексту Писання: `assets/fonts/` (ліцензії в `LICENSES.txt`), вибір у шестерні на головній.
- Колекції цитат лежать у `user.db` (версія 3: таблиці `playlists`, `playlist_items`).
