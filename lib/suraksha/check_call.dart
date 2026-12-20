/// Feature 4 — check-this-call phrase scoring. Pure Dart.
///
/// The user taps the shield, puts the call on speaker, and on-device
/// Hindi speech-to-text feeds transcript chunks here. Mic is tap-only
/// with a visible indicator; call audio is never secretly recorded.
/// WhatsApp call audio is NOT accessible on Android — for WhatsApp,
/// protection comes from signals around the call (Features 2 and 5),
/// and this scorer runs on speakerphone ambient audio only if the
/// user explicitly starts it. See NOTES.md.
library;

import 'shield_state.dart';

class CallPhrase {
  final String id;
  final List<String> patterns; // lowercase substrings, Hindi + Hinglish
  final String hindiReason;
  const CallPhrase(this.id, this.patterns, this.hindiReason);
}

const callPhrases = <CallPhrase>[
  CallPhrase(
      'DIGITAL_ARREST',
      [
        'digital arrest',
        'डिजिटल अरेस्ट',
        'गिरफ्तार',
        'arrest warrant',
        'video call par',
        'वीडियो कॉल',
      ],
      'वीडियो कॉल पर गिरफ्तारी का झूठा डर'),
  CallPhrase(
      'SECRET_DEMAND',
      [
        'otp batao',
        'otp बताओ',
        'otp share',
        'pin batao',
        'cvv',
        'code batao',
        'कोड बताओ',
        'share your otp',
        'tell me your otp',
        'give me your pin',
      ],
      'OTP / PIN मांग रहे हैं'),
  CallPhrase(
      'SECRECY',
      [
        'kisi ko mat batao',
        'किसी को मत बताओ',
        'kisi ko nahi batana',
        'phone mat kato',
        'फोन मत काटो',
        'line par raho',
        'do not tell anyone',
        'don’t tell anyone',
        'stay on the line',
      ],
      'किसी को न बताने की धमकी'),
  CallPhrase(
      'PAYMENT_DEMAND',
      [
        'paise transfer',
        'पैसे ट्रांसफर',
        'paisa bhejo',
        'पैसा भेजो',
        'upi se bhejo',
        'account mein dalo',
        'security deposit',
        'send me money',
        'transfer the money',
      ],
      'पैसे भेजने का दबाव'),
  CallPhrase(
      'AUTHORITY',
      [
        'police officer',
        'पुलिस अधिकारी',
        'cbi',
        'enforcement directorate',
        'bank manager bol raha',
        'rbi se bol raha',
        'customs officer',
      ],
      'पुलिस / बैंक अधिकारी होने का दावा'),
  CallPhrase(
      'THREAT',
      [
        'account band ho jayega',
        'खाता बंद',
        'sim band',
        'jail jana padega',
        'case darj',
        'केस दर्ज',
      ],
      'धमकी देकर डरा रहे हैं'),
];

class CallCheckResult {
  final ShieldLevel level;
  final List<String> matchedIds;
  final List<String> hindiReasons;
  final String hindiHeadline;
  final String hindiAction;
  const CallCheckResult({
    required this.level,
    required this.matchedIds,
    required this.hindiReasons,
    required this.hindiHeadline,
    required this.hindiAction,
  });
}

/// Scores a transcript (accumulated STT chunks). 2+ distinct red-flag
/// families = red; 1 = yellow; 0 = green.
CallCheckResult scoreCallTranscript(String transcript) {
  final t = transcript.toLowerCase();
  final matched = <CallPhrase>[
    for (final p in callPhrases)
      if (p.patterns.any(t.contains)) p,
  ];
  final level = matched.length >= 2
      ? ShieldLevel.red
      : matched.length == 1
          ? ShieldLevel.yellow
          : ShieldLevel.green;
  final (headline, action) = switch (level) {
    ShieldLevel.green => (
        'कोई खतरा नहीं मिला',
        'फिर भी OTP या पैसे किसी को न दें।'
      ),
    ShieldLevel.yellow => (
        'सावधान रहें',
        'यह कॉल संदिग्ध लग रही है। OTP या पैसे बिल्कुल न दें।'
      ),
    ShieldLevel.red => (
        'रुकिए! यह धोखा है',
        'पुलिस वीडियो कॉल पर पैसे नहीं मांगती। कॉल बंद करें और '
            'परिवार से बात करें।'
      ),
  };
  return CallCheckResult(
    level: level,
    matchedIds: matched.map((m) => m.id).toList(),
    hindiReasons: matched.map((m) => m.hindiReason).toList(),
    hindiHeadline: headline,
    hindiAction: action,
  );
}

/// Auto-prompt rule: an unknown caller on a long call makes the shield
/// pulse and speak, so the citizen never has to recognise the scam or
/// decide when to check. Known contacts never trigger this.
bool shouldAutoPromptCallCheck({
  required bool callerKnown,
  required Duration callDuration,
}) =>
    !callerKnown && callDuration >= const Duration(minutes: 2);

const autoPromptHindi =
    'अगर यह कॉल करने वाला पैसे या OTP मांग रहा है, तो ढाल को छुएं।';
