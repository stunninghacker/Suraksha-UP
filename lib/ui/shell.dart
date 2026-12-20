import 'package:flutter/material.dart';

import '../settings/app_settings.dart';
import '../suraksha/suraksha_screen.dart';
import 'safety_scan_screen.dart';
import 'settings_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _selected = 0;
  late final _tabs = [
    const SurakshaScreen(),
    SafetyScanScreen(onShare: () {
      if (mounted) setState(() => _selected = 1);
    }),
    const SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (var index = 0; index < _tabs.length; index++)
            IgnorePointer(
              ignoring: _selected != index,
              child: ExcludeSemantics(
                excluding: _selected != index,
                child: AnimatedOpacity(
                  opacity: _selected == index ? 1 : 0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  child: TickerMode(
                    enabled: _selected == index,
                    child: _tabs[index],
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        selectedIndex: _selected,
        onDestinationSelected: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _selected = index);
        },
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.shield_outlined),
              selectedIcon: const Icon(Icons.shield_rounded),
              label: l.text('Shield', 'ढाल', 'Shield')),
          NavigationDestination(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: l.text('Scan', 'जाँच', 'Jaanch')),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: l.text('Settings', 'सेटिंग', 'Settings')),
        ],
      ),
    );
  }
}
