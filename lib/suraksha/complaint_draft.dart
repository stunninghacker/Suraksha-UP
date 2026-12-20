import '../settings/app_language.dart';

enum ComplaintCategory {
  financial('Online Financial Fraud'),
  social('Online and Social Media Related Crime'),
  ransomware('Ransomware'),
  hacking('Hacking'),
  crypto('Cryptocurrency Related Crime'),
  other('Any Other Cyber Crime');

  const ComplaintCategory(this.portalLabel);
  final String portalLabel;

  String label(AppLanguage l) => switch (this) {
        financial => l.text(portalLabel, 'ऑनलाइन पैसों की धोखाधड़ी',
            'Online paise ki dhokhadhadi'),
        social => l.text(portalLabel, 'ऑनलाइन या सोशल मीडिया अपराध',
            'Online ya social media apradh'),
        ransomware => l.text(portalLabel, 'रैनसमवेयर', 'Ransomware'),
        hacking => l.text(portalLabel, 'खाते या डिवाइस की हैकिंग',
            'Account ya device hacking'),
        crypto => l.text(portalLabel, 'क्रिप्टोकरेंसी से जुड़ा अपराध',
            'Crypto se juda apradh'),
        other => l.text(portalLabel, 'अन्य साइबर अपराध', 'Doosra cyber apradh'),
      };
}

ComplaintCategory suggestComplaintCategory(String details) {
  final text = details.toLowerCase();
  bool mentions(List<String> words) => words.any(text.contains);
  if (mentions([
    'ransomware',
    'files encrypted',
    'files locked',
    'फ़ाइलें लॉक',
    'file lock'
  ])) {
    return ComplaintCategory.ransomware;
  }
  if (mentions(['crypto', 'bitcoin', 'usdt', 'क्रिप्टो', 'बिटकॉइन'])) {
    return ComplaintCategory.crypto;
  }
  if (mentions([
    'upi',
    'payment',
    'bank',
    'money',
    'refund',
    'rupees',
    'पैसे',
    'भुगतान',
    'बैंक',
    'paise',
    'rupee'
  ])) {
    return ComplaintCategory.financial;
  }
  if (mentions(
      ['hacked', 'account takeover', 'हैक', 'khata hack', 'account hack'])) {
    return ComplaintCategory.hacking;
  }
  if (mentions([
    'instagram',
    'facebook',
    'social media',
    'whatsapp',
    'सोशल मीडिया',
    'व्हाट्सऐप'
  ])) {
    return ComplaintCategory.social;
  }
  return ComplaintCategory.other;
}

/// Avoid copying obvious authentication secrets into the draft.
String redactComplaintSecrets(String value) {
  final numeric = RegExp(
    r'(\b(?:otp|pin|cvv)\b|ओटीपी|पिन)(\s*(?:(?:was|is|था|है)\s*|[:=]\s*)?)[0-9०-९]{3,8}(?![0-9०-९])',
    caseSensitive: false,
  );
  final password = RegExp(
    r'(\bpassword\b|पासवर्ड)(\s*(?:[:=]|\bwas\b|\bis\b|था|है)\s*)[^\s,;\[\]]+',
    caseSensitive: false,
  );
  String mask(Match m) => '${m[1]}${m[2]}[removed]';
  return value.replaceAllMapped(numeric, mask).replaceAllMapped(password, mask);
}

class ComplaintDraft {
  const ComplaintDraft(
      {required this.category,
      required this.details,
      this.when = '',
      this.payment = ''});

  final ComplaintCategory category;
  final String details;
  final String when;
  final String payment;

  String reviewText(AppLanguage l) => [
        '${l.text('Suggested portal category', 'पोर्टल की सुझाई श्रेणी', 'Portal ki suggested category')}: ${category.portalLabel}',
        if (when.trim().isNotEmpty)
          '${l.text('When it happened', 'घटना का समय', 'Ghatna ka samay')}: ${redactComplaintSecrets(when.trim())}',
        if (payment.trim().isNotEmpty)
          '${l.text('Payment details', 'भुगतान की जानकारी', 'Payment ki jankari')}: ${redactComplaintSecrets(payment.trim())}',
        redactComplaintSecrets(details.trim()),
      ].join('\n\n');
}
