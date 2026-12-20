import '../settings/app_language.dart';
import 'risk_card.dart';
import 'shield_state.dart';

String safetyHeadline(AppLanguage l, ShieldLevel level) => switch (level) {
      ShieldLevel.green => l.text(
          'No active warning', 'अभी कोई चेतावनी नहीं', 'Abhi koi warning nahi'),
      ShieldLevel.yellow =>
        l.text('Use caution', 'सावधान रहें', 'Saavdhan rahein'),
      ShieldLevel.red =>
        l.text('Possible scam', 'धोखे की आशंका', 'Dhokhe ki aashanka'),
    };

String safetyAction(AppLanguage l, ShieldLevel level) => switch (level) {
      ShieldLevel.green => l.text(
          'Verify requests for money or codes before you act.',
          'पैसे या कोड की माँग पहले जाँचें।',
          'Paise ya code ki maang pehle jaanch lein.'),
      ShieldLevel.yellow => l.text(
          'Pause. Keep OTPs, PINs and money to yourself.',
          'रुकें। OTP, PIN या पैसे किसी को न दें।',
          'Rukiye. OTP, PIN ya paise kisi ko na dein.'),
      ShieldLevel.red => l.text(
          'End the call and talk to someone you trust.',
          'कॉल बंद करके किसी भरोसेमंद व्यक्ति से बात करें।',
          'Call kaat kar kisi bharosemand vyakti se baat karein.'),
    };

String? reasonFor(AppLanguage l, String id) {
  final equivalent = switch (id) {
    'SECRET_DEMAND' => 'SECRET_REQUEST',
    'PAYMENT_DEMAND' => 'PAYMENT_PULL',
    'AUTHORITY' => 'IMPERSONATION',
    'THREAT' => 'URGENCY_THREAT',
    _ => id,
  };
  if (equivalent == 'SECRECY') {
    return l.text('Telling you to keep the call secret',
        'किसी को न बताने की धमकी', 'Kisi ko na batane ki dhamki');
  }
  final pair = hindiReasonBySignal[equivalent];
  if (pair == null) return null;
  const roman = {
    'PAYMENT_PULL': 'Paise bhejne ka dabaav',
    'IMPERSONATION': 'Police ya bank afsar hone ka daava',
    'URGENCY_THREAT': 'Jaldi karne ki dhamki',
    'SECRET_REQUEST': 'OTP ya PIN maang rahe hain',
    'DIGITAL_ARREST': 'Video call par giraftaari ka jhootha darr',
    'REMOTE_ACCESS': 'Aapke phone ka control maang rahe hain',
    'LINK_RISK': 'Link shak ki hai',
    'REWARD_LURE': 'Inaam ya lottery ka laalach',
    'JOB_LURE': 'Aasaan naukri ka jhaansa',
    'CALLBACK': 'Anjaan number par call karne ko keh rahe hain',
  };
  return l.text(pair.$2, pair.$1, roman[equivalent]!);
}
