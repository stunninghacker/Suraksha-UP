/// Dart wiring for Feature 2: notification stream -> guard -> shield.
///
/// Trusted senders persist in shared_preferences (sender keys only,
/// never message text). The guard result is pushed to the overlay;
/// green results are not pushed (silence), and a weaker result never
/// lowers an active stronger alert (ShieldState.escalate).
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notification_guard.dart';
import 'shield_overlay_service.dart';
import 'shield_state.dart';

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
      _current = _current
          .decayed(DateTime.now())
          .escalate(result.toShieldState(DateTime.now()));
      _shield.showAlert(_current);
    }
    return result;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
