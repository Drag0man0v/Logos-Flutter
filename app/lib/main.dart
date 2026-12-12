import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/appearance.dart';
import 'data/settings_store.dart';
import 'providers.dart';
import 'ui/home_screen.dart';
import 'ui/reading_screen.dart';
import 'ui/saved_screen.dart';

// точка входу. спочатку готуємо shared_preferences (await), бо налаштування читаються одразу.
// ProviderScope це корінь riverpod, overrides підставляє справжнє сховище налаштувань.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [settingsStoreProvider.overrideWithValue(PrefsSettingsStore(prefs))],
    child: const LogosApp(),
  ));
}

// сам застосунок: тема, мова, перша сторінка. слухає тільки тему з appearanceProvider
class LogosApp extends ConsumerWidget {
  const LogosApp({super.key});

  // збирає світлу або темну тему з одного кольору (seedColor), шрифт manrope для всього тексту інтерфейсу
  ThemeData _theme(Brightness b) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB98959), brightness: b),
    );
    // Основний шрифт інтерфейсу — Manrope (завантажується один раз, далі з кешу).
    return base.copyWith(textTheme: GoogleFonts.manropeTextTheme(base.textTheme));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appearanceProvider.select((a) => a.theme));
    return MaterialApp(
      title: 'Logos Reader',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      // яку тему показувати: вибрана в шестерні або та що в системі телефона
      themeMode: switch (theme) {
        AppTheme.light => ThemeMode.light,
        AppTheme.dark => ThemeMode.dark,
        AppTheme.system => ThemeMode.system,
      },
      // мова інтерфейсу українська (дати, системні вікна)
      locale: const Locale('uk'),
      supportedLocales: const [Locale('uk')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Shell(),
    );
  }
}

// каркас: поки база не відкрилась показує колесо, якщо помилка то текст, інакше три вкладки і нижню навігацію
/// Нижня навігація з трьома екранами. IndexedStack зберігає стан кожного.
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(textsRepoProvider);
    final tab = ref.watch(tabProvider);

    return db.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
          body: Center(
              child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Не вдалося відкрити базу текстів:\n$e'),
      ))),
      data: (_) => Scaffold(
        body: SafeArea(
          // IndexedStack тримає всі три екрани живими і показує один. тому позиція прокрутки не губиться при переході
          child: IndexedStack(
            index: tab,
            children: const [HomeScreen(), ReadingScreen(), SavedScreen()],
          ),
        ),
        // нижня панель з трьох кнопок. selectedIndex це яка вибрана, при натисканні міняємо tabProvider
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) => ref.read(tabProvider.notifier).go(i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Головна'),
            NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book),
                label: 'Читання'),
            NavigationDestination(
                icon: Icon(Icons.bookmark_border),
                selectedIcon: Icon(Icons.bookmark),
                label: 'Збережене'),
          ],
        ),
      ),
    );
  }
}
