import 'package:flutter_test/flutter_test.dart';
import 'package:suraksha_up/suraksha/check_call.dart';
import 'package:suraksha_up/suraksha/contact_verifier.dart';
import 'package:suraksha_up/suraksha/family.dart';
import 'package:suraksha_up/suraksha/model_picker.dart';
import 'package:suraksha_up/suraksha/payment_guard.dart';
import 'package:suraksha_up/suraksha/qr_check.dart';
import 'package:suraksha_up/suraksha/rehearsal.dart';
import 'package:suraksha_up/suraksha/shield_state.dart';
import 'package:suraksha_up/suraksha/sos.dart';

void main() {
  group('Feature 4 check-this-call', () {
    test('digital arrest script scores red with Hindi reasons', () {
      final r = scoreCallTranscript(
          'Main police officer bol raha hoon. Digital arrest warrant hai. '
          'Kisi ko mat batao, paise transfer karo.');
      expect(r.level, ShieldLevel.red);
      expect(r.matchedIds, contains('DIGITAL_ARREST'));
      expect(r.hindiAction, contains('पुलिस वीडियो कॉल पर पैसे नहीं मांगती'));
    });

    test('normal family call stays green', () {
      final r = scoreCallTranscript('Beta, ghar kab aaoge? Khana bana hai.');
      expect(r.level, ShieldLevel.green);
    });

    test('auto-prompt only for unknown long calls', () {
      expect(
          shouldAutoPromptCallCheck(
              callerKnown: false, callDuration: const Duration(minutes: 3)),
          isTrue);
      expect(
          shouldAutoPromptCallCheck(
              callerKnown: true, callDuration: const Duration(minutes: 30)),
          isFalse);
      expect(
          shouldAutoPromptCallCheck(
              callerKnown: false, callDuration: const Duration(seconds: 30)),
          isFalse);
    });
  });

  group('Feature 5 payment-during-call', () {
    test('UPI app during unknown call is red with cooling-off', () {
      final r = evaluatePaymentMoment(
        foregroundPackage: 'com.phonepe.app',
        callActive: true,
        callerKnown: false,
        currentShield: ShieldLevel.green,
      );
      expect(r.level, ShieldLevel.red);
      expect(r.coolingOffSeconds, 15);
    });

    test('UPI app alone is green silence', () {
      final r = evaluatePaymentMoment(
        foregroundPackage: 'com.phonepe.app',
        callActive: false,
        callerKnown: false,
        currentShield: ShieldLevel.green,
      );
      expect(r.level, ShieldLevel.green);
    });

    test('non-payment app never warns', () {
      final r = evaluatePaymentMoment(
        foregroundPackage: 'com.example.notes',
        callActive: true,
        callerKnown: false,
        currentShield: ShieldLevel.red,
      );
      expect(r.level, ShieldLevel.green);
    });
  });

  group('Feature 6 family', () {
    test('setup completeness and packet share text', () {
      const setup = FamilySetup(
          trustedName: 'Rahul', trustedPhone: '9876543210', codeWord: 'aam');
      expect(setup.isComplete, isTrue);
      final packet = IncidentPacket(
        at: DateTime(2026, 12, 20, 15),
        hindiSummary: 'मां के साथ धोखा हुआ है',
        amountRupees: 50000,
        scammerNumber: '9999999999',
      );
      final text = packet.toShareText();
      expect(text, contains('₹50000'));
      expect(text, contains('1930'));
    });
  });

  group('Feature 7 SOS checklist', () {
    test('steps advance in order, golden-hour clock counts down', () {
      final sos = SosChecklist(
        packet: IncidentPacket(
            at: DateTime(2026, 12, 20, 15), hindiSummary: 'धोखा हुआ'),
      );
      expect(sos.currentStep, SosStep.stopPayments);
      sos.complete(SosStep.stopPayments);
      expect(sos.currentStep, SosStep.call1930);
      expect(sos.goldenHourMinutesLeft(DateTime(2026, 12, 20, 15, 20)), 40);
      expect(sos.goldenHourMinutesLeft(DateTime(2026, 12, 20, 17)), 0);
      for (final s in SosStep.values) {
        sos.complete(s);
      }
      expect(sos.isDone, isTrue);
    });
  });

  group('Feature 8 rehearsal', () {
    test('session scores safe choices and teaches rules', () {
      final session = RehearsalSession();
      while (!session.isDone) {
        final s = session.current!;
        final safeIdx = s.choices.indexWhere((c) => c.isSafe);
        final rule = session.answer(safeIdx);
        expect(rule, isNotEmpty);
      }
      expect(session.correct, session.total);
      expect(session.hindiSummary, contains('बहुत बढ़िया'));
    });
  });

  group('Feature 9 contact verifier', () {
    test('official numbers verify, lookalikes do not', () {
      expect(verifyNumber('1930')?.number, '1930');
      expect(verifyNumber('+91 1930')?.number, '1930');
      expect(verifyNumber('19300'), isNull);
      expect(verifyNumber('9876543210'), isNull);
    });
  });

  group('Feature 10 QR check', () {
    test('UPI QR warns money goes out, never comes in', () {
      final r = checkQr('upi://pay?pa=scammer@okhdfc&pn=Refund%20Desk&am=500');
      expect(r.level, ShieldLevel.yellow);
      expect(r.hindiExplanation, contains('पैसे मिलते नहीं, जाते हैं'));
    });

    test('wifi QR is green', () {
      final r = checkQr('WIFI:T:WPA;S:HomeNet;P:secret;;');
      expect(r.level, ShieldLevel.green);
    });
  });

  group('Feature 11 model picker', () {
    test('tier recommendation by RAM and storage', () {
      expect(recommendTier(ramGb: 2, freeStorageMb: 5000), ModelTier.lite);
      expect(
          recommendTier(ramGb: 4, freeStorageMb: 2000), ModelTier.standard);
      expect(recommendTier(ramGb: 8, freeStorageMb: 5000), ModelTier.pro);
      expect(recommendTier(ramGb: 8, freeStorageMb: 500), ModelTier.lite);
    });

    test('dropdown never offers a model the phone cannot run', () {
      expect(availableTiers(ramGb: 2, freeStorageMb: 10000),
          [ModelTier.lite]);
      expect(availableTiers(ramGb: 4, freeStorageMb: 2000),
          [ModelTier.lite, ModelTier.standard]);
    });
  });
}
