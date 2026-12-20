import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suraksha_up/settings/app_language.dart';
import 'package:suraksha_up/settings/app_settings.dart';
import 'package:suraksha_up/settings/language_screen.dart';
import 'package:suraksha_up/suraksha/rehearsal.dart';
import 'package:suraksha_up/suraksha/rehearsal_copy.dart';
import 'package:suraksha_up/suraksha/risk_card.dart';
import 'package:suraksha_up/suraksha/safety_copy.dart';
import 'package:suraksha_up/suraksha/safety_tools.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('stored language codes are stable and unsupported choices return null',
      () {
    expect(AppLanguage.fromCode(null), isNull);
    expect(AppLanguage.fromCode('unknown'), isNull);
    for (final language in AppLanguage.values) {
      expect(AppLanguage.fromCode(language.code), language);
    }
    expect(AppLanguage.english.voiceLocale, 'en-IN');
    expect(AppLanguage.hinglish.voiceLocale, 'hi-IN');
  });

  test('each supported language covers rehearsal choices and fired reasons',
      () {
    for (final language in AppLanguage.values) {
      for (final scenario in rehearsalScenarios) {
        final copy = rehearsalCopy(language, scenario);
        expect(copy.choices, hasLength(scenario.choices.length));
        expect(copy.rule, isNotEmpty);
      }
      for (final id in hindiReasonBySignal.keys) {
        expect(reasonFor(language, id), isNotEmpty);
      }
      expect(reasonFor(language, 'UNKNOWN'), isNull);
    }
  });

  testWidgets('picker previews English and persists it only after Continue',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings.instance;
    final calls = <MethodCall>[];
    const channel = MethodChannel('suraksha/shield');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      settings.language = null;
    });
    await tester.pumpWidget(const MaterialApp(home: LanguageScreen()));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'speak');
    expect(calls.single.arguments['locale'], 'en-IN');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('suraksha_language'), isNull);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(prefs.getString('suraksha_language'), 'en');
    expect(settings.activeLanguage, AppLanguage.english);
    expect(calls.last.method, 'setLanguage');
  });

  testWidgets(
      'SOS tap offers confirmation and a completed hold starts checklist',
      (tester) async {
    final settings = AppSettings.instance;
    settings.language = AppLanguage.english;
    addTearDown(() => settings.language = null);
    await tester.pumpWidget(const MaterialApp(home: SafetySosScreen()));
    final hold = find.text('Hold to start SOS checklist');
    await tester.tap(hold);
    await tester.pumpAndSettle();
    expect(find.text('Start the SOS checklist?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(hold));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Stop further payments and end contact.'), findsOneWidget);
  });
}
