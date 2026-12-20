import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/app_settings.dart';
import 'complaint_draft.dart';
import 'safety_tools.dart';
import 'shield_overlay_service.dart';

class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key, this.initialDetails = ''});

  final String initialDetails;

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  late final _details = TextEditingController(
      text: redactComplaintSecrets(widget.initialDetails));
  final _when = TextEditingController();
  final _payment = TextEditingController();
  final _native = ShieldOverlayService();
  ComplaintCategory? _manualCategory;
  bool _listening = false;
  bool _copying = false;
  int _voiceTurn = 0;

  @override
  void dispose() {
    _voiceTurn++;
    if (_listening) {
      _native.stopGuideSpeech().catchError((Object _) {});
      _native.cancelListening().catchError((Object _) {});
    }
    _details.dispose();
    _when.dispose();
    _payment.dispose();
    super.dispose();
  }

  Future<void> _record(
      {TextEditingController? field, String? prompt, int limit = 5500}) async {
    final target = field ?? _details;
    final l = AppSettings.instance.activeLanguage;
    final turn = ++_voiceTurn;
    setState(() => _listening = true);
    try {
      await _native
          .speakGuide(prompt ??
              l.text(
                'Describe what happened. Leave out passwords, codes and PINs.',
                'बताइए क्या हुआ। पासवर्ड, कोड और पिन न बताएं।',
                'Batayein kya hua. Password, code aur PIN na batayein.',
              ))
          .timeout(const Duration(seconds: 10), onTimeout: () async {
        await _native.stopGuideSpeech();
        return false;
      });
      if (!mounted || turn != _voiceTurn) return;
      final text = await _native.listenOnce();
      if (!mounted || turn != _voiceTurn || text == null || text.trim().isEmpty)
        return;
      final before = target.text.trim();
      final updated = [
        if (before.isNotEmpty) before,
        redactComplaintSecrets(text.trim())
      ].join(' ');
      target.text =
          updated.length > limit ? updated.substring(0, limit) : updated;
    } on PlatformException {
      if (mounted && turn == _voiceTurn) showSafetyError(context);
    } on MissingPluginException {
      if (mounted && turn == _voiceTurn) showSafetyError(context);
    } finally {
      if (mounted && turn == _voiceTurn) setState(() => _listening = false);
    }
  }

  Future<void> _cancelVoice() async {
    _voiceTurn++;
    setState(() => _listening = false);
    await _native.stopGuideSpeech();
    await _native.cancelListening();
  }

  Future<void> _action(Future<void> Function() perform) async {
    try {
      await perform();
    } on PlatformException {
      if (mounted) showSafetyError(context);
    } on MissingPluginException {
      if (mounted) showSafetyError(context);
    }
  }

  Future<void> _copy(ComplaintDraft draft) async {
    final l = AppSettings.instance.activeLanguage;
    if (_copying) return;
    setState(() => _copying = true);
    try {
      final agreed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
                title: Text(l.text(
                    'Copy reviewed draft?',
                    'जाँचा हुआ ड्राफ़्ट कॉपी करें?',
                    'Review kiya draft copy karein?')),
                content: Text(l.text(
                  'This puts your draft on the device clipboard so you can paste it on the official portal. Check it for information you did not intend to share.',
                  'ड्राफ़्ट फ़ोन के क्लिपबोर्ड में जाएगा, ताकि आप उसे सरकारी पोर्टल पर पेस्ट कर सकें। अनचाही निजी जानकारी पहले हटा दें।',
                  'Draft phone ke clipboard mein jayega, taaki aap official portal par paste kar sakein. Pehle anchaahi private jaankari hata dein.',
                )),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: Text(l.text('Cancel', 'रद्द करें', 'Cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: Text(l.text('Copy draft', 'ड्राफ़्ट कॉपी करें',
                          'Draft copy karein'))),
                ],
              ));
      if (agreed != true || !mounted) return;
      await _native.copyComplaint(draft.reviewText(l));
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l.text(
          'Draft copied. Paste it into Incident details on the portal.',
          'ड्राफ़्ट कॉपी हुआ। पोर्टल पर घटना विवरण में पेस्ट करें।',
          'Draft copy ho gaya. Portal par Incident details mein paste karein.',
        ))));
    } on PlatformException {
      if (mounted) showSafetyError(context);
    } on MissingPluginException {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    final category = _manualCategory ?? suggestComplaintCategory(_details.text);
    final draft = ComplaintDraft(
        category: category,
        details: _details.text,
        when: _when.text,
        payment: _payment.text);
    return SafetyPage(
      title: l.text('Prepare a cybercrime complaint', 'साइबर शिकायत तैयार करें',
          'Cyber complaint taiyar karein'),
      icon: Icons.description_outlined,
      children: [
        Text(l.text(
          'Speak or type what happened. Suraksha suggests a portal category and keeps your draft in this screen until you leave.',
          'बताएं या लिखें कि क्या हुआ। सुरक्षा पोर्टल की श्रेणी सुझाती है। स्क्रीन छोड़ने पर ड्राफ़्ट मिट जाता है।',
          'Bolein ya likhein kya hua. Suraksha portal category suggest karti hai. Screen chhodne par draft mit jaata hai.',
        )),
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: () => _listening ? _action(_cancelVoice) : _record(),
            icon:
                Icon(_listening ? Icons.stop_rounded : Icons.mic_none_rounded),
            label: Text(_listening
                ? l.text('Stop voice input', 'आवाज़ बंद करें',
                    'Voice input band karein')
                : l.text(
                    'Describe by voice', 'बोलकर बताएं', 'Bolkar batayein'))),
        const SizedBox(height: 12),
        TextField(
            controller: _details,
            minLines: 4,
            maxLines: 8,
            maxLength: 5500,
            enableSuggestions: false,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: l.text('What happened?', 'क्या हुआ?', 'Kya hua?'))),
        TextField(
            controller: _when,
            maxLength: 150,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                suffixIcon: IconButton(
                  tooltip: l.text('Say the date and time', 'तारीख और समय बोलें',
                      'Date aur time bolein'),
                  onPressed: () => _listening
                      ? _action(_cancelVoice)
                      : _record(
                          field: _when,
                          limit: 150,
                          prompt: l.text('When did it happen?', 'यह कब हुआ?',
                              'Yeh kab hua?')),
                  icon: Icon(
                      _listening ? Icons.stop_rounded : Icons.mic_none_rounded),
                ),
                labelText: l.text(
                    'Incident date and time, if known',
                    'घटना की तारीख और समय, यदि पता हो',
                    'Ghatna ki date aur time, agar pata ho'))),
        if (category == ComplaintCategory.financial)
          TextField(
              controller: _payment,
              maxLength: 450,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                  suffixIcon: IconButton(
                    tooltip: l.text(
                        'Say payment details',
                        'भुगतान की जानकारी बोलें',
                        'Payment ki jaankari bolein'),
                    onPressed: () => _listening
                        ? _action(_cancelVoice)
                        : _record(
                            field: _payment,
                            limit: 450,
                            prompt: l.text(
                                'Tell me the amount and bank, if known. Leave out OTPs or PINs.',
                                'राशि और बैंक का नाम बताएं, अगर पता हो। OTP या PIN न बोलें।',
                                'Amount aur bank bataiye, agar pata ho. OTP ya PIN na bolein.')),
                    icon: Icon(_listening
                        ? Icons.stop_rounded
                        : Icons.mic_none_rounded),
                  ),
                  labelText: l.text(
                      'Amount, bank or transaction reference, if known',
                      'राशि, बैंक या लेन-देन नंबर, यदि पता हो',
                      'Amount, bank ya transaction reference, agar pata ho'))),
        const SizedBox(height: 12),
        DropdownButtonFormField<ComplaintCategory>(
          key: ValueKey(category),
          initialValue: category,
          isExpanded: true,
          decoration: InputDecoration(
              labelText: l.text(
                  'Suggested category (editable)',
                  'सुझाई श्रेणी (बदल सकते हैं)',
                  'Suggested category (badal sakte hain)')),
          items: [
            for (final value in ComplaintCategory.values)
              DropdownMenuItem(value: value, child: Text(value.label(l)))
          ],
          onChanged: (value) => setState(() => _manualCategory = value),
        ),
        if (_details.text.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(l.text('Review draft', 'ड्राफ़्ट जाँचें', 'Draft review karein'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(draft.reviewText(l)))),
          if (_details.text.trim().length < 200)
            Text(l.text(
                'The portal asks for at least 200 characters of incident details.',
                'पोर्टल घटना विवरण में कम से कम 200 अक्षर माँगता है।',
                'Portal incident details mein kam se kam 200 akshar maangta hai.')),
          OutlinedButton.icon(
              onPressed: _copying ? null : () => _copy(draft),
              icon: const Icon(Icons.copy_outlined),
              label: Text(l.text('Copy reviewed draft',
                  'जाँचा ड्राफ़्ट कॉपी करें', 'Reviewed draft copy karein'))),
        ],
        const SizedBox(height: 14),
        Text(l.text(
            'The portal opens in your browser. Complete OTP and CAPTCHA there, paste the incident details, and review before submitting.',
            'पोर्टल ब्राउज़र में खुलेगा। OTP और CAPTCHA वहीं पूरा करें, घटना का विवरण पेस्ट करें और जमा करने से पहले जाँचें।',
            'Portal browser mein khulega. OTP aur CAPTCHA wahin poora karein, incident details paste karein aur submit karne se pehle check karein.')),
        const SizedBox(height: 10),
        FilledButton.icon(
            onPressed: () => _action(_native.openReport),
            icon: const Icon(Icons.open_in_new),
            label: Text(l.text('Continue on cybercrime.gov.in',
                'cybercrime.gov.in पर जाएँ', 'cybercrime.gov.in par jaayein'))),
        TextButton.icon(
            onPressed: () => _action(_native.dial1930),
            icon: const Icon(Icons.call),
            label: Text(l.text(
                'Call 1930 for financial fraud',
                'पैसों की धोखाधड़ी के लिए 1930 पर कॉल करें',
                'Paise ki dhokhadhadi ke liye 1930 par call karein'))),
      ],
    );
  }
}
