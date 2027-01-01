/// Dart side of the floating shield overlay.
///
/// The overlay itself is a native Android view (ShieldOverlayService.kt)
/// drawn with WindowManager TYPE_APPLICATION_OVERLAY, so it floats over
/// other apps and keeps working when the Flutter UI is backgrounded.
/// This class is only the control channel.
///
/// Fallback contract: if overlay permission is denied, or the
/// foreground app blocks overlays (some banking apps do), [showAlert]
/// falls back to a high-priority notification + Hindi text-to-speech
/// on the native side. The user is never left with no warning.
library;

import 'package:flutter/services.dart';

import '../avatar/avatar_motion.dart';
import '../settings/app_language.dart';
import 'shield_state.dart';

class ShieldOverlayService {
  ShieldOverlayService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('suraksha/shield');

  final MethodChannel _channel;

  /// Whether the user has granted "draw over other apps".
  Future<bool> canDrawOverlays() async =>
      await _channel.invokeMethod<bool>('canDrawOverlays') ?? false;

  /// Opens the system settings screen for overlay permission.
  /// Returns immediately; re-check [canDrawOverlays] on resume.
  Future<void> requestOverlayPermission() =>
      _channel.invokeMethod('requestOverlayPermission');

  /// Starts the floating shield service (green state).
  Future<void> startShield() => _channel.invokeMethod('startShield');

  Future<void> stopShield() => _channel.invokeMethod('stopShield');

  /// Pushes a new shield state. [speak] asks the native side to read
  /// the Hindi headline + action aloud (used for yellow/red only —
  /// green is silence by design).
  Future<void> showAlert(ShieldState state, {bool speak = true}) {
    return _channel.invokeMethod('showAlert', {
      ...state.toChannelMap(),
      'speak': speak && state.level.isAlert,
    });
  }

  /// Speaks arbitrary Hindi text via on-device TTS (hi-IN). Used by
  /// the risk card so voice and card always say the same thing.
  Future<void> speakHindi(String text) =>
      _channel.invokeMethod('speakHindi', {'text': text});

  Future<void> speak(String text, {String? locale}) =>
      _channel.invokeMethod('speak', {'text': text, 'locale': locale});

  Future<bool> speakGuide(String text) async =>
      await _channel.invokeMethod<bool>('speakGuide', {'text': text}) ?? false;

  Future<void> stopGuideSpeech() => _channel.invokeMethod('stopGuideSpeech');

  Future<void> setListening(bool listening) =>
      _channel.invokeMethod('setListening', {'listening': listening});

  Future<void> setOverlayState(String state) =>
      _channel.invokeMethod('setOverlayState', {'state': state});

  Future<void> setBotName(String name) =>
      _channel.invokeMethod('setBotName', {'name': name});

  Future<bool> setWakeWordEnabled(bool enabled) async =>
      await _channel.invokeMethod<bool>(
          'setWakeWordEnabled', {'enabled': enabled}) ??
      false;

  Future<String?> takeVoiceCommand() =>
      _channel.invokeMethod<String>('takeVoiceCommand');

  Future<String?> captureScreenText() =>
      _channel.invokeMethod<String>('captureScreenText');

  Future<bool> takeAvatarRequest() async =>
      await _channel.invokeMethod<bool>('takeAvatarRequest') ?? false;

  Future<void> setAvatarMotion(AvatarMotion motion) =>
      _channel.invokeMethod('setAvatarMotion', motion.toChannelMap());

  Future<void> copyComplaint(String text) =>
      _channel.invokeMethod('copyComplaint', {'text': text});

  Future<void> setLanguage(AppLanguage language) =>
      _channel.invokeMethod('setLanguage', {'code': language.code});

  Future<bool> isVisible() async =>
      await _channel.invokeMethod<bool>('isVisible') ?? false;

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod('openNotificationSettings');

  Future<void> requestAlertPermission() =>
      _channel.invokeMethod('requestAlertPermission');

  Future<String?> listenOnce() => _channel.invokeMethod<String>('listenOnce');

  Future<void> cancelListening() => _channel.invokeMethod('cancelListening');

  Future<void> openReport() => _channel.invokeMethod('openReport');

  Future<void> composeFamilyMessage(String phone, String text) => _channel
      .invokeMethod('composeFamilyMessage', {'phone': phone, 'text': text});

  /// Dials 1930 (national cybercrime helpline) via ACTION_DIAL.
  /// Dial, not call: the user presses the final call button, so no
  /// CALL_PHONE permission is needed.
  Future<void> dial1930() => _channel.invokeMethod('dial1930');

  Future<void> dialContact(String number) =>
      _channel.invokeMethod('dialContact', {'number': number});
}
