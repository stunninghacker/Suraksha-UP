import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../avatar/voice_guide_screen.dart';
import '../settings/app_settings.dart';
import '../suraksha/suraksha_screen.dart';
import '../suraksha/shield_overlay_service.dart';
import 'safety_scan_screen.dart';
import 'settings_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _channel = MethodChannel('suraksha/shield');
  final _shield = ShieldOverlayService();
  final _screenshotTrigger = ValueNotifier<int>(0);
  int _selected = 0;
  bool _readingAvatarRequest = false;
  bool _guideOpen = false;

  @override
  void initState() {
    super.initState();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'avatarRequested') unawaited(_openRequestedAvatar());
    });
    WidgetsBinding.instance
        .addPostFrameCallback((_) => unawaited(_openRequestedAvatar()));
  }

  Future<void> _openRequestedAvatar() async {
    if (!mounted || _readingAvatarRequest) return;
    _readingAvatarRequest = true;
    bool requested;
    String? command;
    try {
      requested = await _shield.takeAvatarRequest();
      command = await _shield.takeVoiceCommand();
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    } finally {
      _readingAvatarRequest = false;
    }
    if ((requested || (command != null && command.trim().isNotEmpty)) &&
        mounted) {
      await _showVoiceGuide(initialCommand: command);
    }
  }

  Future<void> _showVoiceGuide({String? initialCommand}) async {
    if (!mounted || _guideOpen) return;
    _guideOpen = true;
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VoiceGuideScreen(
          initialCommand: initialCommand,
          onRequestScreenshotScan: () {
            if (!mounted) return;
            setState(() => _selected = 1);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _screenshotTrigger.value++;
            });
          },
        ),
      ));
    } finally {
      _guideOpen = false;
    }
  }

  @override
  void dispose() {
    _channel.setMethodCallHandler(null);
    _screenshotTrigger.dispose();
    super.dispose();
  }

  late final _tabs = [
    SurakshaScreen(onTalk: _showVoiceGuide),
    SafetyScanScreen(
      screenshotTrigger: _screenshotTrigger,
      onShare: () {
        if (mounted) setState(() => _selected = 1);
      },
    ),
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
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          ),
        ),
        child: NavigationBar(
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
      ),
    );
  }
}
