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
import 'package:suraksha_up/suraksha/suraksha_screen.dart';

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
    final continueBtn = find.text('Continue');
    await tester.scrollUntilVisible(continueBtn, 150,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();
    expect(prefs.getString('suraksha_language'), 'en');
    expect(settings.activeLanguage, AppLanguage.english);
    expect(calls.map((c) => c.method), containsAll(['setLanguage', 'setBotName']));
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

  testWidgets('shield status uses the foreground paired with its panel color',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings.instance;
    settings.language = AppLanguage.english;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const shield = MethodChannel('suraksha/shield');
    const notifications = MethodChannel('suraksha/notifications');
    messenger.setMockMethodCallHandler(
        shield, (call) async => call.method == 'isVisible' ? false : null);
    messenger.setMockMethodCallHandler(notifications, (_) async => null);
    addTearDown(() {
      settings.language = null;
      messenger.setMockMethodCallHandler(shield, null);
      messenger.setMockMethodCallHandler(notifications, null);
    });
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xff145b43),
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(colorScheme: scheme),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const SurakshaScreen(),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('No active warning')).style?.color,
        scheme.onPrimaryContainer);
    expect(
        tester
            .widget<Text>(find.text('Floating shield is hidden'))
            .style
            ?.color,
        scheme.onPrimaryContainer);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
