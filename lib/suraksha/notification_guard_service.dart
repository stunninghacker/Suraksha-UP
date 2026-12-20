/// Dart wiring for Feature 2: notification stream -> guard -> shield.
///
/// Trusted senders persist in shared_preferences (sender keys only,
/// never message text). The guard result is pushed to the overlay;
/// green results are not pushed (silence), and a weaker result never
/// lowers an active stronger alert (ShieldState.escalate).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_guard.dart';
import 'shield_overlay_service.dart';
import 'shield_state.dart';
import '../settings/app_settings.dart';
import 'safety_copy.dart';

class NotificationGuardService {
  NotificationGuardService({
    EventChannel? events,
    ShieldOverlayService? shield,
  })  : _events = events ?? const EventChannel('suraksha/notifications'),
        _shield = shield ?? ShieldOverlayService();

  final EventChannel _events;
  final ShieldOverlayService _shield;
  StreamSubscription<dynamic>? _sub;
  TrustedSenders _trusted = TrustedSenders();
  ShieldState _current = ShieldState.safe(DateTime.now());
  final updates = ValueNotifier<GuardResult?>(null);

  static const _prefsKey = 'suraksha_trusted_senders';

  TrustedSenders get trusted => _trusted;
  ShieldState get current => _current;

  Future<void> loadTrusted() async {
    final prefs = await SharedPreferences.getInstance();
    _trusted =
        TrustedSenders.fromJson(prefs.getStringList(_prefsKey) ?? const []);
  }

  Future<void> trustSender(String sender) async {
    _trusted.trust(sender);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, _trusted.toJson());
  }

  void start() {
    _sub ??= _events.receiveBroadcastStream().listen((dynamic e) {
      final m = Map<String, dynamic>.from(e as Map);
      final n = IncomingNotification(
        packageName: m['packageName'] as String? ?? '',
        sender: m['sender'] as String? ?? '',
        title: m['title'] as String? ?? '',
        body: m['body'] as String? ?? '',
        duringCall: m['duringCall'] as bool? ?? false,
        at: DateTime.fromMillisecondsSinceEpoch(m['atMillis'] as int? ?? 0),
      );
      handle(n);
    });
  }

  /// Evaluates one notification and escalates the shield if needed.
  /// Returns the guard result (also used by tests / UI).
  GuardResult handle(IncomingNotification n) {
    final guard = NotificationGuard(trusted: _trusted);
    final result = guard.evaluate(n);
    if (result.level.isAlert) {
      final now = DateTime.now();
      final next = _current.decayed(now).escalate(result.toShieldState(now));
      if (!identical(next, _current)) {
        _current = next;
        updates.value = result;
        final language = AppSettings.instance.activeLanguage;
        unawaited(_showAlert(ShieldState(
          level: next.level,
          hindiHeadline: safetyHeadline(language, next.level),
          hindiAction: safetyAction(language, next.level),
          since: next.since,
        )));
      }
    }
    return result;
  }

  Future<void> _showAlert(ShieldState state) async {
    try {
      await _shield.showAlert(state);
    } on PlatformException {
      // The in-app status remains available when Android blocks an overlay.
    } on MissingPluginException {
      // The native overlay runs on Android only.
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
