/// Feature 9 — Official Contact Verifier. Offline directory, pure Dart.
///
/// Citizens verify suspicious claims against numbers WE ship in the
/// app, never numbers supplied by the caller. Directory is bundled
/// (no network), picture-icon categories, tap to dial.
library;

enum ContactCategory { cybercrime, police, bank, government }

class OfficialContact {
  final String hindiName;
  final String englishName;
  final String number;
  final ContactCategory category;
  const OfficialContact(
      this.hindiName, this.englishName, this.number, this.category);
}

/// Well-known national numbers. Bank entries are the widely published
/// toll-free helplines; verify against each bank's official site
/// before a public release and update via signed rule packs.
const officialContacts = <OfficialContact>[
  OfficialContact('साइबर अपराध हेल्पलाइन', 'Cybercrime helpline (1930)',
      '1930', ContactCategory.cybercrime),
  OfficialContact('पुलिस आपातकाल', 'Police emergency (112)', '112',
      ContactCategory.police),
  OfficialContact('महिला हेल्पलाइन', 'Women helpline (1090, UP)', '1090',
      ContactCategory.police),
  OfficialContact('SBI हेल्पलाइन', 'SBI helpline', '18001234',
      ContactCategory.bank),
  OfficialContact('HDFC बैंक', 'HDFC Bank', '18001600', ContactCategory.bank),
  OfficialContact('PNB हेल्पलाइन', 'PNB helpline', '18001800',
      ContactCategory.bank),
  OfficialContact('बैंक ऑफ बड़ौदा', 'Bank of Baroda', '18005700',
      ContactCategory.bank),
  OfficialContact('UIDAI (आधार)', 'UIDAI Aadhaar', '1947',
      ContactCategory.government),
  OfficialContact('उपभोक्ता हेल्पलाइन', 'Consumer helpline', '1915',
      ContactCategory.government),
];

/// Checks whether a number a caller supplied matches an official one.
/// Returns the official contact if it matches exactly (digits only),
/// null otherwise — a near-match is treated as NOT official, because
/// scammers use lookalike numbers.
OfficialContact? verifyNumber(String supplied) {
  final digits = supplied.replaceAll(RegExp(r'\D'), '');
  // Strip country code for both 10-digit numbers and short codes
  // (+91 1930 -> 1930), but only when what remains could be official.
  var normalised = digits;
  if (digits.startsWith('91') && digits.length > 4) {
    final rest = digits.substring(2);
    if (officialContacts.any((c) => c.number == rest)) normalised = rest;
  }
  for (final c in officialContacts) {
    if (c.number == normalised) return c;
  }
  return null;
}

const verifyWarningHindi =
    'कॉल करने वाले के दिए नंबर पर भरोसा न करें। '
    'ऐप में दिए असली नंबर पर ही कॉल करें।';
