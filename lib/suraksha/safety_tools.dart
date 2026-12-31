import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../settings/app_language.dart';
import '../settings/app_settings.dart';
import 'check_call.dart';
import 'complaint_screen.dart';
import 'family.dart';
import 'rehearsal.dart';
import 'rehearsal_copy.dart';
import 'safety_copy.dart';
import 'shield_overlay_service.dart';
import 'shield_state.dart';
import 'sos.dart';

AppLanguage get _lang => AppSettings.instance.activeLanguage;
final _native = ShieldOverlayService();

Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

void showSafetyError(BuildContext context) {
  final l = _lang;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(l.text(
        'This action is unavailable on this phone.',
        'इस फ़ोन पर यह सुविधा उपलब्ध नहीं है।',
        'Is phone par yeh feature available nahi hai.')),
  ));
}

Future<void> _runNative(
    BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on PlatformException {
    if (context.mounted) showSafetyError(context);
  } on MissingPluginException {
    if (context.mounted) showSafetyError(context);
  }
}

class SafetyPage extends StatelessWidget {
  const SafetyPage(
      {super.key,
      required this.title,
      required this.icon,
      required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    child: Icon(icon, size: 30),
                  ),
                ),
                const SizedBox(height: 18),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SafetyTile extends StatelessWidget {
  const SafetyTile(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      required this.onTap,
      this.urgent = false});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        color: urgent ? colors.errorContainer.withValues(alpha: .32) : colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: urgent
                ? colors.error.withValues(alpha: .35)
                : colors.outlineVariant,
          ),
        ),
        child: ListTile(
          minTileHeight: 72,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: urgent ? colors.errorContainer : colors.secondaryContainer,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              size: 22,
              color: urgent
                  ? colors.onErrorContainer
                  : colors.onSecondaryContainer,
            ),
          ),
          title: Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          subtitle: subtitle == null ? null : Text(subtitle!),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: colors.onSurfaceVariant,
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

class ShieldEmblem extends StatelessWidget {
  const ShieldEmblem({super.key, required this.level});
  final ShieldLevel level;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = switch (level) {
      ShieldLevel.green => colors.primary,
      ShieldLevel.yellow => colors.tertiary,
      ShieldLevel.red => colors.error,
    };
    return ExcludeSemantics(
      child: Container(
        width: 108,
        height: 108,
        decoration:
            BoxDecoration(color: colors.surface, shape: BoxShape.circle),
        child: Stack(alignment: Alignment.center, children: [
          Icon(Icons.shield_rounded, size: 77, color: color),
          Transform.translate(
            offset: const Offset(0, -2),
            child: Icon(
                switch (level) {
                  ShieldLevel.green => Icons.sentiment_satisfied_rounded,
                  ShieldLevel.yellow => Icons.priority_high_rounded,
                  ShieldLevel.red => Icons.report_rounded,
                },
                color: colors.surface,
                size: 34),
          ),
        ]),
      ),
    );
  }
}

class LiveRiskCard extends StatelessWidget {
  const LiveRiskCard({super.key, required this.level, required this.reasons});

