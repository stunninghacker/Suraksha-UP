import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/app_settings.dart';
import '../suraksha/complaint_draft.dart';
import '../suraksha/complaint_screen.dart';
import '../suraksha/safety_tools.dart';
import '../suraksha/shield_overlay_service.dart';
import '../suraksha/shield_state.dart';
import 'avatar_motion.dart';
import 'guide_reply.dart';
import 'suraksha_avatar.dart';

class VoiceGuideScreen extends StatefulWidget {
  const VoiceGuideScreen({super.key});

  @override
  State<VoiceGuideScreen> createState() => _VoiceGuideScreenState();
}

class _VoiceGuideScreenState extends State<VoiceGuideScreen>
    with WidgetsBindingObserver {
  final _native = ShieldOverlayService();
  final _input = TextEditingController();
  AvatarMood _mood = AvatarMood.greeting;
  int _turn = 0;
  GuideReply? _reply;
  bool _typing = false;
  late String _line;
  String _incident = '';

  bool get _busy =>
      _mood == AvatarMood.speaking || _mood == AvatarMood.listening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _line = guideGreeting(AppSettings.instance.activeLanguage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true)
        unawaited(_introduce());
    });
  }

  bool _active(int turn) =>
      mounted && turn == _turn && ModalRoute.of(context)?.isCurrent == true;

  Future<bool> _speak(String line, int turn) async {
    if (!_active(turn)) return false;
    setState(() {
      _line = line;
      _mood = AvatarMood.speaking;
    });
    try {
      return await _native.speakGuide(line).timeout(const Duration(seconds: 16),
          onTimeout: () async {
        await _native.stopGuideSpeech();
        return false;
      });
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _introduce() async {
    final turn = ++_turn;
    final heard = await _speak(_line, turn);
    if (!_active(turn)) return;
    if (heard) {
      await _listen();
    } else {
      setState(() => _mood = AvatarMood.calm);
    }
  }

  Future<void> _setOverlayListening(bool listening) async {
    try {
      await _native.setListening(listening);
    } on PlatformException {
      // Overlay may not be active on this device.
    } on MissingPluginException {
      // Running outside Android (e.g., tests or desktop preview).
    }
  }

  Future<void> _listen() async {
    final turn = ++_turn;
    setState(() => _mood = AvatarMood.listening);
    unawaited(_setOverlayListening(true));
    try {
      final words = await _native
          .listenOnce()
          .timeout(const Duration(seconds: 22), onTimeout: () async {
        await _native.cancelListening();
        return null;
      });
      unawaited(_setOverlayListening(false));
      if (_active(turn) && words != null && words.trim().isNotEmpty) {
        await _respond(words);
      } else if (_active(turn)) {
        setState(() => _mood = AvatarMood.calm);
      }
    } on PlatformException {
      unawaited(_setOverlayListening(false));
      if (_active(turn)) _offerTyping();
    } on MissingPluginException {
      unawaited(_setOverlayListening(false));
      if (_active(turn)) _offerTyping();
    }
  }

  void _offerTyping() {
    final l = AppSettings.instance.activeLanguage;
    setState(() {
      _typing = true;
      _mood = AvatarMood.calm;
      _line = l.text(
          'Voice input is unavailable on this phone right now. You can type below.',
          'अभी इस फ़ोन पर आवाज़ से जवाब नहीं दे सकते। नीचे लिख सकते हैं।',
          'Abhi is phone par voice input available nahi hai. Neeche likh sakte hain.');
    });
  }

  Future<void> _respond(String words) async {
    if (words.trim().isEmpty) return;
    _input.clear();
    if (_reply?.action == GuideAction.complaint &&
        RegExp(r'^(yes|okay|ok|haan|han|हाँ|हां)[.!। ]*$', caseSensitive: false)
            .hasMatch(words.trim())) {
      _stop();
      _openComplaint();
      return;
    }
    final turn = ++_turn;
    final l = AppSettings.instance.activeLanguage;
    final reply = guideReply(l, words);
    if (reply.action != GuideAction.complaint && words.trim().length > 12) {
      _incident = redactComplaintSecrets(words.trim());
    }
    _reply = reply;
    final answer = reply.action == GuideAction.complaint
        ? '${reply.text} ${l.text('Say yes to open the draft.', 'ड्राफ़्ट खोलने के लिए हाँ कहें।', 'Draft kholne ke liye haan bolein.')}'
        : reply.text;
    final spoke = await _speak(answer, turn);
    if (_active(turn) && spoke && reply.action == GuideAction.complaint) {
      await _listen();
      return;
    }
    if (_active(turn))
      setState(() =>
          _mood = reply.level.isAlert ? AvatarMood.caution : AvatarMood.calm);
  }

  void _openComplaint() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ComplaintScreen(initialDetails: _incident),
      ));

  Future<void> _cancelNative() async {
    try {
      await _native.setListening(false);
      await _native.stopGuideSpeech();
      await _native.cancelListening();
    } on PlatformException {
      // The platform already closed the session.
    } on MissingPluginException {
      // The guide can still be used with typed input.
    }
  }

  void _stop() {
    _turn++;
    if (mounted) setState(() => _mood = AvatarMood.calm);
    unawaited(_cancelNative());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _busy) _stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _turn++;
    if (_busy) unawaited(_cancelNative());
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.watch(context);
    final l = settings.activeLanguage;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final action = _reply?.action;
    return Scaffold(
      appBar: AppBar(
          title: Text(l.text('Talk to Suraksha', 'सुरक्षा से बात करें',
              'Suraksha se baat karein'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                children: [
                  AnimatedContainer(
                    duration: motion(context, 260),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                    decoration: BoxDecoration(
                      color: switch (_mood) {
                        AvatarMood.caution => scheme.errorContainer,
                        AvatarMood.listening =>
                          scheme.brightness == Brightness.dark
                              ? const Color(0xff183529)
                              : const Color(0xffeaf6ee),
                        _ => scheme.surfaceContainerHigh,
                      },
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: switch (_mood) {
                          AvatarMood.caution => scheme.error.withValues(alpha: .35),
                          AvatarMood.listening =>
                            const Color(0xffe8832a).withValues(alpha: .65),
                          _ => scheme.outlineVariant,
                        },
                        width: _mood == AvatarMood.listening ? 2 : 1,
                      ),
                    ),
                    child: Column(children: [
                      SizedBox(
                          height: 204,
                          width: 224,
                          child: Stack(alignment: Alignment.center, children: [
                            SurakshaAvatar(
                                mood: _mood,
                                motion: settings.avatarMotion,
                                size: 196),
                          ])),
                      const SizedBox(height: 6),
                      Semantics(
                          liveRegion: true,
                          child: AnimatedContainer(
                            duration: motion(context, 200),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: _mood == AvatarMood.listening
                                  ? const Color(0xffe8832a)
                                      .withValues(alpha: .16)
                                  : _mood == AvatarMood.speaking
                                      ? scheme.primary.withValues(alpha: .12)
                                      : scheme.surface.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _mood == AvatarMood.listening
                                    ? const Color(0xffe8832a)
                                    : scheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  switch (_mood) {
                                    AvatarMood.listening =>
                                      Icons.graphic_eq_rounded,
                                    AvatarMood.speaking =>
                                      Icons.volume_up_rounded,
                                    _ => Icons.mic_off_outlined,
                                  },
                                  size: 18,
                                  color: _mood == AvatarMood.listening
                                      ? const Color(0xffb45309)
                                      : scheme.onSurface,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _mood == AvatarMood.listening
                                      ? l.text('Listening…', 'सुन रही हूँ…',
                                          'Sun rahi hoon…')
                                      : _mood == AvatarMood.speaking
                                          ? l.text(
                                              'Suraksha is speaking',
                                              'सुरक्षा बोल रही है',
                                              'Suraksha bol rahi hai')
                                          : l.text('Microphone off', 'माइक बंद है',
                                              'Mic band hai'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          )),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  Text(_line,
                      style: theme.textTheme.bodyLarge,
                      textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64)),
                    onPressed: _busy ? _stop : _listen,
                    icon: Icon(
                        _busy ? Icons.stop_rounded : Icons.mic_none_rounded),
                    label: Text(_busy
                        ? l.text('Stop', 'रोकें', 'Rokein')
                        : l.text('Speak', 'बोलें', 'Bolein')),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      if (_busy) _stop();
                      setState(() => _typing = !_typing);
                    },
                    icon: const Icon(Icons.keyboard_outlined),
                    label: Text(l.text(
                        'Type instead', 'लिखकर बताएं', 'Likhkar batayein')),
                  ),
                  if (_typing) ...[
                    TextField(
                        controller: _input,
                        maxLength: 1000,
                        enableSuggestions: false,
                        autocorrect: false,
                        decoration: InputDecoration(
                            labelText: l.text(
                                'What happened?', 'क्या हुआ?', 'Kya hua?')),
                        onSubmitted: _respond),
                    OutlinedButton(
                        onPressed: _busy ? null : () => _respond(_input.text),
                        child:
                            Text(l.text('Reply', 'जवाब दें', 'Jawaab dein'))),
                  ],
                  if (action == GuideAction.call1930)
                    OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              try {
                                await _native.dial1930();
                              } on PlatformException {
                                if (context.mounted) showSafetyError(context);
                              } on MissingPluginException {
                                if (context.mounted) showSafetyError(context);
                              }
                            },
                      icon: const Icon(Icons.call),
                      label: Text(l.text('Call 1930', '1930 पर कॉल करें',
                          '1930 par call karein')),
                    ),
                  if (action == GuideAction.complaint ||
                      action == GuideAction.call1930)
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _openComplaint,
                      icon: const Icon(Icons.description_outlined),
                      label: Text(l.text('Prepare complaint',
                          'शिकायत तैयार करें', 'Complaint taiyar karein')),
                    ),
                ]),
          ),
        ),
      ),
    );
  }
}
