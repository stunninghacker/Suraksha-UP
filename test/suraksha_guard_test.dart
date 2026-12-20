import 'package:flutter_test/flutter_test.dart';
import 'package:suraksha_up/rules/scam_engine.dart';
import 'package:suraksha_up/suraksha/notification_guard.dart';
import 'package:suraksha_up/suraksha/risk_card.dart';
import 'package:suraksha_up/suraksha/shield_state.dart';

IncomingNotification notif(
  String body, {
  String sender = 'VM-UNKNOWN',
  bool duringCall = false,
}) =>
    IncomingNotification(
      packageName: 'com.google.android.apps.messaging',
      sender: sender,
      title: sender,
      body: body,
      duringCall: duringCall,
      at: DateTime(2026, 12, 20, 15),
    );

void main() {
  group('NotificationGuard escalation', () {
    final guard = NotificationGuard(trusted: TrustedSenders());

    test('genuine bank alert stays green (silence)', () {
      final r = guard.evaluate(notif(
        'Rs 500 debited from your account XX1234. Available balance Rs 10,240.',
        sender: 'VM-HDFCBK',
      ));
      expect(r.level, ShieldLevel.green);
      expect(r.hindiHeadline, isEmpty);
    });

    test('lone OTP arrival is yellow at most, never red', () {
      final r = guard.evaluate(notif(
        'Your OTP is 482913. Valid for 10 minutes. Do not share it.',
        sender: 'VM-HDFCBK',
      ));
      expect(r.level, ShieldLevel.yellow);
    });

    test('OTP demand + urgency + impersonation is red', () {
      final r = guard.evaluate(notif(
        'HDFC Bank alert: your account will be blocked in 2 hours. '
        'Share OTP immediately to verify KYC.',
      ));
      expect(r.level, ShieldLevel.red);
      expect(r.signalIds, contains('SECRET_REQUEST'));
    });

    test('trap message during an active call is red', () {
      final r = guard.evaluate(notif(
        'Your OTP is 482913. Valid for 10 minutes.',
        duringCall: true,
      ));
      expect(r.level, ShieldLevel.red);
    });

    test('APK trap is at least yellow, red during call', () {
      expect(
          guard.evaluate(notif('Install update: http://x.example/bank.apk'))
              .level,
          isNot(ShieldLevel.green));
      expect(
          guard
              .evaluate(notif('Install: http://x.example/bank.apk',
                  duringCall: true))
              .level,
          ShieldLevel.red);
    });

    test('result never carries message body or OTP value', () {
      final r = guard.evaluate(notif('Your OTP is 482913, share it now'));
      final dump = '${r.signalIds} ${r.hindiHeadline} ${r.hindiAction}';
      expect(dump.contains('482913'), isFalse);
    });
  });

  group('Trusted senders', () {
    test('DLT prefix normalisation matches VM-HDFCBK to HDFCBK', () {
      expect(senderKeyOf('VM-HDFCBK'), 'HDFCBK');
      expect(senderKeyOf('AD-SBIINB'), senderKeyOf('SBIINB'));
    });

    test('trusted sender downgrades yellow to green', () {
      final guard = NotificationGuard(trusted: TrustedSenders(['HDFCBK']));
      final r = guard.evaluate(notif(
        'Your OTP is 482913. Valid for 10 minutes.',
        sender: 'VM-HDFCBK',
      ));
      expect(r.level, ShieldLevel.green);
      expect(r.trustedSender, isTrue);
    });

    test('digital arrest is never downgraded, even for trusted sender', () {
      final guard = NotificationGuard(trusted: TrustedSenders(['POLICE']));
      final r = guard.evaluate(notif(
        'Digital arrest warrant issued. Join video call and do not '
        'disconnect or you will be arrested.',
        sender: 'VM-POLICE',
      ));
      expect(r.level, ShieldLevel.red);
    });

    test('trusted set JSON round-trip', () {
      final t = TrustedSenders(['VM-HDFCBK', 'SBIINB']);
      final back = TrustedSenders.fromJson(t.toJson());
      expect(back.isTrusted('AD-HDFCBK'), isTrue);
      expect(back.isTrusted('VM-SBIINB'), isTrue);
    });
  });

  group('Explainable risk card', () {
    const engine = ScamEngine();

    test('reasons come only from fired signals, in Hindi', () {
      final result = engine.analyze(
          'Police officer speaking. Digital arrest. Transfer money now '
          'and do not tell anyone.');
      final card = buildRiskCard(result, ShieldLevel.red);
      expect(card.reasons, isNotEmpty);
      for (final reason in card.reasons) {
        expect(result.signals.map((s) => s.id), contains(reason.signalId));
        expect(reason.hindi, isNotEmpty);
      }
      expect(card.hindiHeadline, 'धोखे की आशंका');
      expect(card.hindiAction, contains('कॉल बंद करें'));
    });

    test('voice script says exactly what the card shows', () {
      final result = engine.analyze('Share OTP immediately, account blocked');
      final card = buildRiskCard(result, ShieldLevel.red);
      expect(card.hindiVoiceScript, contains(card.hindiHeadline));
      expect(card.hindiVoiceScript, contains(card.hindiAction));
      for (final r in card.reasons) {
        expect(card.hindiVoiceScript, contains(r.hindi));
      }
    });

    test('safe message card has no reasons and calm copy', () {
      final result = engine.analyze('Your train PNR is confirmed.');
      final card = buildRiskCard(result, ShieldLevel.green);
      expect(card.reasons, isEmpty);
      expect(card.hindiHeadline, 'आप सुरक्षित हैं');
    });
  });
}