  final ShieldLevel level;
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    final headline = safetyHeadline(l, level);
    final action = safetyAction(l, level);
    final translated =
        reasons.map((id) => reasonFor(l, id)).whereType<String>().toList();
    final colors = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: motion(context, 220),
      child: Semantics(
        liveRegion: true,
        key: ValueKey((level, translated.join('|'))),
        child: Card(
          color: level == ShieldLevel.red
              ? colors.errorContainer
              : colors.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(headline, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final reason in translated)
                Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('• $reason')),
              Text(action, style: Theme.of(context).textTheme.bodyLarge),
              TextButton.icon(
                onPressed: () => _runNative(
                    context,
                    () => _native.speak(
                          [headline, ...translated, action].join('. '),
                          locale: l.voiceLocale,
                        )),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(l.text('Read aloud', 'सुनें', 'Sunein')),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class CallCheckScreen extends StatefulWidget {
  const CallCheckScreen({super.key});

  @override
  State<CallCheckScreen> createState() => _CallCheckScreenState();
}

class _CallCheckScreenState extends State<CallCheckScreen> {
  final _input = TextEditingController();
  bool _listening = false;
  CallCheckResult? _result;

  Future<void> _listen() async {
    setState(() => _listening = true);
    try {
      final transcript = await _native.listenOnce();
      if (transcript != null && transcript.trim().isNotEmpty && mounted) {
        setState(() => _result = scoreCallTranscript(transcript));
      }
    } on PlatformException {
      if (mounted) showSafetyError(context);
    } on MissingPluginException {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    if (_listening)
      unawaited(_native.cancelListening().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    final result = _result;
    return SafetyPage(
      title: l.text('Check this call', 'कॉल की जाँच करें', 'Call check karein'),
      icon: Icons.mic_none_rounded,
      children: [
        Text(l.text(
            'Describe the request in your own words. This checks for warning signs in your description. It has no access to WhatsApp or other caller audio.',
            'माँग अपने शब्दों में बताएँ। ढाल आपके बताए शब्दों में खतरे के संकेत देखती है। इसे WhatsApp या किसी कॉल का ऑडियो नहीं मिलता।',
            'Maang apne shabdon mein batayein. Shield aapki baat mein warning signs dekhti hai. Use WhatsApp ya kisi call ka audio nahi milta.')),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
          onPressed: _listening
              ? () => _runNative(context, _native.cancelListening)
              : _listen,
          icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
          label: Text(_listening
              ? l.text('Stop microphone', 'माइक बंद करें', 'Mic band karein')
              : l.text('Speak offline', 'ऑफ़लाइन बोलें', 'Offline bolein')),
        ),
        if (_listening)
          Semantics(
              liveRegion: true,
              child:
                  Text(l.text('Listening…', 'सुन रहे हैं…', 'Sun rahe hain…'))),
        const SizedBox(height: 20),
        TextField(
          controller: _input,
          maxLines: 3,
          enableSuggestions: false,
          autocorrect: false,
          decoration: InputDecoration(
              labelText: l.text(
                  'Or type what they asked for',
                  'या लिखें कि उन्होंने क्या माँगा',
                  'Ya likhein unhone kya maanga')),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: _listening
                ? null
                : () {
                    final value = _input.text.trim();
                    if (value.isEmpty) return;
                    _input.clear();
                    setState(() => _result = scoreCallTranscript(value));
                  },
            child: Text(
                l.text('Check words', 'शब्द जाँचें', 'Shabd check karein'))),
        if (result != null) ...[
          const SizedBox(height: 16),
          LiveRiskCard(level: result.level, reasons: result.matchedIds),
        ],
      ],
    );
  }
}

class NotificationPermissionScreen extends StatelessWidget {
  const NotificationPermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    return SafetyPage(
      title: l.text(
          'Notification guard', 'नोटिफिकेशन सुरक्षा', 'Notification suraksha'),
      icon: Icons.notifications_active_outlined,
      children: [
        Text(l.text(
            'Android has a separate permission for reading notifications. Suraksha checks notification text on your phone and shows the warning signs it finds.',
            'Android में नोटिफिकेशन पढ़ने की अलग अनुमति है। सुरक्षा आपके फ़ोन पर संदेश जाँचती है और मिले संकेत दिखाती है।',
            'Android mein notifications padhne ki alag permission hai. Suraksha phone par text check karti hai aur mile sanket dikhati hai.')),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              _runNative(context, _native.openNotificationSettings),
          child: Text(l.text('Open Android settings', 'Android सेटिंग खोलें',
              'Android settings kholein')),
        ),
        TextButton.icon(
          onPressed: () => _runNative(context, _native.requestAlertPermission),
          icon: const Icon(Icons.notifications_outlined),
          label: Text(l.text(
              'Allow warning notifications',
              'चेतावनी नोटिफिकेशन की अनुमति दें',
              'Warning notifications ki permission dein')),
        ),
      ],
    );
  }
}

const _familyPhone = 'suraksha_family_phone';
const _familyCode = 'suraksha_family_code';

class FamilySafetyScreen extends StatefulWidget {
  const FamilySafetyScreen({super.key});

  @override
  State<FamilySafetyScreen> createState() => _FamilySafetyScreenState();
}

class _FamilySafetyScreenState extends State<FamilySafetyScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _phone.text = prefs.getString(_familyPhone) ?? '';
    _code.text = prefs.getString(_familyCode) ?? '';
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    return SafetyPage(
      title:
          l.text('Family safety', 'परिवार की सुरक्षा', 'Parivar ki suraksha'),
      icon: Icons.group_outlined,
      children: [
        Text(l.text(
            'Agree on a word in person. If a caller claims to be family, ask for that word before sending money.',
            'मिलकर एक गुप्त शब्द तय करें। परिवार का नाम लेकर कोई पैसे माँगे तो पहले वही शब्द पूछें।',
            'Milkar ek code word tay karein. Koi parivar ka naam lekar paise maange to pehle woh shabd poochhein.')),
        const SizedBox(height: 18),
        if (_loading)
          const LinearProgressIndicator()
        else
          Form(
              key: _form,
              child: Column(children: [
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                      labelText: l.text('Trusted phone number',
                          'भरोसेमंद फ़ोन नंबर', 'Bharosemand phone number')),
                  validator: (v) => RegExp(r'^\+?[0-9]{10,15}$')
                          .hasMatch((v ?? '').replaceAll(' ', ''))
                      ? null
                      : l.text('Enter a valid phone number.',
                          'सही फ़ोन नंबर लिखें।', 'Sahi phone number likhein.'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                      labelText: l.text('Family code word',
                          'परिवार का गुप्त शब्द', 'Parivar ka code word')),
                  validator: (v) => (v ?? '').trim().isNotEmpty
                      ? null
                      : l.text('Choose a code word.', 'गुप्त शब्द लिखें।',
                          'Code word likhein.'),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(60)),
                  onPressed: () async {
                    if (!_form.currentState!.validate()) return;
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString(
                        _familyPhone, _phone.text.replaceAll(' ', ''));
                    await prefs.setString(_familyCode, _code.text.trim());
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(l.text(
                            'Saved on this phone.',
                            'इस फ़ोन पर सेव किया गया।',
                            'Is phone par save ho gaya.')),
                      ));
                    }
                  },
                  child: Text(l.text(
                      'Save family contact',
                      'परिवार का नंबर सेव करें',
                      'Parivar ka number save karein')),
                ),
              ])),
      ],
    );
  }
}

