import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:suraksha_up/avatar/avatar_motion.dart';
import 'package:suraksha_up/avatar/avatar_studio.dart';
import 'package:suraksha_up/avatar/guide_reply.dart';
import 'package:suraksha_up/avatar/voice_guide_screen.dart';
import 'package:suraksha_up/settings/app_language.dart';
import 'package:suraksha_up/settings/app_settings.dart';
import 'package:suraksha_up/suraksha/complaint_draft.dart';
import 'package:suraksha_up/suraksha/complaint_screen.dart';
import 'package:suraksha_up/suraksha/model_picker.dart';

Widget _app(Widget page) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: page,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('custom avatar movement round trips and stored outliers are bounded',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await const AvatarMotion(move: AvatarMove.nod, speed: 1.4, travel: .8)
        .save(prefs);
    final restored = AvatarMotion.read(prefs);
    expect(restored.move, AvatarMove.nod);
    expect(restored.speed, 1.4);
    expect(restored.travel, .8);
    await prefs.setDouble('suraksha_avatar_speed', 50);
    expect(AvatarMotion.read(prefs).speed, 1.6);
  });

  test(
      'safety guide distinguishes urgent loss, reporting, screenshot, link, and suspicious phrases',
      () {
    final l = AppLanguage.english;
    expect(guideReply(l, 'My money was taken').action, GuideAction.call1930);
    expect(guideReply(l, 'I got scammed').action, GuideAction.call1930);
    expect(
        guideReply(l, 'I want to file a report').action, GuideAction.complaint);
    expect(guideReply(l, 'Take a screenshot').action,
        GuideAction.readScreen);
    expect(guideReply(l, 'Scan photo from gallery').action,
        GuideAction.scanScreenshot);
    expect(guideReply(l, 'Check link http://sbi-kyc.xyz').action,
        GuideAction.scanMessage);
    expect(guideReply(l, 'Show shield').action, GuideAction.showShield);
    expect(
        guideReply(l, 'They asked me to share your OTP').text, contains('OTP'));
    expect(guideReply(AppLanguage.hindi, 'शिकायत करनी है').action,
        GuideAction.complaint);
  });

  test(
      'automatic category stays editable and draft masks codes rather than losing incident facts',
      () {
    const text =
        'UPI payment of 2500. OTP: 123456, PIN was 9876 and password: some-secret.';
    final guessed = suggestComplaintCategory(text);
    expect(guessed, ComplaintCategory.financial);
    final draft =
        ComplaintDraft(category: ComplaintCategory.social, details: text);
    final review = draft.reviewText(AppLanguage.english);
    expect(review, contains('Online and Social Media Related Crime'));
    expect(review, contains('2500'));
    expect(review, isNot(contains('123456')));
    expect(review, isNot(contains('9876')));
    expect(review, isNot(contains('some-secret')));
    expect(redactComplaintSecrets('पिन १२३४'), 'पिन [removed]');
  });

  test('device-capacity selection accepts only a known packaged model', () {
    const asset = 'assets/models/gemma-3-1b-it.task';
    expect(selectBundledModel(assets: const [], ramGb: 12, freeStorageMb: 8000),
        isNull);
    expect(
        selectBundledModel(
            assets: const [asset], ramGb: 3, freeStorageMb: 8000),
        isNull);
    expect(
        selectBundledModel(assets: const [asset], ramGb: 8, freeStorageMb: 900),
        asset);
  });

  testWidgets(
      'voice guide greets, listens, and reads back advice without placing a call',
      (tester) async {
    AppSettings.instance.language = AppLanguage.english;
    addTearDown(() => AppSettings.instance.language = null);
    const channel = MethodChannel('suraksha/shield');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final actions = <String>[];
    final overlayStates = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      actions.add(call.method);
      if (call.method == 'setOverlayState') {
        overlayStates.add(call.arguments['state'] as String);
        return null;
      }
      return switch (call.method) {
        'speakGuide' => true,
        'listenOnce' => 'Money was taken from my UPI account.',
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(_app(const VoiceGuideScreen()));
    await tester.pumpAndSettle();
    expect(actions.where((a) => a != 'setOverlayState').take(3),
        ['speakGuide', 'listenOnce', 'speakGuide']);
    expect(overlayStates, containsAllInOrder(['speaking', 'listening', 'working', 'speaking', 'normal']));
    final call1930 = find.text('Call 1930');
    await tester.scrollUntilVisible(call1930, 150);
    expect(call1930, findsOneWidget);
    expect(actions, isNot(contains('dial1930')));
  });

  testWidgets(
      'report keeps the draft local until the user chooses to copy or open the portal',
      (tester) async {
    AppSettings.instance.language = AppLanguage.english;
    addTearDown(() => AppSettings.instance.language = null);
    const channel = MethodChannel('suraksha/shield');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final actions = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      actions.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(_app(
        const ComplaintScreen(initialDetails: 'UPI payment. OTP: 123456.')));
    await tester.pumpAndSettle();
    expect(actions, isEmpty);
    final copy = find.text('Copy reviewed draft');
    await tester.scrollUntilVisible(copy, 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(actions, isEmpty);
    await tester.tap(find.text('Copy draft'));
    await tester.pumpAndSettle();
    expect(actions.single.method, 'copyComplaint');
    expect(actions.single.arguments['text'], isNot(contains('123456')));
    final open = find.text('Continue on cybercrime.gov.in');
    await tester.scrollUntilVisible(open, 160,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(actions.last.method, 'openReport');
  });

  testWidgets('saving a custom motion sends it to the floating renderer',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings.instance;
    settings.language = AppLanguage.english;
    settings.avatarMotion = const AvatarMotion();
    addTearDown(() {
      settings.language = null;
      settings.avatarMotion = const AvatarMotion();
    });
    const channel = MethodChannel('suraksha/shield');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final actions = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      actions.add(call);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(_app(const AvatarStudio()));
    final nod = find.text('Nod');
    await tester.ensureVisible(nod);
    await tester.pumpAndSettle();
    await tester.tap(nod);
    final save = find.text('Save avatar motion');
    await tester.scrollUntilVisible(save, 180);
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(settings.avatarMotion.move, AvatarMove.nod);
    expect(actions.single.method, 'setAvatarMotion');
    expect(actions.single.arguments['move'], 'nod');
  });
}
