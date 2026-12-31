/// Feature 2 — notification guard logic. Pure Dart, unit-testable.
///
/// Pipeline: incoming notification -> ScamEngine (existing rule engine)
/// -> combined-signal escalation -> shield level.
///
/// Escalation rules (warning fatigue is a bug):
/// - RED requires combined signals: a demand (OTP/secret, payment,
///   remote access, digital arrest) PLUS a corroborator (urgency,
///   impersonation, link), OR a trap message arriving during an active
///   call, OR digital-arrest/remote-access on its own.
/// - A lone OTP arrival is YELLOW at most. Banks send real OTPs; we
///   never scream red at a genuine login code.
/// - Trusted senders are downgraded one level, except digital-arrest
///   and remote-access, which are never downgraded.
/// - Green = silence. Nothing is stored: the result carries only the
///   level, fired signal ids and a sender key. OTP values and message
///   bodies never leave this function's stack frame.
library;

import '../rules/scam_engine.dart';
import 'shield_state.dart';

class IncomingNotification {
  final String packageName;

  /// Sender/title as shown by Android, e.g. 'VM-HDFCBK' or a contact name.
  final String sender;
  final String title;
  final String body;

  /// True if a phone/WhatsApp call is active when this arrives.
  /// (Call AUDIO is never accessed — only call state, supplied by the
  /// native side. See NOTES.md.)
  final bool duringCall;
  final DateTime at;

  const IncomingNotification({
    required this.packageName,
    required this.sender,
    this.title = '',
    this.body = '',
    this.duringCall = false,
    required this.at,
  });
}

class GuardResult {
  final ShieldLevel level;

  /// Signal ids that fired (evidence provenance, no message text).
  final List<String> signalIds;
  final int score;

  /// Normalised sender key for trusted-sender matching.
  final String senderKey;
  final bool trustedSender;

  /// Hindi headline/action for the shield + voice. Empty when green.
  final String hindiHeadline;
  final String hindiAction;

  const GuardResult({
    required this.level,
    required this.signalIds,
    required this.score,
    required this.senderKey,
    required this.trustedSender,
    this.hindiHeadline = '',
    this.hindiAction = '',
  });

  ShieldState toShieldState(DateTime now) => ShieldState(
        level: level,
        hindiHeadline: hindiHeadline,
        hindiAction: hindiAction,
        since: now,
      );
}

/// Normalises a sender for trusted matching: uppercase, strip the
/// Indian DLT prefixes (VM-, AD-, BP-, etc.) and non-alphanumerics,
/// so 'VM-HDFCBK' and 'HDFCBK' match.
String senderKeyOf(String sender) {
  var s = sender.toUpperCase().trim();
  s = s.replaceFirst(RegExp(r'^[A-Z]{2}-'), '');
  s = s.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return s;
}

/// User-marked trusted senders. In-memory set with JSON round-trip for
/// persistence by the caller (shared_preferences in the app layer).
class TrustedSenders {
  final Set<String> _keys;
  TrustedSenders([Iterable<String> senders = const []])
      : _keys = senders.map(senderKeyOf).toSet();

  bool isTrusted(String sender) => _keys.contains(senderKeyOf(sender));
  void trust(String sender) => _keys.add(senderKeyOf(sender));
  void untrust(String sender) => _keys.remove(senderKeyOf(sender));
  List<String> toJson() => _keys.toList()..sort();
  factory TrustedSenders.fromJson(List<dynamic> j) =>
      TrustedSenders(j.cast<String>());
}

const _demandIds = {
  'SECRET_REQUEST',
  'PAYMENT_PULL',
  'REMOTE_ACCESS',
  'DIGITAL_ARREST',
};
const _corroboratorIds = {
  'URGENCY_THREAT',
  'IMPERSONATION',
  'LINK_RISK',
  'REWARD_LURE',
  'JOB_LURE',
};
const _neverDowngradeIds = {'DIGITAL_ARREST', 'REMOTE_ACCESS'};

final _otpArrival = RegExp(
  r'\b(otp|one[- ]time (password|code)|verification code)\b[^.]{0,40}\b\d{4,8}\b'
  r'|\b\d{4,8}\b[^.]{0,40}\b(otp|verification code)\b'
  r'|(?:ओटीपी|ऑटीपी|वन\s*टाइम\s*पासवर्ड)[^.।]{0,40}[\d०-९]{4,8}'
  r'|[\d०-९]{4,8}[^.।]{0,40}(?:ओटीपी|ऑटीपी|वन\s*टाइम\s*पासवर्ड)',
  caseSensitive: false,
);
final _apkTrap = RegExp(r'\.apk\b', caseSensitive: false);

class NotificationGuard {
  final ScamEngine engine;
  final TrustedSenders trusted;
  const NotificationGuard({
    this.engine = const ScamEngine(),
    required this.trusted,
  });

  GuardResult evaluate(IncomingNotification n) {
    final text = '${n.title} ${n.body}'.trim();
    final result = engine.analyze(text);
    final ids = result.signals.map((s) => s.id).toSet();
    final senderKey = senderKeyOf(n.sender);
    final isTrusted = trusted.isTrusted(n.sender);

    final hasDemand = ids.intersection(_demandIds).isNotEmpty;
    final hasCorroborator = ids.intersection(_corroboratorIds).isNotEmpty;
    final neverDowngrade = ids.intersection(_neverDowngradeIds).isNotEmpty;
    final otpArrival = _otpArrival.hasMatch(text);
    final apkTrap = _apkTrap.hasMatch(text);

    ShieldLevel level;
    if (neverDowngrade ||
        (hasDemand && hasCorroborator) ||
        (n.duringCall && (hasDemand || otpArrival || apkTrap))) {
      level = ShieldLevel.red;
    } else if (ids.isNotEmpty || otpArrival || apkTrap) {
      level = ShieldLevel.yellow;
    } else {
      level = ShieldLevel.green;
    }

    // Trusted sender: downgrade one level, never for arrest/remote.
    if (isTrusted && !neverDowngrade && level != ShieldLevel.green) {
      level = ShieldLevel.values[level.index - 1];
    }

    final (headline, action) = switch (level) {
      ShieldLevel.green => ('', ''),
      ShieldLevel.yellow => (
          'सावधान रहें',
          'यह संदेश संदिग्ध लग रहा है। OTP या पैसे किसी को न दें।'
        ),
      ShieldLevel.red => (
          'धोखे की आशंका',
          'रुकिए! OTP, PIN या पैसे किसी को न दें। कॉल बंद करें और '
              'परिवार से बात करें।'
        ),
    };

    return GuardResult(
      level: level,
      signalIds: ids.toList()..sort(),
      score: result.score,
      senderKey: senderKey,
      trustedSender: isTrusted,
      hindiHeadline: headline,
      hindiAction: action,
    );
  }
}
