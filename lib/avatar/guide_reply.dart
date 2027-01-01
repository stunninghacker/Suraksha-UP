import '../settings/app_language.dart';
import '../suraksha/check_call.dart';
import '../suraksha/safety_copy.dart';
import '../suraksha/shield_state.dart';

enum GuideAction {
  none,
  complaint,
  call1930,
  readScreen,
  scanScreenshot,
  scanMessage,
  checkCall,
  familyAlert,
  sosChecklist,
  showShield,
  hideShield,
}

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
    'unauthorised debit',
    'got scammed',
    'scammed',
    'been scammed',
    'fraud happened',
    'ठगी',
    'धोखा हो गया',
    'dhokha ho gaya',
    'thagi',
  ])) {
    return (
      text: l.text(
        'Stay calm. First, call 1930 immediately to freeze the money, block your card or UPI if needed, and keep screenshots. I can dial 1930 or prepare your complaint draft right now.',
        'घबराएँ नहीं। सबसे पहले तुरंत 1930 पर कॉल करें ताकि पैसे फ्रीज़ हो सकें, जरूरत हो तो कार्ड/UPI बंद करें, और स्क्रीनशॉट संभाल कर रखें। मैं अभी 1930 मिला सकती हूँ या शिकायत तैयार कर सकती हूँ।',
        'Ghabrayein nahi. Sabse pehle turant 1930 par call karein taaki paise freeze ho sakein, aur screenshots sambhal kar rakhein. Main abhi 1930 mila sakti hoon ya complaint taiyar kar sakti hoon.',
      ),
      level: ShieldLevel.red,
      action: GuideAction.call1930,
    );
  }

  if (has([
    'take a screenshot',
    'take screenshot',
    'screenshot',
    'screen shot',
    'read screen',
    'read my screen',
    'what is on my screen',
    'whats on my screen',
    "what's on my screen",
    'स्क्रीनशॉट',
    'स्क्रीन पढ़',
    'स्क्रीन पर क्या',
    'screenshot lo',
    'screenshot le',
  ])) {
    return (
      text: l.text(
        'Taking a screenshot to read what is on your screen.',
        'स्क्रीनशॉट लेकर पढ़ रही हूँ कि स्क्रीन पर क्या है।',
        'Screenshot lekar padh rahi hoon ki screen par kya hai.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.readScreen,
    );
  }

  if (has([
    'photo scan',
    'scan photo',
    'scan image',
    'gallery',
    'फ़ोटो जांच',
    'फोटो जांच',
  ])) {
    return (
      text: l.text(
        'Opening the photo scanner so you can pick an image offline.',
        'फ़ोटो स्कैनर खोल रही हूँ ताकि आप छवि चुनकर ऑफ़लाइन जाँच कर सकें।',
        'Photo scanner khol rahi hoon taaki aap image chunkar offline check kar sakein.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.scanScreenshot,
    );
  }

  if (has([
    'http://',
    'https://',
    'www.',
    'upi://',
    'got a link',
    'received a link',
    'send a link',
    'sent a link',
    'check link',
    'check this link',
    'check message',
    'लिंक मिला',
    'लिंक आया',
    'संदेश जांच',
    'link aaya',
    'link mila',
  ])) {
    return (
      text: l.text(
        'Never tap an unknown link. Let me scan it locally and tell you what to do.',
        'अनजान लिंक पर कभी क्लिक न करें। मैं इसे फ़ोन पर जाँचकर बताती हूँ कि क्या करना है।',
        'Anjaan link par kabhi click na karein. Main ise phone par check karke batati hoon kya karna hai.',
      ),
      level: ShieldLevel.yellow,
      action: GuideAction.scanMessage,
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
    'report kar',
  ])) {
    return (
      text: l.text(
        'Let’s prepare your complaint. I can suggest a category and organize your description before you continue on the portal.',
        'चलिए शिकायत तैयार करें। पोर्टल खोलने से पहले मैं श्रेणी सुझाकर आपका विवरण तैयार कर सकती हूँ।',
        'Chaliye complaint taiyar karein. Portal kholne se pehle main category suggest karke details taiyar kar sakti hoon.',
      ),
      level: ShieldLevel.yellow,
      action: GuideAction.complaint,
    );
  }

  if (has(['check call', 'check this call', 'कॉल जांच', 'call check'])) {
    return (
      text: l.text(
        'Opening Call Check. Tell me what the caller asked for.',
        'कॉल जाँच खोल रही हूँ। बताएं कॉल करने वाले ने क्या माँगा।',
        'Call check khol rahi hoon. Batayein caller ne kya maanga.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.checkCall,
    );
  }

  if (has(['family', 'परिवार', 'parivar'])) {
    return (
      text: l.text(
        'Opening Family Safety so you can alert your trusted contact.',
        'परिवार सुरक्षा खोल रही हूँ ताकि आप अपने भरोसेमंद व्यक्ति को बता सकें।',
        'Family safety khol rahi hoon taaki aap trusted contact ko bata sakein.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.familyAlert,
    );
  }

  if (has(['show shield', 'turn on shield', 'ढाल दिखा', 'shield chalu'])) {
    return (
      text: l.text(
        'Turning on the floating companion.',
        'तैरता सुरक्षा साथी चालू कर रही हूँ।',
        'Floating companion chalu kar rahi hoon.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.showShield,
    );
  }

  if (has(['hide shield', 'turn off shield', 'ढाल छिपा', 'shield band'])) {
    return (
      text: l.text(
        'Hiding the floating companion.',
        'तैरता सुरक्षा साथी छिपा रही हूँ।',
        'Floating companion chhupa rahi hoon.',
      ),
      level: ShieldLevel.green,
      action: GuideAction.hideShield,
    );
  }

  if (has(['sos', 'checklist', 'what should i do', 'what to do', 'क्या करूँ', 'क्या करें', 'kya karu'])) {
    return (
      text: l.text(
        '1. Stop replying and do not send money or OTPs. 2. Call 1930 if money was taken. 3. Take screenshots and file a report on cybercrime.gov.in.',
        '1. बात बंद करें और पैसे या OTP न दें। 2. पैसे कटे हों तो तुरंत 1930 पर कॉल करें। 3. स्क्रीनशॉट रखें और cybercrime.gov.in पर शिकायत दर्ज करें।',
        '1. Baat band karein aur paise ya OTP na dein. 2. Paise kate hon to turant 1930 par call karein. 3. Screenshots rakhein aur cybercrime.gov.in par report karein.',
      ),
      level: ShieldLevel.yellow,
      action: GuideAction.sosChecklist,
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
      'I need a little more detail. Did they ask for money, a verification code, or access to your phone? You can also ask me to scan a screenshot, check a link, or call 1930.',
      'थोड़ी और जानकारी चाहिए। क्या उन्होंने पैसे, कोई कोड या फ़ोन का नियंत्रण माँगा? आप स्क्रीनशॉट जाँचने, लिंक जाँचने या 1930 पर कॉल करने को भी कह सकते हैं।',
      'Thodi aur jaankari chahiye. Kya unhone paise, koi code ya phone ka control maanga? Aap screenshot scan, link check ya 1930 call karne ko bhi keh sakte hain.',
    ),
    level: ShieldLevel.green,
    action: GuideAction.none,
  );
}

String guideGreeting(AppLanguage l, [String botName = 'Suraksha']) => l.text(
      'I’m $botName. Tell me what happened, ask me to scan a screenshot or link, or say you want to report a scam.',
      'मैं $botName हूँ। बताइए क्या हुआ, स्क्रीनशॉट या लिंक जाँचने को कहिए, या शिकायत करने के लिए बोलिए।',
      'Main $botName hoon. Batayein kya hua, screenshot ya link check karne ko kahiye, ya complaint ke liye boliye.',
    );
