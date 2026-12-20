/// Feature 6 — family features. Pure Dart models.
///
/// Trust transfers from family: a son/daughter installs the app, sets
/// the trusted contact and the family code word. The code word defeats
/// AI voice clones — "code word kya hai?" — because a clone cannot
/// know a phrase agreed offline at home.
library;

class FamilySetup {
  final String trustedName;
  final String trustedPhone;

  /// Private verification phrase agreed offline. Stored only on-device.
  final String codeWord;
  const FamilySetup({
    this.trustedName = '',
    this.trustedPhone = '',
    this.codeWord = '',
  });

  bool get isComplete =>
      trustedPhone.trim().length >= 10 && codeWord.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'trustedName': trustedName,
        'trustedPhone': trustedPhone,
        'codeWord': codeWord,
      };
  factory FamilySetup.fromJson(Map<String, dynamic> j) => FamilySetup(
        trustedName: j['trustedName'] as String? ?? '',
        trustedPhone: j['trustedPhone'] as String? ?? '',
        codeWord: j['codeWord'] as String? ?? '',
      );
}

/// Hindi prompt shown/spoken when a caller claims to be a relative.
const codeWordPromptHindi =
    'रुकिए। पहले पूछें: हमारा गुप्त शब्द क्या है? '
    'असली परिवार वाला ही बता पाएगा।';

/// Incident packet sent to family on red escalation / SOS. Contains
/// only what the family needs to act in the golden hour. Built from
/// user-approved data; never auto-collected in the background.
class IncidentPacket {
  final DateTime at;
  final String hindiSummary;
  final String? scammerNumber;
  final String? scammerUpiId;
  final int? amountRupees;
  final String? transactionRef;
  const IncidentPacket({
    required this.at,
    required this.hindiSummary,
    this.scammerNumber,
    this.scammerUpiId,
    this.amountRupees,
    this.transactionRef,
  });

  /// SMS/WhatsApp-shareable text for the family member.
  String toShareText() {
    final b = StringBuffer()
      ..writeln('🚨 Suraksha UP चेतावनी')
      ..writeln(hindiSummary)
      ..writeln('समय: ${at.toLocal()}');
    if (amountRupees != null) b.writeln('राशि: ₹$amountRupees');
    if (scammerNumber != null) b.writeln('संदिग्ध नंबर: $scammerNumber');
    if (scammerUpiId != null) b.writeln('संदिग्ध UPI: $scammerUpiId');
    if (transactionRef != null) b.writeln('Transaction ref: $transactionRef');
    b.writeln('कृपया तुरंत कॉल करें और 1930 पर रिपोर्ट में मदद करें।');
    return b.toString();
  }

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'hindiSummary': hindiSummary,
        'scammerNumber': scammerNumber,
        'scammerUpiId': scammerUpiId,
        'amountRupees': amountRupees,
        'transactionRef': transactionRef,
      };
}
