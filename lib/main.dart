import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'ui/characters_page.dart';
import 'ui/home_page.dart';
import 'ui/settings_page.dart';
import 'ui/talks_page.dart';
import 'ui/update_page.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 同梱フォントのライセンスを「オープンソースライセンス」画面に載せる
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Noto Sans JP'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final state = await AppState.load();
  runApp(StollmlyApp(state: state));
  await state.startup();
}

const _fontFamily = 'NotoSansJP';

class StollmlyApp extends StatelessWidget {
  const StollmlyApp({super.key, required this.state});
  final AppState state;

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    // Pastel Heroine Novel tokens
    const primaryLight = Color(0xFFF47296);
    const secondaryLight = Color(0xFF9D8DF1);
    const bgLight = Color(0xFFFFF9FB);
    const cardLight = Color(0xFFFFFFFF);
    const textLight = Color(0xFF2D2332);

    const primaryDark = Color(0xFFFF85A9);
    const secondaryDark = Color(0xFFB8A9FF);
    const bgDark = Color(0xFF1A1523);
    const cardDark = Color(0xFF251E33);
    const textDark = Color(0xFFF7F2FA);

    final scheme = ColorScheme.fromSeed(
      seedColor: isDark ? primaryDark : primaryLight,
      brightness: brightness,
      primary: isDark ? primaryDark : primaryLight,
      onPrimary: isDark ? const Color(0xFF3D0A1E) : Colors.white,
      secondary: isDark ? secondaryDark : secondaryLight,
      onSecondary: isDark ? const Color(0xFF1E153A) : Colors.white,
      surface: isDark ? bgDark : bgLight,
      onSurface: isDark ? textDark : textLight,
      surfaceContainerLow: isDark ? cardDark : cardLight,
      surfaceContainerHighest: isDark ? const Color(0xFF2F2640) : const Color(0xFFF3EDF5),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: isDark ? 0.35 : 0.5),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer.withValues(alpha: 0.85),
        elevation: 0,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer.withValues(alpha: 0.85),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.7 : 0.8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeMode _themeMode(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: state,
      child: Builder(
        builder: (context) {
          final appState = AppScope.of(context);
          return MaterialApp(
            title: 'Stollmly',
            debugShowCheckedModeBanner: false,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('ja'), Locale('en')],
            theme: _buildTheme(Brightness.light),
            darkTheme: _buildTheme(Brightness.dark),
            themeMode: _themeMode(appState.settings.themeMode),
            home: const MainShell(),
          );
        },
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _destinations = [
    (Icons.home_outlined, Icons.home_rounded, 'ホーム'),
    (Icons.chat_bubble_outline, Icons.chat_bubble, 'トーク'),
    (Icons.people_outline, Icons.people, 'キャラ'),
    (Icons.settings_outlined, Icons.settings, '設定'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onOpenCharacters: () => setState(() => _index = 2)),
      const TalksPage(),
      const CharactersPage(),
      const SettingsPage(),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        if (wide) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: pages[_index]),
              ],
            ),
          );
        }
        return Scaffold(
          body: pages[_index],
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final d in _destinations)
                NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
            ],
          ),
        );
      },
    );
  }
}