class SafetySosScreen extends StatefulWidget {
  const SafetySosScreen({super.key});

  @override
  State<SafetySosScreen> createState() => _SafetySosScreenState();
}

class _SafetySosScreenState extends State<SafetySosScreen> {
  SosChecklist? _checklist;

  void _start() {
    if (_checklist != null) return;
    setState(() => _checklist = SosChecklist(
            packet: IncidentPacket(
          at: DateTime.now(),
          hindiSummary: _lang.text('I may have received a scam request.',
              'मुझे धोखे का शक है।', 'Mujhe dhokhe ka shak hai.'),
        )));
  }

  Future<void> _alertFamily() async {
    final l = _lang;
    final prefs = await SharedPreferences.getInstance();
    final number = prefs.getString(_familyPhone);
    if (!mounted) return;
    if (number == null) {
      await Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => const FamilySafetyScreen()));
      return;
    }
    final message = l.text(
      'I think I may be dealing with a scam. Please call me and help me report it on 1930.',
      'मुझे धोखे का शक है। कृपया मुझे कॉल करें और 1930 पर रिपोर्ट करने में मदद करें।',
      'Mujhe dhokhe ka shak hai. Kripya mujhe call karein aur 1930 par report karne mein madad karein.',
    );
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(l.text('Review family message', 'परिवार का संदेश देखें',
            'Parivar ka message dekhein')),
        content: Text('$number\n\n$message'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(l.text('Cancel', 'रद्द करें', 'Cancel karein'))),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(l.text('Open SMS', 'SMS खोलें', 'SMS kholein'))),
        ],
      ),
    );
    if (proceed == true && mounted)
      await _runNative(
          context, () => _native.composeFamilyMessage(number, message));
  }

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    final checklist = _checklist;
    final step = checklist?.currentStep;
    return SafetyPage(
      title: l.text('SOS help', 'SOS मदद', 'SOS madad'),
      icon: Icons.sos_rounded,
      children: [
        Text(l.text(
            'If money has left your account, call 1930 promptly.',
            'पैसे कट गए हों तो तुरंत 1930 पर कॉल करें।',
            'Paise kat gaye hon to jaldi 1930 par call karein.')),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => _runNative(context, _native.dial1930),
            icon: const Icon(Icons.call_rounded),
            label: Text(l.text(
                'Call 1930', '1930 पर कॉल करें', '1930 par call karein'))),
        const SizedBox(height: 20),
        if (checklist == null)
          _HoldSos(onStart: _start)
        else ...[
          LinearProgressIndicator(value: checklist.progress),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: motion(context, 200),
            child: Column(
                key: ValueKey(step),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_sosText(l, step!),
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  if (step == SosStep.alertFamily)
                    OutlinedButton(
                        onPressed: _alertFamily,
                        child: Text(l.text('Review family message',
                            'संदेश देखें', 'Message dekhein'))),
                  if (step == SosStep.fileReport)
                    OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => const ComplaintScreen()),
                            ),
                        child: Text(l.text('Prepare complaint',
                            'शिकायत तैयार करें', 'Complaint taiyar karein'))),
                  if (!checklist.isDone)
                    FilledButton(
                        onPressed: () =>
                            setState(() => checklist.complete(step)),
                        child: Text(
                            l.text('Next step', 'अगला कदम', 'Agla kadam'))),
                  const SizedBox(height: 12),
                  TextButton(
                      onPressed: () => setState(() => _checklist = null),
                      child: Text(l.text(
                          'Clear checklist', 'सूची मिटाएँ', 'List mita dein'))),
                ]),
          ),
        ],
      ],
    );
  }

  String _sosText(AppLanguage l, SosStep step) => switch (step) {
        SosStep.stopPayments => l.text(
            'Stop further payments and end contact.',
            'और पैसे न भेजें और बात बंद करें।',
            'Aur paise na bhejein aur baat band karein.'),
        SosStep.call1930 => l.text(
            'Dial 1930 using the call button above.',
            'ऊपर दिए बटन से 1930 मिलाएँ।',
            'Upar diye button se 1930 dial karein.'),
        SosStep.alertFamily => l.text(
            'Ask a trusted family member for help.',
            'भरोसेमंद परिवार वाले से मदद लें।',
            'Bharosemand parivar wale se madad lein.'),
        SosStep.callBank => l.text(
            'Use your bank’s official number to stop further transactions.',
            'बैंक के असली नंबर पर कॉल करके लेन-देन रोकें।',
            'Bank ke asli number par call karke transactions rokein.'),
        SosStep.preserveEvidence => l.text(
            'Keep screenshots, messages and payment receipts.',
            'स्क्रीनशॉट, संदेश और भुगतान रसीदें संभालें।',
            'Screenshots, messages aur payment receipts sambhalein.'),
        SosStep.fileReport => l.text(
            'Open cybercrime.gov.in and submit the report yourself.',
            'cybercrime.gov.in खोलकर खुद रिपोर्ट जमा करें।',
            'cybercrime.gov.in kholkar khud report jama karein.'),
        SosStep.saveComplaintNumber => l.text(
            'Keep the complaint number from the reporting site.',
            'रिपोर्ट की वेबसाइट से मिला शिकायत नंबर संभालें।',
            'Reporting site se mila complaint number sambhalein.'),
        SosStep.done =>
          l.text('Checklist complete.', 'सूची पूरी हुई।', 'List poori hui.'),
      };
}

