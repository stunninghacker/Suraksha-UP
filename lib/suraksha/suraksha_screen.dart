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
import 'complaint_screen.dart';
import 'contact_verifier.dart';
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
  bool _overlayAllowed = false;
  bool _busy = false;
  int _activation = 0;
  int _tipIndex = 0;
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
      await _shield.setBotName(AppSettings.instance.botName);
      await _shield.setAvatarMotion(AppSettings.instance.avatarMotion);
      if (AppSettings.instance.wakeWordEnabled) {
        await _shield.setWakeWordEnabled(true);
      }
      await _guard.loadTrusted();
      if (mounted) {
        _guard.start();
      }
    } on MissingPluginException {
      // The notification bridge is available on Android.
    }
    await _refreshShield();
  }

  void _onWarning() {
    if (!mounted) {
      return;
    }
    _expiry?.cancel();
    final duration = _guard.current.level == ShieldLevel.red
        ? const Duration(minutes: 30, milliseconds: 5)
        : const Duration(minutes: 10, milliseconds: 5);
    _expiry = Timer(duration, () {
      if (mounted) {
        setState(() {});
      }
    });
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshShield());
    }
  }

  Future<void> _refreshShield() async {
    try {
      final visible = await _shield.isVisible();
      final allowed = await _shield.canDrawOverlays();
      if (mounted) {
        setState(() {
          _floating = visible;
          _overlayAllowed = allowed;
        });
      }
    } on MissingPluginException {
      // The floating shield is available on Android.
    } on PlatformException {
      // Ignore transient platform errors when checking overlay status.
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
    if (openGuide == null) {
      _open(const VoiceGuideScreen());
    } else {
      openGuide();
    }
  }

  Future<void> _dial1930() async {
    try {
      await _shield.dial1930();
    } on PlatformException {
      if (mounted) {
        showSafetyError(context);
      }
    } on MissingPluginException {
      if (mounted) {
        showSafetyError(context);
      }
    }
  }

  Future<void> _hover() async {
    final now = DateTime.now();
    if (_lastHover != null &&
        now.difference(_lastHover!) < const Duration(seconds: 20)) {
      return;
    }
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
        if (mounted) {
          setState(() => _floating = false);
        }
      } else if (await _shield.canDrawOverlays()) {
        await _shield.startShield();
        if (mounted) {
          setState(() {
            _floating = true;
            _overlayAllowed = true;
            _activation++;
          });
        }
      } else if (mounted) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(Icons.layers_outlined),
            title: Text(l.text('Show the floating shield', 'तैरती ढाल दिखाएँ',
                'Floating shield dikhayein')),
            content: Text(l.text(
              'Android asks permission to show our mascot over other apps. You can hide it anytime by dragging it to Remove.',
              'दूसरे ऐप पर सुरक्षा साथी दिखाने के लिए Android की अनुमति चाहिए। आप इसे हटाएँ पर खींचकर कभी भी छिपा सकते हैं।',
              'Doosre apps par mascot dikhane ke liye Android ki permission chahiye. Ise Remove par drag karke kabhi bhi chhupa sakte hain.',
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
        if (proceed == true && mounted) {
          await _shield.requestOverlayPermission();
        }
      }
    } on PlatformException {
      if (mounted) {
        showSafetyError(context);
      }
    } on MissingPluginException {
      if (mounted) {
        showSafetyError(context);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  List<(String, String)> _tips(AppLanguage l) => [
        (
          l.text('Golden Rule', 'जरूरी नियम', 'Zaroori Niyam'),
          l.text(
            'No police, CBI, or court ever arrests you on a video call. Hang up immediately.',
            'कोई भी पुलिस, CBI या कोर्ट वीडियो कॉल पर गिरफ्तारी नहीं करती। तुरंत कॉल काटें।',
            'Koi police, CBI ya court video call par digital arrest nahi karta. Turant call kaatein.',
          ),
        ),
        (
          l.text('QR Truth', 'QR का सच', 'QR ka Sach'),
          l.text(
            'Scanning a UPI QR can only SEND money. It can never give you a refund or prize.',
            'UPI QR स्कैन करने से सिर्फ़ पैसे भेजे जाते हैं — रिफंड या इनाम कभी नहीं मिलता।',
            'UPI QR scan karne se sirf paise bheje jaate hain, refund ya inaam kabhi nahi milta.',
          ),
        ),
        (
          l.text('Golden Hour', 'गोल्डन आवर', 'Golden Hour'),
          l.text(
            'If money leaves your account unfairly, dial 1930 immediately to help freeze the transfer.',
            'अगर धोखे से पैसे कट जाएं, तो तुरंत 1930 पर कॉल करें ताकि पैसे फ्रीज़ हो सकें।',
            'Agar dhokhe se paise kat jaayein, turant 1930 par call karein.',
          ),
        ),
        (
          l.text('Secret Codes', 'OTP सुरक्षा', 'OTP Suraksha'),
          l.text(
            'Real bank staff never ask for OTP, PIN, CVV, or screen-sharing apps like AnyDesk.',
            'असली बैंक अधिकारी कभी OTP, PIN, CVV या स्क्रीन-शेयर ऐप नहीं मांगते।',
            'Asli bank officer kabhi OTP, PIN, CVV ya screen-share app nahi maangta.',
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.watch(context);
    final l = settings.activeLanguage;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
    final tips = _tips(l);
    final currentTip = tips[_tipIndex % tips.length];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Suraksha'),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: colors.tertiary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'UP',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .6,
                ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ActionChip(
              avatar: const Icon(Icons.language_rounded, size: 17),
              label: Text(
                l.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(
                builder: (route) =>
                    LanguageScreen(onDone: () => Navigator.pop(route)),
              ))
                  .then((_) {
                if (mounted) {
                  setState(() {});
                }
              }),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              _SoftReveal(
                delayMs: 0,
                child: AnimatedContainer(
                  duration: duration,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: heroBackground,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: heroForeground.withValues(alpha: .16),
                    ),
                  ),
                  child: Column(
                    children: [
                      // Signature saffron ribbon accent.
                      Container(height: 4, color: colors.tertiary),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                        child: Column(
                          children: [
                            // Compact status chips for instant clarity.
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                _StatusPill(
                                  icon: Icons.wifi_off_rounded,
                                  label: l.text('Offline', 'ऑफ़लाइन', 'Offline'),
                                  foreground: heroForeground,
                                ),
                                _StatusPill(
                                  icon: _floating
                                      ? Icons.layers_rounded
                                      : _overlayAllowed
                                          ? Icons.check_circle_outline_rounded
                                          : Icons.layers_outlined,
                                  label: _floating
                                      ? l.text('${settings.botName} on',
                                          '${settings.botName} चालू',
                                          '${settings.botName} on')
                                      : _overlayAllowed
                                          ? l.text('Overlay ready', 'ओवरले तैयार',
                                              'Overlay ready')
                                          : l.text('Grant overlay', 'अनुमति दें',
                                              'Permission dein'),
                                  foreground: heroForeground,
                                ),
                                _StatusPill(
                                  icon: settings.wakeWordEnabled
                                      ? Icons.hearing_rounded
                                      : Icons.hearing_disabled_rounded,
                                  label: settings.wakeWordEnabled
                                      ? l.text('Say "${settings.botName}"',
                                          '"${settings.botName}" बोलें',
                                          '"${settings.botName}" bolein')
                                      : l.text('Tap to talk',
                                          'बात करने को छुएँ',
                                          'Baat karne ko tap'),
                                  foreground: heroForeground,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            MouseRegion(
                              onEnter: (event) {
                                if (event.kind == PointerDeviceKind.mouse) {
                                  unawaited(_hover());
                                }
                              },
                              child: Tooltip(
                                message: l.text(
                                  'Tap to talk to Suraksha',
                                  'सुरक्षा से बात करें',
                                  'Suraksha se baat karein',
                                ),
                                child: InkResponse(
                                  onTap: _talk,
                                  radius: 78,
                                  child: SizedBox(
                                    width: 176,
                                    height: 158,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        if (_activation > 0 &&
                                            !MediaQuery.disableAnimationsOf(
                                                context))
                                          TweenAnimationBuilder<double>(
                                            key: ValueKey(_activation),
                                            duration: const Duration(
                                                milliseconds: 680),
                                            tween: Tween(begin: 0, end: 1),
                                            curve: Curves.easeOutCubic,
                                            builder: (_, value, __) => Opacity(
                                              opacity: (1 - value) * .7,
                                              child: Container(
                                                width: 72 + value * 98,
                                                height: 72 + value * 98,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: heroForeground,
                                                    width: 3.5,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        SurakshaAvatar(
                                          mood: level.isAlert
                                              ? AvatarMood.caution
                                              : AvatarMood.calm,
                                          motion: settings.avatarMotion,
                                          size: 152,
                                        ),
                                        Positioned(
                                          right: 8,
                                          bottom: 12,
                                          child: Material(
                                            color: heroForeground,
                                            shape: const CircleBorder(),
                                            elevation: 0,
                                            child: Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Icon(
                                                Icons.mic_rounded,
                                                size: 19,
                                                color: heroBackground,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              safetyHeadline(l, level),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: heroForeground,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _floating
                                  ? l.text(
                                      'Floating shield is visible',
                                      'तैरती ढाल दिख रही है',
                                      'Floating shield dikh rahi hai',
                                    )
                                  : l.text(
                                      'Floating shield is hidden',
                                      'तैरती ढाल छिपी है',
                                      'Floating shield chhupi hai',
                                    ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: heroForeground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _busy ? null : _toggleShield,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                backgroundColor: heroForeground,
                                foregroundColor: heroBackground,
                              ),
                              icon: Icon(_floating
                                  ? Icons.visibility_off_outlined
                                  : Icons.shield_outlined),
                              label: Text(_floating
                                  ? l.text('Hide floating shield',
                                      'तैरती ढाल छिपाएँ',
                                      'Floating shield chhupayein')
                                  : l.text('Show floating shield',
                                      'तैरती ढाल दिखाएँ',
                                      'Floating shield dikhayein')),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (latest != null) ...[
                const SizedBox(height: 12),
                LiveRiskCard(level: level, reasons: latest.signalIds),
              ],
              const SizedBox(height: 20),
              _SoftReveal(
                delayMs: 80,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.text('Quick actions', 'तुरंत कदम', 'Turant kadam'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.call_rounded,
                            title: l.text('Call 1930', '1930 कॉल', '1930 Call'),
                            subtitle: l.text('Cyber helpline', 'साइबर हेल्पलाइन',
                                'Cyber helpline'),
                            urgent: true,
                            onTap: _dial1930,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.mic_none_rounded,
                            title: l.text('Check call', 'कॉल जाँचें',
                                'Call check'),
                            subtitle: l.text('Verify suspicious words',
                                'संदिग्ध बात जाँचें', 'Shaki baat check'),
                            onTap: () => _open(const CallCheckScreen()),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.description_outlined,
                            title: l.text(
                                'Complaint', 'शिकायत लिखें', 'Complaint'),
                            subtitle: l.text('Draft for govt portal',
                                'सरकारी पोर्टल ड्राफ़्ट', 'Portal draft'),
                            onTap: () => _open(const ComplaintScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickActionCard(
                            icon: Icons.sos_rounded,
                            title: l.text('SOS checklist', 'SOS सूची',
                                'SOS checklist'),
                            subtitle: l.text('Urgent recovery steps',
                                'बचाव के कदम', 'Bachav ke kadam'),
                            onTap: () => _open(const SafetySosScreen()),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _SoftReveal(
                delayMs: 140,
                child: _SafetyTipCard(
                  heading: currentTip.$1,
                  body: currentTip.$2,
                  nextLabel: l.text('Next tip', 'अगली सलाह', 'Agla tip'),
                  onNext: () => setState(() => _tipIndex++),
                ),
              ),
              const SizedBox(height: 20),
              _SoftReveal(
                delayMs: 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.text('What do you need?', 'आपको क्या चाहिए?',
                          'Aapko kya chahiye?'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SafetyTile(
                      icon: Icons.group_outlined,
                      title: l.text('Family safety', 'परिवार की सुरक्षा',
                          'Parivar ki suraksha'),
                      subtitle: l.text(
                        'Set a trusted contact and a code word',
                        'भरोसेमंद नंबर और गुप्त शब्द तय करें',
                        'Bharosemand number aur code word set karein',
                      ),
                      onTap: () => _open(const FamilySafetyScreen()),
                    ),
                    SafetyTile(
                      icon: Icons.school_outlined,
                      title: l.text('Scam rehearsal', 'धोखा पहचान अभ्यास',
                          'Dhokha pehchanne ki practice'),
                      subtitle: l.text(
                        'Practise with four example scams',
                        'चार उदाहरणों से अभ्यास करें',
                        'Chaar examples se practice karein',
                      ),
                      onTap: () => _open(const SafetyRehearsalScreen()),
                    ),
                    SafetyTile(
                      icon: Icons.notifications_active_outlined,
                      title: l.text('Notification guard', 'नोटिफिकेशन सुरक्षा',
                          'Notification suraksha'),
                      subtitle: l.text(
                        'Choose whether Android can share notifications with this app',
                        'तय करें कि Android इस ऐप को नोटिफिकेशन दिखाए या नहीं',
                        'Chunein ki Android is app ko notifications dikhaye ya nahi',
                      ),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: foreground.withValues(alpha: .2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatefulWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.urgent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool urgent;

  @override
  State<_QuickActionCard> createState() => _QuickActionCardState();
}

class _QuickActionCardState extends State<_QuickActionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bg = widget.urgent ? colors.errorContainer : colors.surfaceContainerLow;
    final fg = widget.urgent ? colors.onErrorContainer : colors.onSurface;
    final border = widget.urgent
        ? colors.error.withValues(alpha: .4)
        : colors.outlineVariant;
    final reduced = MediaQuery.disableAnimationsOf(context);

    return AnimatedScale(
      scale: _pressed && !reduced ? .97 : 1,
      duration: reduced ? Duration.zero : const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTapDown: (_) => setState(() => _pressed = true),
          onTapCancel: () => setState(() => _pressed = false),
          onTapUp: (_) => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: widget.urgent
                        ? colors.error
                        : colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 20,
                    color: widget.urgent
                        ? colors.onError
                        : colors.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fg.withValues(alpha: .78),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SafetyTipCard extends StatelessWidget {
  const _SafetyTipCard({
    required this.heading,
    required this.body,
    required this.nextLabel,
    required this.onNext,
  });

  final String heading;
  final String body;
  final String nextLabel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onNext,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: colors.tertiary),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: AnimatedSwitcher(
                    duration: motion(context, 220),
                    child: Column(
                      key: ValueKey('$heading:$body'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.lightbulb_outline_rounded,
                              size: 16,
                              color: colors.tertiary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                heading,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                            Text(
                              nextLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoftReveal extends StatelessWidget {
  const _SoftReveal({required this.delayMs, required this.child});

  final int delayMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (_, value, content) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: content,
        ),
      ),
      child: child,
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
        if (_checked != null) ...[
          const SizedBox(height: 10),
          Text(verifyNumber(_checked!) != null
              ? l.text('Number matches the directory.', 'नंबर सूची में है।',
                  'Number list mein hai.')
              : l.text(
                  'Number is absent from this directory.',
                  'नंबर इस सूची में नहीं है।',
                  'Number is list mein nahi hai.')),
        ],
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
                if (context.mounted) {
                  showSafetyError(context);
                }
              } on MissingPluginException {
                if (context.mounted) {
                  showSafetyError(context);
                }
              }
            },
          ),
      ],
    );
  }
}
