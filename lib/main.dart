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
      final scheme = ColorScheme.fromSeed(
        seedColor: const Color(0xff145b43),
        brightness: brightness,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      );
      return ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
        useMaterial3: true,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52)),
        ),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(16))),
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
