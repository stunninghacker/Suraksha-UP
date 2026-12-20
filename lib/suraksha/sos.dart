/// Feature 7 — golden-hour SOS checklist. Pure Dart state machine.
///
/// One SOS press starts the sequence; the checklist keeps a frightened
/// victim moving step by step instead of abandoning reporting halfway.
/// Honest limit: cybercrime.gov.in has no public API for third-party
/// auto-filing, so we prepare the packet and guide the remaining taps
/// in Hindi voice — we never claim silent auto-filing. See NOTES.md.
library;

import 'family.dart';

enum SosStep {
  stopPayments,
  call1930,
  alertFamily,
  callBank,
  preserveEvidence,
  fileReport,
  saveComplaintNumber,
  done,
}

extension SosStepX on SosStep {
  String get hindiTitle => switch (this) {
        SosStep.stopPayments => 'और पैसे बिल्कुल न भेजें',
        SosStep.call1930 => '1930 पर कॉल करें',
        SosStep.alertFamily => 'परिवार को बताएं',
        SosStep.callBank => 'बैंक को कॉल करके खाता रोकें',
        SosStep.preserveEvidence => 'स्क्रीनशॉट और संदेश संभालकर रखें',
        SosStep.fileReport => 'cybercrime.gov.in पर रिपोर्ट करें',
        SosStep.saveComplaintNumber => 'शिकायत नंबर संभालकर रखें',
        SosStep.done => 'रिपोर्ट पूरी हुई',
      };

  String get hindiGuide => switch (this) {
        SosStep.stopPayments =>
          'धोखेबाज़ से बात बंद करें। कोई और भुगतान न करें।',
        SosStep.call1930 =>
          '1930 राष्ट्रीय साइबर हेल्पलाइन है। जितनी जल्दी कॉल, '
              'पैसे रुकने की संभावना उतनी ज़्यादा।',
        SosStep.alertFamily =>
          'परिवार के सदस्य को घटना की जानकारी भेजी जा रही है।',
        SosStep.callBank =>
          'ऐप में दिए गए असली बैंक नंबर पर ही कॉल करें, '
              'कॉल करने वाले के दिए नंबर पर नहीं।',
        SosStep.preserveEvidence =>
          'संदेश, नंबर और लेन-देन का स्क्रीनशॉट लें। कुछ डिलीट न करें।',
        SosStep.fileReport =>
          'वेबसाइट खुलेगी। जानकारी पहले से भरी मिलेगी जहां संभव है। '
              'आवाज़ आपको हर कदम बताएगी।',
        SosStep.saveComplaintNumber =>
          'मिला शिकायत नंबर यहां लिख लें या स्क्रीनशॉट ले लें।',
        SosStep.done => 'आपने सही कदम उठाए। बैंक और पुलिस से संपर्क में रहें।',
      };
}

class SosChecklist {
  final IncidentPacket packet;
  final Set<SosStep> completed;
  String? complaintNumber;

  SosChecklist({required this.packet, Set<SosStep>? completed})
      : completed = completed ?? {};

  SosStep get currentStep {
    for (final s in SosStep.values) {
      if (s == SosStep.done) return SosStep.done;
      if (!completed.contains(s)) return s;
    }
    return SosStep.done;
  }

  bool get isDone => currentStep == SosStep.done;

  double get progress =>
      completed.length / (SosStep.values.length - 1);

  void complete(SosStep step) {
    if (step != SosStep.done) completed.add(step);
  }

  /// Minutes since the incident — the golden-hour clock shown to the
  /// user and family. Urgency without panic: a clock, not an alarm.
  int goldenHourMinutesLeft(DateTime now) {
    final elapsed = now.difference(packet.at).inMinutes;
    final left = 60 - elapsed;
    return left < 0 ? 0 : left;
  }
}
