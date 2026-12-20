/// Feature 3 — Explainable Fraud Risk Card (model). Pure Dart.
///
/// Every reason on the card is traceable to a signal that actually
/// fired in the rule engine. The card never invents a reason, and the
/// Hindi voice script is built from exactly the same strings the card
/// shows, so what she hears is what she sees.
library;

import '../rules/scam_engine.dart';
import 'shield_state.dart';

class RiskReason {
  final String signalId;
  final String hindi;
  final String english;
  const RiskReason(this.signalId, this.hindi, this.english);
}

/// Hindi-first reason per signal class. Plain words, no jargon.
const hindiReasonBySignal = <String, (String, String)>{
  'PAYMENT_PULL': ('पैसे भेजने का दबाव', 'Pressure to send money'),
  'IMPERSONATION': (
    'पुलिस / बैंक अधिकारी होने का दावा',
    'Claims to be police or a bank officer'
  ),
  'URGENCY_THREAT': (
    'जल्दी करने की धमकी — सोचने का समय नहीं दे रहे',
    'Threatening hurry so you cannot think'
  ),
  'SECRET_REQUEST': (
    'OTP / PIN मांग रहे हैं — यह कभी किसी को न दें',
    'Asking for OTP/PIN — never share these'
  ),
  'DIGITAL_ARREST': (
    'वीडियो कॉल पर गिरफ्तारी का झूठा डर',
    'Fake digital-arrest fear on video call'
  ),
  'REMOTE_ACCESS': (
    'आपके फोन का नियंत्रण मांग रहे हैं',
    'Asking for control of your phone'
  ),
  'LINK_RISK': (
    'संदिग्ध लिंक — असली वेबसाइट नहीं लगती',
    'Suspicious link, not the real website'
  ),
  'REWARD_LURE': ('इनाम / लॉटरी का लालच', 'Prize or lottery lure'),
  'JOB_LURE': ('आसान नौकरी का झांसा', 'Too-easy job offer'),
  'CALLBACK': (
    'अनजान नंबर पर कॉल करने को कह रहे हैं',
    'Asking you to call an unknown number'
  ),
};

class RiskCardData {
  final ShieldLevel level;
  final String hindiHeadline;
  final List<RiskReason> reasons;

  /// One clear action. Always exactly one — a frightened user cannot
  /// follow a list of instructions.
  final String hindiAction;
  final String englishAction;
  final int score;

  const RiskCardData({
    required this.level,
    required this.hindiHeadline,
    required this.reasons,
    required this.hindiAction,
    required this.englishAction,
    required this.score,
  });

  /// Voice script: headline, reasons, action — same words as the card.
  String get hindiVoiceScript {
    final parts = <String>[hindiHeadline];
    if (reasons.isNotEmpty) {
      parts.add('सावधान रहने के कारण: ${reasons.map((r) => r.hindi).join('। ')}');
    }
    parts.add(hindiAction);
    return parts.join('। ');
  }
}

RiskCardData buildRiskCard(EngineResult result, ShieldLevel level) {
  final firedIds = result.signals.map((s) => s.id).toSet();
  // Order reasons by engine breakdown weight (strongest evidence first),
  // unknown ids last. Only fired signals become reasons.
  final ids = firedIds.toList()
    ..sort((a, b) =>
        (result.breakdown[b] ?? 0).compareTo(result.breakdown[a] ?? 0));
  final reasons = [
    for (final id in ids)
      if (hindiReasonBySignal.containsKey(id))
        RiskReason(id, hindiReasonBySignal[id]!.$1, hindiReasonBySignal[id]!.$2),
  ];

  final (headline, actionHi, actionEn) = switch (level) {
    ShieldLevel.green => (
        'आप सुरक्षित हैं',
        'कोई खतरा नहीं मिला।',
        'No danger found.'
      ),
    ShieldLevel.yellow => (
        'सावधान रहें',
        'OTP या पैसे किसी को न दें। पहले परिवार से पूछें।',
        'Do not share OTP or money. Ask family first.'
      ),
    ShieldLevel.red => (
        'धोखे की आशंका',
        'कॉल बंद करें और भरोसेमंद व्यक्ति से बात करें।',
        'Hang up and talk to someone you trust.'
      ),
  };

  return RiskCardData(
    level: level,
    hindiHeadline: headline,
    reasons: reasons,
    hindiAction: actionHi,
    englishAction: actionEn,
    score: result.score,
  );
}
