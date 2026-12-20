/// App-wide settings (theme, family mode, trusted contact).
/// Persisted locally, never leaves the phone.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';
import '../avatar/avatar_motion.dart';

class AppSettings extends ChangeNotifier {
  static final AppSettings instance = AppSettings._();
  AppSettings._();

  static AppSettings watch(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppSettingsScope>()
          ?.notifier ??
      instance;

  bool darkMode = false;
  bool familyMode = false;
  String trustedContact = '';
  AppLanguage? language;
  AvatarMotion avatarMotion = const AvatarMotion();
  AppLanguage get activeLanguage => language ?? AppLanguage.hindi;

  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      darkMode = p.getBool('suraksha_dark') ?? false;
      familyMode = p.getBool('suraksha_family') ?? false;
      trustedContact = p.getString('suraksha_contact') ?? '';
      language = AppLanguage.fromCode(p.getString('suraksha_language'));
      avatarMotion = AvatarMotion.read(p);
      notifyListeners();
    } catch (_) {}
  }

  ThemeMode get themeMode => darkMode ? ThemeMode.dark : ThemeMode.light;

  Future<void> setAvatarMotion(AvatarMotion value) async {
    await value.save(await SharedPreferences.getInstance());
    avatarMotion = value;
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('suraksha_language', value.code);
    language = value;
    notifyListeners();
  }

  Future<void> setDark(bool v) async {
    darkMode = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('suraksha_dark', v);
    } catch (_) {}
  }

  Future<void> setFamily(bool v) async {
    familyMode = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('suraksha_family', v);
    } catch (_) {}
  }

  Future<void> setContact(String v) async {
    trustedContact = v.trim();
    notifyListeners();
    try {
      (await SharedPreferences.getInstance())
          .setString('suraksha_contact', trustedContact);
    } catch (_) {}
  }
}

class AppSettingsScope extends InheritedNotifier<AppSettings> {
  AppSettingsScope({super.key, required super.child})
      : super(notifier: AppSettings.instance);
}
