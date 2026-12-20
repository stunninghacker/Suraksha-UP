import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suraksha_up/suraksha/shield_state.dart';
import 'package:suraksha_up/suraksha/shield_widget.dart';

void main() {
  group('ShieldState', () {
    final t0 = DateTime(2026, 12, 20, 15);

    test('green is silence: no vibration, not an alert', () {
      expect(ShieldLevel.green.vibrationPattern, isEmpty);
      expect(ShieldLevel.green.isAlert, isFalse);
    });

    test('every level has a Hindi word (colour is never the only cue)', () {
      for (final l in ShieldLevel.values) {
        expect(l.hindiWord, isNotEmpty);
      }
      expect(ShieldLevel.red.hindiWord, 'खतरा');
    });

    test('yellow decays to green after 10 minutes, red after 30', () {
      final yellow = ShieldState(level: ShieldLevel.yellow, since: t0);
      expect(yellow.decayed(t0.add(const Duration(minutes: 9))).level,
          ShieldLevel.yellow);
      expect(yellow.decayed(t0.add(const Duration(minutes: 11))).level,
          ShieldLevel.green);

      final red = ShieldState(level: ShieldLevel.red, since: t0);
      expect(red.decayed(t0.add(const Duration(minutes: 29))).level,
          ShieldLevel.red);
      expect(red.decayed(t0.add(const Duration(minutes: 31))).level,
          ShieldLevel.green);
    });

    test('weaker signal never lowers an active stronger alert', () {
      final red = ShieldState(level: ShieldLevel.red, since: t0);
      final yellow = ShieldState(
          level: ShieldLevel.yellow, since: t0.add(const Duration(minutes: 1)));
      expect(red.escalate(yellow).level, ShieldLevel.red);
      expect(yellow.escalate(red).level, ShieldLevel.red);
    });
  });

  group('Shield widgets (Hindi-first, large targets)', () {
    testWidgets('bubble shows Hindi word for red state', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ShieldBubble(
            state: ShieldState(
                level: ShieldLevel.red, since: DateTime(2026, 12, 20)),
          ),
        ),
      ));
      expect(find.text('खतरा'), findsOneWidget);
    });

    testWidgets('panel shows headline, action and 1930 button',
        (tester) async {
      var sosTapped = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ShieldPanel(
            state: ShieldState(
              level: ShieldLevel.red,
              hindiHeadline: 'धोखे की आशंका',
              hindiAction: 'कॉल बंद करें और परिवार से बात करें',
              since: DateTime(2026, 12, 20),
            ),
            onSos: () => sosTapped = true,
          ),
        ),
      ));
      expect(find.text('धोखे की आशंका'), findsOneWidget);
      expect(find.text('1930 पर कॉल करें'), findsOneWidget);
      expect(find.text('परिवार को बताएं'), findsOneWidget);
      await tester.tap(find.text('1930 पर कॉल करें'));
      expect(sosTapped, isTrue);
    });
  });
}
