import '../settings/app_language.dart';
import '../suraksha/check_call.dart';
import '../suraksha/safety_copy.dart';
import '../suraksha/shield_state.dart';

enum GuideAction { none, complaint, call1930 }

typedef GuideReply = ({String text, ShieldLevel level, GuideAction action});

GuideReply guideReply(AppLanguage l, String words) {
  final input = words.trim().toLowerCase();
  bool has(List<String> terms) => terms.any(input.contains);
  if (has([
    '1930',
    'lost money',
    'money was taken',
    'paise kat',
    'पैसे कट',
    'पैसे चले गए',
    'unauthorised debit'
  ])) {
    return (
      text: l.text(
          'For missing money, call 1930 promptly. I can help you prepare the details for reporting.',
          'अगर पैसे कट गए हैं, तो जल्दी 1930 पर कॉल करें। मैं रिपोर्ट का विवरण तैयार करने में मदद कर सकती हूँ।',
          'Agar paise kat gaye hain, to jaldi 1930 par call karein. Main report ki details taiyar karne mein madad kar sakti hoon.'),
      level: ShieldLevel.red,
      action: GuideAction.call1930,
    );
  }
  if (has([
    'complaint',
    'file a report',
    'report a scam',
    'report fraud',
    'report it',
    'शिकायत',
    'रिपोर्ट',
    'shikayat',
    'report kar'
  ])) {
    return (
      text: l.text(
          'Let’s prepare your complaint. I can suggest a category and organize your description before you continue on the portal.',
          'चलिए शिकायत तैयार करें। पोर्टल खोलने से पहले मैं श्रेणी सुझाकर आपका विवरण तैयार कर सकती हूँ।',
          'Chaliye complaint taiyar karein. Portal kholne se pehle main category suggest karke details taiyar kar sakti hoon.'),
      level: ShieldLevel.yellow,
      action: GuideAction.complaint,
    );
  }
  final checked = scoreCallTranscript(input);
  if (checked.level.isAlert) {
    final reasons =
        checked.matchedIds.map((id) => reasonFor(l, id)).whereType<String>();
    return (
      text: [
        safetyHeadline(l, checked.level),
        ...reasons,
        safetyAction(l, checked.level)
      ].join('. '),
      level: checked.level,
      action: GuideAction.none,
    );
  }
  return (
    text: l.text(
        'I need a little more detail. Did they ask for money, a verification code, or access to your phone?',
        'थोड़ी और जानकारी चाहिए। क्या उन्होंने पैसे, कोई कोड या फ़ोन का नियंत्रण माँगा?',
        'Thodi aur jaankari chahiye. Kya unhone paise, koi code ya phone ka control maanga?'),
    level: ShieldLevel.green,
    action: GuideAction.none,
  );
}

String guideGreeting(AppLanguage l) => l.text(
      'I’m Suraksha. Tell me what happened, or say you want to report a scam. Please keep passwords and codes private.',
      'मैं सुरक्षा हूँ। बताइए क्या हुआ, या कहिए कि शिकायत करनी है। पासवर्ड और कोड अपने पास रखें।',
      'Main Suraksha hoon. Batayein kya hua, ya kahiye shikayat karni hai. Password aur code apne paas rakhein.',
    );
