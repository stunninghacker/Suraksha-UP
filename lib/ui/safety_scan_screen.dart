import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../analysis/qr_intel.dart';
import '../analysis/scan_pipeline.dart';
import '../models/verdict.dart';
import '../ocr/ocr_service.dart';
import '../settings/app_settings.dart';
import '../share/share_handler.dart';
import '../suraksha/safety_tools.dart';
import '../suraksha/shield_state.dart';

class SafetyScanScreen extends StatefulWidget {
  const SafetyScanScreen({
    super.key,
    required this.onShare,
    this.screenshotTrigger,
  });
  final VoidCallback onShare;
  final ValueListenable<int>? screenshotTrigger;

  @override
  State<SafetyScanScreen> createState() => _SafetyScanScreenState();
}

class _SafetyScanScreenState extends State<SafetyScanScreen> {
  final _input = TextEditingController();
  final _share = ShareHandler();
  final _picker = ImagePicker();
  ({
    ShieldLevel level,
    List<String> reasons,
    bool payment,
    String explanation,
    bool llmUsed,
  })? _result;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    widget.screenshotTrigger?.addListener(_onScreenshotTriggered);
    _share.listen(_receive);
    unawaited(_share.initialShare().then((share) {
      if (share != null) _receive(share);
    }));
  }

  void _onScreenshotTriggered() {
    if (mounted && !_reading) {
      unawaited(_image(ImageSource.gallery));
    }
  }

  void _receive(IncomingShare share) {
    if (!mounted) return;
    _input.text = share.text;
    setState(() => _result = null);
    widget.onShare();
  }

  @override
  void dispose() {
    widget.screenshotTrigger?.removeListener(_onScreenshotTriggered);
    _share.dispose();
    _input.dispose();
    super.dispose();
  }

  Future<void> _check(String text, {bool qr = false}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    setState(() => _reading = true);
    try {
      final report = qr || clean.toLowerCase().startsWith('upi://pay')
          ? analyzeQr(clean)
          : null;
      final payment = report?.kind == QrKind.upiPayment;
      final floor = payment || report?.urlReport?.risk == 'high'
          ? Verdict.dangerous
          : report?.urlReport?.risk == 'medium'
              ? Verdict.suspicious
              : null;
      final result = await ScanPipeline.instance.analyze(
        clean,
        source: qr ? 'qr' : 'text',
        verdictFloor: floor,
      );
      if (!mounted) return;
      final level = switch (result.verdict) {
        Verdict.dangerous => ShieldLevel.red,
        Verdict.suspicious => ShieldLevel.yellow,
        Verdict.safe => ShieldLevel.green,
      };
      _input.clear();
      setState(() => _result = (
            level: level,
            reasons: result.signals.map((s) => s.id).toSet().toList(),
            payment: payment,
            explanation: result.explanation,
            llmUsed: result.llmUsed,
          ));
    } catch (_) {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _image(ImageSource source) async {
    setState(() => _reading = true);
    try {
      final photo = await _picker.pickImage(source: source);
      if (photo == null) return;
      final read = await OcrService.instance.recognizeFile(File(photo.path));
      if (!mounted) return;
      if (read.text.trim().isEmpty) {
        final l = AppSettings.instance.activeLanguage;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l.text(
          'No readable text found. Try sharing or typing the message.',
          'पढ़ने लायक टेक्स्ट नहीं मिला। संदेश शेयर करें या लिखें।',
          'Padhne layak text nahi mila. Message share karein ya likhein.',
        ))));
      } else {
        await _check(read.text);
      }
    } catch (_) {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    final result = _result;
    return SafetyPage(
      title: l.text('Check a message or QR', 'संदेश या QR जाँचें',
          'Message ya QR check karein'),
      icon: Icons.document_scanner_outlined,
      children: [
        Text(l.text(
            'Check for warning signs on this phone. Payment recipients and websites still need independent verification.',
            'इस फ़ोन पर खतरे के संकेत जाँचें। भुगतान पाने वाले और वेबसाइट की अलग से पुष्टि करें।',
            'Is phone par warning signs check karein. Payment paane wale aur website ki alag se pushti karein.')),
        const SizedBox(height: 18),
        TextField(
          controller: _input,
          maxLines: 3,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
              labelText: l.text(
                  'Message or link', 'संदेश या लिंक', 'Message ya link')),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ActionChip(
              avatar: const Icon(Icons.warning_amber_rounded, size: 16),
              label: Text(l.text(
                'Try Hindi scam',
                'हिंदी धोखा जांचें',
                'Hindi scam try karein',
              )),
              onPressed: _reading
                  ? null
                  : () => unawaited(_check(
                        'आपका खाता आज बंद हो जाएगा। तुरंत अपना ओटीपी बताएं।',
                      )),
            ),
            ActionChip(
              avatar: const Icon(Icons.qr_code_2_rounded, size: 16),
              label: Text(l.text(
                'Try refund QR',
                'रिफंड QR जांचें',
                'Refund QR try karein',
              )),
              onPressed: _reading
                  ? null
                  : () => unawaited(_check(
                        'upi://pay?pa=cashback-claim@ybl&pn=RefundDesk&am=4999',
                        qr: true,
                      )),
            ),
            ActionChip(
              avatar: const Icon(Icons.check_circle_outline_rounded, size: 16),
              label: Text(l.text(
                'Try safe OTP',
                'सही OTP जांचें',
                'Sahi OTP try karein',
              )),
              onPressed: _reading
                  ? null
                  : () => unawaited(_check(
                        'Your OTP is 482913. Valid for 10 minutes. Do not share it.',
                      )),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _reading ? null : () => unawaited(_check(_input.text)),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
            child: Text(
                l.text('Check text', 'टेक्स्ट जाँचें', 'Text check karein'))),
        if (result != null) ...[
          const SizedBox(height: 16),
          if (result.payment)
            Text(l.text(
                'This QR asks you to pay. Scanning a payment QR cannot receive a refund.',
                'यह QR आपसे भुगतान माँगता है। भुगतान QR से रिफंड नहीं मिलता।',
                'Yeh QR aapse payment maangta hai. Payment QR se refund nahi milta.')),
          LiveRiskCard(level: result.level, reasons: result.reasons),
          if (result.explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              result.explanation,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              result.llmUsed
                  ? l.text(
                      'Explained by on-device Gemma model (offline)',
                      'फ़ोन के Gemma मॉडल द्वारा समझाया गया (ऑफ़लाइन)',
                      'Phone ke Gemma model dwara samjhaya gaya (offline)',
                    )
                  : l.text(
                      'Explained by offline rule engine',
                      'ऑफ़लाइन नियम इंजन द्वारा समझाया गया',
                      'Offline rule engine dwara samjhaya gaya',
                    ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
        const SizedBox(height: 16),
        SafetyTile(
          icon: Icons.qr_code_scanner_rounded,
          title: l.text('Scan QR with camera', 'कैमरे से QR पढ़ें',
              'Camera se QR scan karein'),
          onTap: () async {
            final code = await Navigator.push<String>(
                context, MaterialPageRoute(builder: (_) => const _QrCamera()));
            if (code != null && mounted) unawaited(_check(code, qr: true));
          },
        ),
        if (_reading) const LinearProgressIndicator(),
        SafetyTile(
          icon: Icons.image_outlined,
          title: l.text(
              'Read a screenshot', 'स्क्रीनशॉट पढ़ें', 'Screenshot padhein'),
          subtitle: l.text('Works with Roman-script text',
              'रोमन लिपि के टेक्स्ट के लिए', 'Roman script ke text ke liye'),
          onTap: () {
            if (!_reading) unawaited(_image(ImageSource.gallery));
          },
        ),
      ],
    );
  }
}

class _QrCamera extends StatefulWidget {
  const _QrCamera();

  @override
  State<_QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<_QrCamera> {
  bool _received = false;

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.instance.activeLanguage;
    return Scaffold(
      appBar: AppBar(
          title: Text(l.text('Scan a QR', 'QR पढ़ें', 'QR scan karein'))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
              child: MobileScanner(
            onDetect: (capture) {
              if (_received) return;
              final value = capture.barcodes
                  .map((b) => b.rawValue)
                  .whereType<String>()
                  .where((v) => v.trim().isNotEmpty)
                  .firstOrNull;
              if (value == null) return;
              _received = true;
              Navigator.pop(context, value);
            },
            errorBuilder: (context, error) => Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.no_photography_outlined, size: 48),
                const SizedBox(height: 12),
                Text(
                    l.text(
                        'Camera unavailable. Check camera permission in Android settings.',
                        'कैमरा उपलब्ध नहीं है। Android सेटिंग में अनुमति देखें।',
                        'Camera available nahi hai. Android settings mein camera permission dekhein.'),
                    textAlign: TextAlign.center),
              ]),
            )),
          )),
          Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.text(
                'Place the QR in the camera view.',
                'QR को कैमरे के सामने रखें।',
                'QR ko camera ke saamne rakhein.',
              ))),
        ]),
      ),
    );
  }
}
