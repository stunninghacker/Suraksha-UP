/// Feature 10 — QR Code Safety Check (Hindi explanation layer).
///
/// Reuses the existing offline QR classifier (lib/analysis/qr_intel.dart).
/// The one lesson that stops UPI QR fraud: scanning a payment QR
/// SENDS money, it never receives it. Voluntary scan only — the user
/// chooses to check before paying.
library;

import '../analysis/qr_intel.dart';
import 'shield_state.dart';

class QrCheckResult {
  final ShieldLevel level;
  final String hindiHeadline;
  final String hindiExplanation;
  final QrReport report;
  const QrCheckResult({
    required this.level,
    required this.hindiHeadline,
    required this.hindiExplanation,
    required this.report,
  });
}

QrCheckResult checkQr(String raw) {
  final report = analyzeQr(raw);
  switch (report.kind) {
    case QrKind.upiPayment:
      final payee = report.upiName ?? report.upiPayee ?? 'अनजान व्यक्ति';
      final amount =
          report.upiAmount != null ? '₹${report.upiAmount}' : 'राशि आप भरेंगे';
      return QrCheckResult(
        level: ShieldLevel.yellow,
        hindiHeadline: 'यह पैसे भेजने वाला QR है',
        hindiExplanation:
            'स्कैन करने से पैसे मिलते नहीं, जाते हैं। '
            'पैसे जाएंगे: $payee ($amount)। '
            'अगर कोई कहे कि स्कैन से पैसे मिलेंगे, वह धोखा है।',
        report: report,
      );
    case QrKind.url:
      return QrCheckResult(
        level: ShieldLevel.yellow,
        hindiHeadline: 'यह वेबसाइट का लिंक है',
        hindiExplanation:
            'यह QR एक वेबसाइट खोलेगा। अनजान वेबसाइट पर बैंक '
            'जानकारी या OTP कभी न डालें।',
        report: report,
      );
    case QrKind.wifi:
      return QrCheckResult(
        level: ShieldLevel.green,
        hindiHeadline: 'यह Wi-Fi का QR है',
        hindiExplanation: 'यह सिर्फ Wi-Fi से जोड़ता है, पैसे से इसका कोई संबंध नहीं।',
        report: report,
      );
    case QrKind.contact:
      return QrCheckResult(
        level: ShieldLevel.green,
        hindiHeadline: 'यह संपर्क कार्ड है',
        hindiExplanation: 'इसमें नाम और नंबर है। पैसे से कोई संबंध नहीं।',
        report: report,
      );
    case QrKind.text:
      return QrCheckResult(
        level: ShieldLevel.green,
        hindiHeadline: 'यह साधारण लिखा हुआ है',
        hindiExplanation: 'इस QR में सिर्फ लिखा हुआ संदेश है।',
        report: report,
      );
    case QrKind.invalid:
      return QrCheckResult(
        level: ShieldLevel.yellow,
        hindiHeadline: 'QR पढ़ा नहीं गया',
        hindiExplanation: 'यह QR समझ नहीं आया। ऐसे QR से भुगतान न करें।',
        report: report,
      );
  }
}