class _HoldSos extends StatefulWidget {
  const _HoldSos({required this.onStart});
  final VoidCallback onStart;

  @override
  State<_HoldSos> createState() => _HoldSosState();
}

class _HoldSosState extends State<_HoldSos>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 850))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onStart();
    });

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final l = _lang;
    final start = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: Text(l.text('Start the SOS checklist?',
                  'SOS सूची शुरू करें?', 'SOS list shuru karein?')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child:
                        Text(l.text('Cancel', 'रद्द करें', 'Cancel karein'))),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text(l.text('Start', 'शुरू करें', 'Shuru karein'))),
              ],
            ));
    if (start == true && mounted) widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final label = l.text(
        'Hold to start SOS checklist',
        'SOS सूची शुरू करने के लिए दबाएँ रखें',
        'SOS list shuru karne ke liye dabaaye rakhein');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Listener(
        onPointerDown: (_) {
          if (mounted) _progress.forward(from: 0);
        },
        onPointerUp: (_) {
          if (mounted) _progress.reset();
        },
        onPointerCancel: (_) {
          if (mounted) _progress.reset();
        },
        child: FilledButton(
            onPressed: _confirm,
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
            child: Text(label, textAlign: TextAlign.center)),
      ),
      if (!reduced)
        AnimatedBuilder(
            animation: _progress,
            builder: (_, __) =>
                LinearProgressIndicator(value: _progress.value)),
    ]);
  }
}

