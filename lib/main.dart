import 'package:flutter/material.dart';
import 'settings/app_settings.dart';
import 'settings/language_screen.dart';
import 'ui/shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  runApp(const SurakshaUpApp());
}

class SurakshaUpApp extends StatelessWidget {
  const SurakshaUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness brightness) {
      final isDark = brightness == Brightness.dark;
      final base = ColorScheme.fromSeed(
        seedColor: const Color(0xff145b43),
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      );
      final surface =
          isDark ? const Color(0xff0f1a15) : const Color(0xfffaf6ee);
      final cardSurface =
          isDark ? const Color(0xff16241d) : const Color(0xfffffcf6);
      final border =
          isDark ? const Color(0xff2c4036) : const Color(0xffdfd6c3);
      final scheme = base.copyWith(
        surface: surface,
        surfaceContainerLow: cardSurface,
        surfaceContainerHigh:
            isDark ? const Color(0xff1d2f26) : const Color(0xfff2ecde),
        outlineVariant: border,
        tertiary:
            isDark ? const Color(0xfff0a04b) : const Color(0xffd97722),
      );
      return ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        useMaterial3: true,
        appBarTheme: AppBarTheme(
          backgroundColor: scheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
            letterSpacing: -.2,
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: cardSurface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: isDark
              ? const Color(0xff1f4f3c)
              : const Color(0xffd9ece2),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontSize: 12.5,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            side: BorderSide(color: border, width: 1.4),
            textStyle: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: border, width: 1),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardSurface,
          border: OutlineInputBorder(
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: const BorderRadius.all(Radius.circular(16)),
            borderSide: BorderSide(color: border),
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (_, __) => AppSettingsScope(
          child: MaterialApp(
        title: 'Suraksha UP',
        debugShowCheckedModeBanner: false,
        themeMode: AppSettings.instance.themeMode,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        home: AppSettings.instance.language == null
            ? const LanguageScreen()
            : const Shell(),
      )),
    );
  }
}
