/// Feature 5 — payment-during-call warning. Pure Dart decision logic.
///
/// Money leaves at the payment screen; that is the last moment we can
/// interrupt. Foreground-app detection on Android needs Usage Access
/// (user-granted in settings) or accessibility — we use Usage Access
/// only, never accessibility abuse. See NOTES.md. This file decides
/// WHAT to show; the native side reports which app is foreground.
library;

import 'shield_state.dart';

/// Package-name fragments for major UPI / banking apps in India.
const paymentAppFragments = <String>[
  'com.google.android.apps.nbu.paisa', // Google Pay
  'com.phonepe.app',
  'net.one97.paytm',
  'in.org.npci.upiapp', // BHIM
  'com.dreamplug.androidapp', // CRED
  'com.sbi.lotusintouch', 'com.sbi.SBIFreedomPlus',
  'com.hdfcbank', 'com.axis.mobile', 'com.icici', 'com.kotak',
  'com.pnb', 'com.bankofbaroda', 'com.canarabank',
  'com.amazon.mShop', 'com.whatsapp', // WhatsApp Pay lives inside WhatsApp
];

bool isPaymentApp(String packageName) {
  final p = packageName.toLowerCase();
  // WhatsApp alone is not a payment signal; handled by caller via
  // isPaymentScreen when known. Keep it out of the strong list.
  if (p == 'com.whatsapp') return false;
  return paymentAppFragments.any(p.contains);
}

class PaymentGuardResult {
  final ShieldLevel level;
  final String hindiHeadline;
  final String hindiAction;

  /// Cooling-off seconds before the warning can be dismissed.
  final int coolingOffSeconds;
  const PaymentGuardResult({
    required this.level,
    required this.hindiHeadline,
    required this.hindiAction,
    required this.coolingOffSeconds,
  });
}

/// Decision table:
/// - payment app + unknown call active  -> red, 15s cooling-off
/// - payment app + known call active    -> yellow, 5s
/// - payment app + recent red alert     -> red, 15s
/// - otherwise                          -> green, silence
PaymentGuardResult evaluatePaymentMoment({
  required String foregroundPackage,
  required bool callActive,
  required bool callerKnown,
  required ShieldLevel currentShield,
}) {
  if (!isPaymentApp(foregroundPackage)) {
    return const PaymentGuardResult(
      level: ShieldLevel.green,
      hindiHeadline: '',
      hindiAction: '',
      coolingOffSeconds: 0,
    );
  }
  if ((callActive && !callerKnown) || currentShield == ShieldLevel.red) {
    return const PaymentGuardResult(
      level: ShieldLevel.red,
      hindiHeadline: 'रुकिए! पैसे भेजने से पहले सोचें',
      hindiAction: 'कॉल पर बात करते हुए पैसे भेजना धोखे की सबसे बड़ी '
          'पहचान है। पहले कॉल बंद करें, परिवार से पूछें।',
      coolingOffSeconds: 15,
    );
  }
  if (callActive) {
    return const PaymentGuardResult(
      level: ShieldLevel.yellow,
      hindiHeadline: 'सावधान रहें',
      hindiAction: 'कॉल के दौरान पैसे भेज रहे हैं। OTP किसी को न दें।',
      coolingOffSeconds: 5,
    );
  }
  return const PaymentGuardResult(
    level: ShieldLevel.green,
    hindiHeadline: '',
    hindiAction: '',
    coolingOffSeconds: 0,
  );
}
