import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../analysis/scan_pipeline.dart';
import '../models/verdict.dart';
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
  const VoiceGuideScreen({
    super.key,
    this.initialCommand,
    this.onRequestScreenshotScan,
  });

  final String? initialCommand;
  final VoidCallback? onRequestScreenshotScan;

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
  PipelineResult? _scanResult;
  bool _typing = false;
  double _voiceLevel = 0;
  late String _line;
  String _incident = '';

  bool get _busy =>
      _mood == AvatarMood.speaking ||
      _mood == AvatarMood.listening ||
      _mood == AvatarMood.working;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final settings = AppSettings.instance;
    _line = guideGreeting(settings.activeLanguage, settings.botName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final cmd = widget.initialCommand?.trim();
      if (cmd != null && cmd.isNotEmpty) {
        unawaited(_respond(cmd));
      } else {
        unawaited(_introduce());
      }
    });
  }

  bool _active(int turn) =>
      mounted && turn == _turn && ModalRoute.of(context)?.isCurrent == true;

  Future<void> _syncOverlayState(String state) async {
    try {
      await _native.setOverlayState(state);
    } on PlatformException {
      // Overlay may not be active on this device.
    } on MissingPluginException {
      // Running outside Android (e.g., tests or desktop preview).
    }
  }

  Future<bool> _speak(String line, int turn) async {
    if (!_active(turn)) return false;
    setState(() {
      _line = line;
      _mood = AvatarMood.speaking;
    });
    unawaited(_syncOverlayState('speaking'));
    try {
      final ok = await _native
          .speakGuide(line)
          .timeout(const Duration(seconds: 16), onTimeout: () async {
        await _native.stopGuideSpeech();
        return false;
      });
      if (_active(turn) && !ok) {
        unawaited(_syncOverlayState('normal'));
      }
      return ok;
    } on PlatformException {
      unawaited(_syncOverlayState('normal'));
      return false;
    } on MissingPluginException {
      unawaited(_syncOverlayState('normal'));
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
      unawaited(_syncOverlayState('normal'));
    }
  }

  Future<void> _listen() async {
    final turn = ++_turn;
    setState(() => _mood = AvatarMood.listening);
    unawaited(_syncOverlayState('listening'));
    try {
      final words = await _native
          .listenOnce()
          .timeout(const Duration(seconds: 22), onTimeout: () async {
        await _native.cancelListening();
        return null;
      });
      unawaited(_syncOverlayState('normal'));
      if (_active(turn) && words != null && words.trim().isNotEmpty) {
        await _respond(words);
      } else if (_active(turn)) {
        setState(() => _mood = AvatarMood.calm);
      }
    } on PlatformException catch (e) {
      unawaited(_syncOverlayState('normal'));
      if (_active(turn)) _offerTyping(code: e.code);
    } on MissingPluginException {
      unawaited(_syncOverlayState('normal'));
      if (_active(turn)) _offerTyping();
    }
  }

  void _offerTyping({String? code}) {
    final l = AppSettings.instance.activeLanguage;
    setState(() {
      _typing = true;
      _mood = AvatarMood.calm;
      if (code == 'microphone_denied') {
        _line = l.text(
          'Microphone permission was denied. Allow Microphone in Android settings to speak, or type below.',
          'माइक की अनुमति नहीं मिली। बोलने के लिए Android सेटिंग में माइक अनुमति दें, या नीचे लिखें।',
          'Mic permission nahi mili. Bolne ke liye Android settings mein mic allow karein, ya neeche likhein.',
        );
      } else if (code == 'speech_unavailable') {
        _line = l.text(
          'Speech recognition service is unavailable on this phone right now. You can type below.',
          'इस फ़ोन पर आवाज़ पहचानने की सेवा अभी उपलब्ध नहीं है। आप नीचे लिख सकते हैं।',
          'Is phone par speech recognition abhi available nahi hai. Aap neeche likh sakte hain.',
        );
      } else {
        _line = l.text(
          'Could not hear clearly. Tap Speak to try again, or type below.',
          'साफ़ सुनाई नहीं दिया। फिर से बोलने के लिए दबाएँ, या नीचे लिखें।',
          'Saaf sunai nahi diya. Dobara bolne ke liye tap karein, ya neeche likhein.',
        );
      }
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
    setState(() {
      _mood = AvatarMood.working;
      _scanResult = null;
    });
    unawaited(_syncOverlayState('working'));

    final reply = guideReply(l, words);
    if (reply.action != GuideAction.complaint && words.trim().length > 12) {
      _incident = redactComplaintSecrets(words.trim());
    }
    _reply = reply;

    if (reply.action == GuideAction.readScreen) {
      try {
        final screenText = await _native.captureScreenText();
        if (!_active(turn)) return;
        if (screenText == null || screenText.trim().isEmpty) {
          final emptyMsg = l.text(
            'I could not read any text from the screen. Try again or pick a screenshot from gallery.',
            'स्क्रीन पर कोई पढ़ने लायक टेक्स्ट नहीं मिला। फिर से कोशिश करें या गैलरी से फ़ोटो चुनें।',
            'Screen par koi padhne layak text nahi mila. Dobara koshish karein ya gallery se photo chunein.',
          );
          final spoke = await _speak(emptyMsg, turn);
          if (_active(turn)) {
            setState(() => _mood = AvatarMood.calm);
            if (!spoke) unawaited(_syncOverlayState('normal'));
          }
          return;
        }
        final scanned = await ScanPipeline.instance.analyze(screenText, source: 'image');
        if (!_active(turn)) return;
        _scanResult = scanned;
        final preview = screenText.replaceAll(RegExp(r'\s+'), ' ').trim();
        final shortPreview = preview.length > 180 ? '${preview.substring(0, 180)}…' : preview;
        final verdictLead = switch (scanned.verdict) {
          Verdict.dangerous => l.text('Warning! Scam signs found on screen.', 'सावधान! स्क्रीन पर धोखे के संकेत मिले हैं।', 'Saavdhan! Screen par dhokhe ke sanket mile hain.'),
          Verdict.suspicious => l.text('Be careful. Something on screen looks suspicious.', 'सावधान रहें। स्क्रीन पर कुछ संदिग्ध दिख रहा है।', 'Saavdhan rahein. Screen par kuch shaki dikh raha hai.'),
          Verdict.safe => l.text('No scam signs found on screen.', 'स्क्रीन पर कोई खतरा नहीं मिला।', 'Screen par koi khatra nahi mila.'),
        };
        final spokenSummary = '$verdictLead ${l.text('Screen says:', 'स्क्रीन पर लिखा है:', 'Screen par likha hai:')} $shortPreview. ${scanned.whatToDo}';
        final spoke = await _speak(spokenSummary, turn);
        if (_active(turn)) {
          setState(() => _mood = scanned.verdict == Verdict.safe
              ? AvatarMood.calm
              : AvatarMood.caution);
          unawaited(_syncOverlayState(
              scanned.verdict == Verdict.safe ? 'normal' : 'yellow'));
          if (!spoke) unawaited(_syncOverlayState('normal'));
        }
      } on PlatformException {
        if (_active(turn)) {
          setState(() => _mood = AvatarMood.calm);
          unawaited(_syncOverlayState('normal'));
          if (widget.onRequestScreenshotScan != null) {
            Navigator.of(context).pop();
            widget.onRequestScreenshotScan!.call();
          }
        }
      } on MissingPluginException {
        if (_active(turn)) {
          setState(() => _mood = AvatarMood.calm);
          unawaited(_syncOverlayState('normal'));
        }
      }
      return;
    }

    if (reply.action == GuideAction.scanMessage) {
      final scanned = await ScanPipeline.instance.analyze(words);
      if (!_active(turn)) return;
      _scanResult = scanned;
      final verdictText = '${scanned.category}: ${scanned.explanation} ${scanned.whatToDo}';
      final spoke = await _speak(verdictText, turn);
      if (_active(turn)) {
        setState(() => _mood = scanned.verdict == Verdict.safe
            ? AvatarMood.calm
            : AvatarMood.caution);
        unawaited(_syncOverlayState(
            scanned.verdict == Verdict.safe ? 'normal' : 'yellow'));
        if (!spoke) unawaited(_syncOverlayState('normal'));
      }
      return;
    }

    if (reply.action == GuideAction.showShield) {
      try {
        if (await _native.canDrawOverlays()) {
          await _native.startShield();
        } else {
          await _native.requestOverlayPermission();
        }
      } catch (_) {}
    } else if (reply.action == GuideAction.hideShield) {
      try {
        await _native.stopShield();
      } catch (_) {}
    }

    final answer = reply.action == GuideAction.complaint
        ? '${reply.text} ${l.text('Say yes to open the draft.', 'ड्राफ़्ट खोलने के लिए हाँ कहें।', 'Draft kholne ke liye haan bolein.')}'
        : reply.text;
    final spoke = await _speak(answer, turn);
    if (!_active(turn)) return;

    if (reply.action == GuideAction.scanScreenshot &&
        widget.onRequestScreenshotScan != null) {
      unawaited(_syncOverlayState('normal'));
      Navigator.of(context).pop();
      widget.onRequestScreenshotScan!.call();
      return;
    }
    if (reply.action == GuideAction.checkCall) {
      unawaited(_syncOverlayState('normal'));
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CallCheckScreen()));
      return;
    }
    if (reply.action == GuideAction.familyAlert) {
      unawaited(_syncOverlayState('normal'));
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const FamilySafetyScreen()));
      return;
    }

    if (spoke && reply.action == GuideAction.complaint) {
      await _listen();
      return;
    }
    if (_active(turn)) {
      setState(() =>
          _mood = reply.level.isAlert ? AvatarMood.caution : AvatarMood.calm);
      unawaited(_syncOverlayState('normal'));
    }
  }

  void _openComplaint() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ComplaintScreen(initialDetails: _incident),
      ));

  Future<void> _cancelNative() async {
    try {
      await _native.setOverlayState('normal');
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
    final scan = _scanResult;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.text(
          'Talk to ${settings.botName}',
          '${settings.botName} से बात करें',
          '${settings.botName} se baat karein',
        )),
      ),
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
                        AvatarMood.caution =>
                          scheme.error.withValues(alpha: .35),
                        AvatarMood.listening =>
                          const Color(0xffe8832a).withValues(alpha: .65),
                        AvatarMood.working =>
                          scheme.primary.withValues(alpha: .5),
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
                          voiceLevel: _voiceLevel,
                          size: 196,
                        ),
                      ]),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      liveRegion: true,
                      child: AnimatedContainer(
                        duration: motion(context, 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: _mood == AvatarMood.listening
                              ? const Color(0xffe8832a).withValues(alpha: .16)
                              : _mood == AvatarMood.working
                                  ? scheme.primary.withValues(alpha: .14)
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
                                AvatarMood.working => Icons.autorenew_rounded,
                                AvatarMood.speaking => Icons.volume_up_rounded,
                                _ => Icons.mic_none_rounded,
                              },
                              size: 18,
                              color: _mood == AvatarMood.listening
                                  ? const Color(0xffb45309)
                                  : scheme.onSurface,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              switch (_mood) {
                                AvatarMood.listening => l.text('Listening…',
                                    'सुन रही हूँ…', 'Sun rahi hoon…'),
                                AvatarMood.working => l.text('Working…',
                                    'जाँच रही हूँ…', 'Check kar rahi hoon…'),
                                AvatarMood.speaking => l.text(
                                    '${settings.botName} is speaking',
                                    '${settings.botName} बोल रही है',
                                    '${settings.botName} bol rahi hai'),
                                _ => l.text('Tap Speak or type below',
                                    'बोलने के लिए दबाएँ या लिखें',
                                    'Bolne ke liye tap karein ya likhein'),
                              },
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                Text(_line,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center),
                if (scan != null) ...[
                  const SizedBox(height: 12),
                  LiveRiskCard(
                    level: switch (scan.verdict) {
                      Verdict.dangerous => ShieldLevel.red,
                      Verdict.suspicious => ShieldLevel.yellow,
                      Verdict.safe => ShieldLevel.green,
                    },
                    reasons: scan.signals.map((s) => s.id).toSet().toList(),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ActionChip(
                      label: Text(l.text(
                          'I got scammed', 'मेरे साथ ठगी हुई', 'Scam ho gaya')),
                      onPressed:
                          _busy ? null : () => unawaited(_respond('I got scammed')),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.screenshot_monitor_rounded, size: 16),
                      label: Text(l.text('Read my screen', 'स्क्रीन पढ़ें',
                          'Screen padhein')),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_respond('Take a screenshot and read it')),
                    ),
                    ActionChip(
                      label: Text(l.text('What should I do?', 'क्या करूँ?',
                          'Kya karun?')),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_respond('What should I do?')),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60)),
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
                              'What happened? Paste a link or ask…',
                              'क्या हुआ? लिंक या सवाल लिखें…',
                              'Kya hua? Link ya sawal likhein…')),
                      onSubmitted: _respond),
                  const SizedBox(height: 8),
                  OutlinedButton(
                      onPressed: _busy ? null : () => _respond(_input.text),
                      child:
                          Text(l.text('Send', 'भेजें', 'Bhejein'))),
                ],
                if (action == GuideAction.call1930) ...[
                  const SizedBox(height: 10),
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
                ],
                if (action == GuideAction.complaint ||
                    action == GuideAction.call1930 ||
                    action == GuideAction.sosChecklist) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openComplaint,
                    icon: const Icon(Icons.description_outlined),
                    label: Text(l.text('Prepare complaint',
                        'शिकायत तैयार करें', 'Complaint taiyar karein')),
                  ),
                ],
                if (action == GuideAction.sosChecklist) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => const SafetySosScreen())),
                    icon: const Icon(Icons.sos_rounded),
                    label: Text(l.text('Open SOS checklist',
                        'SOS सूची खोलें', 'SOS checklist kholein')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
