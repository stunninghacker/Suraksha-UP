import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../avatar/avatar_motion.dart';
import '../avatar/suraksha_avatar.dart';
import '../avatar/voice_guide_screen.dart';
import '../llm/gemma_service.dart';
import '../settings/app_language.dart';
import '../settings/app_settings.dart';
import '../settings/language_screen.dart';
import 'contact_verifier.dart';
import 'complaint_screen.dart';
import 'notification_guard_service.dart';
import 'safety_copy.dart';
import 'safety_tools.dart';
import 'shield_overlay_service.dart';
import 'shield_state.dart';

class SurakshaScreen extends StatefulWidget {
  const SurakshaScreen({super.key, this.onTalk});

  final VoidCallback? onTalk;

  @override
  State<SurakshaScreen> createState() => _SurakshaScreenState();
}

class _SurakshaScreenState extends State<SurakshaScreen>
    with WidgetsBindingObserver {
  final _shield = ShieldOverlayService();
  final _guard = NotificationGuardService();
  Timer? _expiry;
  bool _floating = false;
  bool _busy = false;
  int _activation = 0;
  DateTime? _lastHover;

  AppLanguage get _language => AppSettings.instance.activeLanguage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _guard.updates.addListener(_onWarning);
    unawaited(_startGuard());
    unawaited(GemmaService.instance.init());
  }

  Future<void> _startGuard() async {
    try {
      await _shield.setLanguage(_language);
      await _shield.setAvatarMotion(AppSettings.instance.avatarMotion);
      await _guard.loadTrusted();
      if (mounted) _guard.start();
    } on MissingPluginException {
      // The notification bridge is available on Android.
    }
    await _refreshShield();
  }

  void _onWarning() {
    if (!mounted) return;
    _expiry?.cancel();
    final duration = _guard.current.level == ShieldLevel.red
        ? const Duration(minutes: 30, milliseconds: 5)
        : const Duration(minutes: 10, milliseconds: 5);
    _expiry = Timer(duration, () {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refreshShield());
  }

  Future<void> _refreshShield() async {
    try {
      final visible = await _shield.isVisible();
      if (mounted) setState(() => _floating = visible);
    } on MissingPluginException {
      // The floating shield is available on Android.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _expiry?.cancel();
    _guard.updates.removeListener(_onWarning);
    unawaited(_guard.stop());
    _guard.updates.dispose();
    super.dispose();
  }

  void _open(Widget screen) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  void _talk() {
    setState(() => _activation++);
    final openGuide = widget.onTalk;
    if (openGuide == null)
      _open(const VoiceGuideScreen());
    else
      openGuide();
  }

  Future<void> _hover() async {
    final now = DateTime.now();
    if (_lastHover != null &&
        now.difference(_lastHover!) < const Duration(seconds: 20)) return;
    _lastHover = now;
    final l = _language;
    try {
      await _shield.speak(l.text(
          'Tap to talk to Suraksha.',
          'सुरक्षा से बात करने के लिए छुएँ।',
          'Suraksha se baat karne ke liye tap karein.'));
    } on PlatformException {
      // Hover never activates the microphone.
    } on MissingPluginException {
      // The avatar remains available with typed input.
    }
  }

  Future<void> _toggleShield() async {
    final l = _language;
    setState(() => _busy = true);
    try {
      if (_floating) {
        await _shield.stopShield();
        if (mounted) setState(() => _floating = false);
      } else if (await _shield.canDrawOverlays()) {
        await _shield.startShield();
        if (mounted)
          setState(() {
            _floating = true;
            _activation++;
          });
      } else if (mounted) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.layers_outlined),
            title: Text(l.text('Show the floating shield', 'तैरती ढाल दिखाएँ',
                'Floating shield dikhayein')),
            content: Text(l.text(
              'Android asks permission to show the shield over other apps. You can hide it from the shield itself.',
              'दूसरे ऐप पर ढाल दिखाने के लिए Android की अनुमति चाहिए। ढाल से ही इसे छिपा सकते हैं।',
              'Doosre apps par shield dikhane ke liye Android ki permission chahiye. Shield se hi ise chhupa sakte hain.',
            )),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(l.text('Later', 'बाद में', 'Baad mein'))),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l.text(
                      'Open settings', 'सेटिंग खोलें', 'Settings kholein'))),
            ],
          ),
        );
        if (proceed == true && mounted)
          await _shield.requestOverlayPermission();
      }
    } on PlatformException {
      if (mounted) showSafetyError(context);
    } on MissingPluginException {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.watch(context);
    final l = settings.activeLanguage;
    final colors = Theme.of(context).colorScheme;
    final level = _guard.current.decayed(DateTime.now()).level;
    final latest = level.isAlert ? _guard.updates.value : null;
    final duration = motion(context, 220);
    final (heroBackground, heroForeground) = switch (level) {
      ShieldLevel.red => (colors.errorContainer, colors.onErrorContainer),
      ShieldLevel.yellow => colors.brightness == Brightness.dark
          ? (const Color(0xff594016), const Color(0xffffebbd))
          : (const Color(0xffffebbd), const Color(0xff493000)),
      ShieldLevel.green => (colors.primaryContainer, colors.onPrimaryContainer),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('Suraksha UP'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(
                builder: (route) =>
                    LanguageScreen(onDone: () => Navigator.pop(route)),
              ))
                  .then((_) {
                if (mounted) setState(() {});
              }),
              icon: const Icon(Icons.language_rounded),
              label: Text(l.label),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              AnimatedContainer(
                duration: duration,
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                decoration: BoxDecoration(
                  color: heroBackground,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    MouseRegion(
                      onEnter: (event) {
                        if (event.kind == PointerDeviceKind.mouse)
                          unawaited(_hover());
                      },
                      child: Tooltip(
                        message: l.text('Talk to Suraksha',
                            'सुरक्षा से बात करें', 'Suraksha se baat karein'),
                        child: InkResponse(
                          onTap: _talk,
                          radius: 72,
                          child: SizedBox(
                            width: 170,
                            height: 150,
                            child:
                                Stack(alignment: Alignment.center, children: [
                              if (_activation > 0 &&
                                  !MediaQuery.disableAnimationsOf(context))
                                TweenAnimationBuilder<double>(
                                  key: ValueKey(_activation),
                                  duration: const Duration(milliseconds: 680),
                                  tween: Tween(begin: 0, end: 1),
                                  curve: Curves.easeOutCubic,
                                  builder: (_, value, __) => Opacity(
                                    opacity: (1 - value) * .75,
                                    child: Container(
                                        width: 70 + value * 95,
                                        height: 70 + value * 95,
                                        decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                                color: heroForeground,
                                                width: 4))),
                                  ),
                                ),
                              SurakshaAvatar(
                                  mood: level.isAlert
                                      ? AvatarMood.caution
                                      : AvatarMood.calm,
                                  motion: settings.avatarMotion,
                                  size: 145),
                              Positioned(
                                  right: 7,
                                  bottom: 12,
                                  child: CircleAvatar(
                                    radius: 17,
                                    backgroundColor: heroForeground,
                                    foregroundColor: heroBackground,
                                    child:
                                        const Icon(Icons.mic_rounded, size: 20),
                                  )),
                            ]),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(safetyHeadline(l, level),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                                color: heroForeground,
                                fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                        _floating
                            ? l.text(
                                'Floating shield is visible',
                                'तैरती ढाल दिख रही है',
                                'Floating shield dikh rahi hai')
                            : l.text(
                                'Floating shield is hidden',
                                'तैरती ढाल छिपी है',
                                'Floating shield chhupi hai'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodyLarge
                            ?.copyWith(color: heroForeground)),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _busy ? null : _toggleShield,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(60),
                        backgroundColor: heroForeground,
                        foregroundColor: heroBackground,
                      ),
                      icon: Icon(_floating
                          ? Icons.visibility_off_outlined
                          : Icons.shield_outlined),
                      label: Text(_floating
                          ? l.text('Hide floating shield', 'तैरती ढाल छिपाएँ',
                              'Floating shield chhupayein')
                          : l.text('Show floating shield', 'तैरती ढाल दिखाएँ',
                              'Floating shield dikhayein')),
                    ),
                  ],
                ),
              ),
              if (latest != null) ...[
                const SizedBox(height: 12),
                LiveRiskCard(level: level, reasons: latest.signalIds),
              ],
              const SizedBox(height: 24),
              Text(
                  l.text('What do you need?', 'आपको क्या चाहिए?',
                      'Aapko kya chahiye?'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              SafetyTile(
                icon: Icons.mic_none_rounded,
                title: l.text(
                    'Check this call', 'कॉल की जाँच करें', 'Call check karein'),
                subtitle: l.text(
                    'Tell us what the caller asked for',
                    'बताएँ कि कॉल करने वाले ने क्या माँगा',
                    'Batayein caller ne kya maanga'),
                onTap: () => _open(const CallCheckScreen()),
              ),
              SafetyTile(
                icon: Icons.sos_rounded,
                title: l.text(
                    'Get urgent help', 'तुरंत मदद लें', 'Turant madad lein'),
                subtitle: l.text(
                    'Call 1930 or follow the SOS checklist',
                    '1930 पर कॉल करें या SOS सूची देखें',
                    '1930 par call karein ya SOS list dekhein'),
                onTap: () => _open(const SafetySosScreen()),
                urgent: true,
              ),
              SafetyTile(
                icon: Icons.group_outlined,
                title: l.text('Family safety', 'परिवार की सुरक्षा',
                    'Parivar ki suraksha'),
                subtitle: l.text(
                    'Set a trusted contact and a code word',
                    'भरोसेमंद नंबर और गुप्त शब्द तय करें',
                    'Bharosemand number aur code word set karein'),
                onTap: () => _open(const FamilySafetyScreen()),
              ),
              SafetyTile(
                icon: Icons.description_outlined,
                title: l.text('Prepare a complaint', 'शिकायत तैयार करें',
                    'Complaint taiyar karein'),
                subtitle: l.text(
                    'Describe the incident, then continue on the official portal',
                    'घटना बताएं, फिर सरकारी पोर्टल पर जाएँ',
                    'Ghatna batayein, phir official portal par jaayein'),
                onTap: () => _open(const ComplaintScreen()),
              ),
              SafetyTile(
                icon: Icons.school_outlined,
                title: l.text('Scam rehearsal', 'धोखा पहचान अभ्यास',
                    'Dhokha pehchanne ki practice'),
                subtitle: l.text(
                    'Practise with four example scams',
                    'चार उदाहरणों से अभ्यास करें',
                    'Chaar examples se practice karein'),
                onTap: () => _open(const SafetyRehearsalScreen()),
              ),
              const SizedBox(height: 14),
              SafetyTile(
                icon: Icons.notifications_active_outlined,
                title: l.text('Notification guard', 'नोटिफिकेशन सुरक्षा',
                    'Notification suraksha'),
                subtitle: l.text(
                    'Choose whether Android can share notifications with this app',
                    'तय करें कि Android इस ऐप को नोटिफिकेशन दिखाए या नहीं',
                    'Chunein ki Android is app ko notifications dikhaye ya nahi'),
                onTap: () => _open(const NotificationPermissionScreen()),
              ),
              SafetyTile(
                icon: Icons.verified_outlined,
                title: l.text('Official contacts', 'असली सरकारी नंबर',
                    'Asli sarkaari number'),
                onTap: () => _open(const OfficialContactsScreen()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OfficialContactsScreen extends StatefulWidget {
  const OfficialContactsScreen({super.key});

  @override
  State<OfficialContactsScreen> createState() => _OfficialContactsScreenState();
}

class _OfficialContactsScreenState extends State<OfficialContactsScreen> {
  final _number = TextEditingController();
  String? _checked;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.instance.activeLanguage;
    return SafetyPage(
      title: l.text(
          'Official contacts', 'असली सरकारी नंबर', 'Asli sarkaari number'),
      icon: Icons.verified_outlined,
      children: [
        Text(l.text(
            'A displayed caller ID can be faked. Use the number in the directory to call back.',
            'कॉलर ID नकली हो सकती है। वापस कॉल करने के लिए सूची का नंबर इस्तेमाल करें।',
            'Caller ID nakli ho sakti hai. Wapas call karne ke liye list ka number use karein.')),
        const SizedBox(height: 16),
        TextField(
          controller: _number,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
              labelText: l.text('Number to check', 'जाँचने का नंबर',
                  'Check karne ka number')),
        ),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: () => setState(() => _checked = _number.text),
            child: Text(l.text('Check directory', 'सूची में जाँचें',
                'List mein check karein'))),
        if (_checked != null)
          Text(verifyNumber(_checked!) != null
              ? l.text('Number matches the directory.', 'नंबर सूची में है।',
                  'Number list mein hai.')
              : l.text(
                  'Number is absent from this directory.',
                  'नंबर इस सूची में नहीं है।',
                  'Number is list mein nahi hai.')),
        const SizedBox(height: 20),
        for (final contact in officialContacts)
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: Text(l == AppLanguage.hindi
                ? contact.hindiName
                : contact.englishName),
            trailing: Text(contact.number),
            onTap: () async {
              try {
                await ShieldOverlayService().dialContact(contact.number);
              } on PlatformException {
                if (context.mounted) showSafetyError(context);
              } on MissingPluginException {
                if (context.mounted) showSafetyError(context);
              }
            },
          ),
      ],
    );
  }
}