class SafetyRehearsalScreen extends StatefulWidget {
  const SafetyRehearsalScreen({super.key});

  @override
  State<SafetyRehearsalScreen> createState() => _SafetyRehearsalScreenState();
}

class _SafetyRehearsalScreenState extends State<SafetyRehearsalScreen> {
  final _session = RehearsalSession();
  RehearsalScenario? _answered;
  int? _choice;

  @override
  Widget build(BuildContext context) {
    final l = _lang;
    final scenario = _answered ?? _session.current;
    final copy = scenario == null ? null : rehearsalCopy(l, scenario);
    final safe = _choice == null ? null : scenario?.choices[_choice!].isSafe;
    return SafetyPage(
      title: l.text('Scam rehearsal', 'धोखा पहचान अभ्यास',
          'Dhokha pehchanne ki practice'),
      icon: Icons.school_outlined,
      children: [
        if (copy == null)
          Text(
              l.text(
                  'You spotted ${_session.correct} of ${_session.total} scams.',
                  'आपने ${_session.total} में से ${_session.correct} धोखे पहचाने।',
                  'Aapne ${_session.total} mein se ${_session.correct} dhokhe pehchane.'),
              style: Theme.of(context).textTheme.headlineSmall)
        else ...[
          Text(copy.title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          Text(copy.line, style: Theme.of(context).textTheme.bodyLarge),
          TextButton.icon(
            onPressed: () => _runNative(
                context, () => _native.speak(copy.line, locale: l.voiceLocale)),
            icon: const Icon(Icons.volume_up_rounded),
            label:
                Text(l.text('Hear example', 'उदाहरण सुनें', 'Example sunein')),
          ),
          for (var i = 0; i < copy.choices.length; i++)
            SafetyTile(
                icon: safe == null || _choice != i
                    ? Icons.radio_button_unchecked
                    : safe
                        ? Icons.check_circle_outline
                        : Icons.error_outline,
                title: copy.choices[i],
                onTap: () {
                  if (_choice != null) return;
                  setState(() {
                    _answered = scenario;
                    _choice = i;
                    _session.answer(i);
                  });
                  unawaited(_runNative(context,
                      () => _native.speak(copy.rule, locale: l.voiceLocale)));
                }),
          AnimatedSwitcher(
            duration: motion(context, 200),
            child: safe == null
                ? const SizedBox.shrink()
                : Column(
                    key: ValueKey(safe),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                          safe
                              ? l.text('Safer choice', 'सुरक्षित चुनाव',
                                  'Surakshit chunaav')
                              : l.text(
                                  'This could put you at risk',
                                  'इससे खतरा हो सकता है',
                                  'Isse khatra ho sakta hai'),
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(copy.rule),
                      const SizedBox(height: 14),
                      FilledButton(
                          onPressed: () => setState(() {
                                _answered = null;
                                _choice = null;
                              }),
                          child: Text(
                              l.text('Continue', 'आगे बढ़ें', 'Aage badhein'))),
                    ],
                  ),
          ),
        ],
      ],
    );
  }
}
