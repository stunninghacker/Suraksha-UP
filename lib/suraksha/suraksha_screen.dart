/// Suraksha UP home screen — the demoable end-to-end slice.
///
/// Deep-green header with saffron rule, shield status, big Hindi
/// buttons: start shield, rehearsal, official contacts, model picker.
/// Government-service look, not a SaaS dashboard.
library;

import 'package:flutter/material.dart';

import 'contact_verifier.dart';
import 'model_picker.dart';
import 'rehearsal.dart';
import 'shield_overlay_service.dart';
import 'shield_state.dart';
import 'shield_widget.dart';
import 'suraksha_theme.dart';

class SurakshaScreen extends StatefulWidget {
  const SurakshaScreen({super.key});
  @override
  State<SurakshaScreen> createState() => _SurakshaScreenState();
}

class _SurakshaScreenState extends State<SurakshaScreen> {
  final _shield = ShieldOverlayService();
  ShieldState _state = ShieldState.safe(DateTime.now());
  ModelTier _tier = ModelTier.standard;

  Future<void> _startShield() async {
    if (!await _shield.canDrawOverlays()) {
      await _shield.requestOverlayPermission();
      return;
    }
    await _shield.startShield();
  }

  Future<void> _demoAlert() async {
    final s = ShieldState(
      level: ShieldLevel.red,
      hindiHeadline: 'धोखे की आशंका',
      hindiAction: 'रुकिए! OTP, PIN या पैसे किसी को न दें। '
          'कॉल बंद करें और परिवार से बात करें।',
      since: DateTime.now(),
    );
    setState(() => _state = s);
    await _shield.showAlert(s);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SurakshaColors.paper,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(height: 6, color: SurakshaColors.saffron),
            Container(
              color: SurakshaColors.deepGreen,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: const Row(
                children: [
                  Icon(Icons.shield, color: Colors.white, size: 40),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('सुरक्षा UP',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w700)),
                        Text('Suraksha UP · उत्तर प्रदेश',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 15)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: ShieldBubble(state: _state)),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      _state.level == ShieldLevel.green
                          ? 'आप सुरक्षित हैं'
                          : _state.hindiHeadline,
                      style: SurakshaText.headlineHindi,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _bigButton(
                    icon: Icons.shield,
                    hindi: 'ढाल चालू करें',
                    onPressed: _startShield,
                    filled: true,
                  ),
                  const SizedBox(height: 12),
                  _bigButton(
                    icon: Icons.campaign,
                    hindi: 'चेतावनी का अभ्यास देखें',
                    onPressed: _demoAlert,
                  ),
                  const SizedBox(height: 12),
                  _bigButton(
                    icon: Icons.school,
                    hindi: 'धोखा पहचान अभ्यास',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const _RehearsalScreen()),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('मॉडल चुनें',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: SurakshaColors.deepGreen)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<ModelTier>(
                    initialValue: _tier,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: [
                      for (final t in ModelTier.values)
                        DropdownMenuItem(
                          value: t,
                          child: Text(
                              '${t.hindiName} · ${t.downloadMb} MB',
                              style: const TextStyle(fontSize: 17)),
                        ),
                    ],
                    onChanged: (t) =>
                        setState(() => _tier = t ?? ModelTier.lite),
                  ),
                  const SizedBox(height: 6),
                  Text(_tier.hindiSizeAnnouncement,
                      style: SurakshaText.bodyEnglish),
                  const SizedBox(height: 24),
                  const Text('असली सरकारी नंबर',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: SurakshaColors.deepGreen)),
                  const SizedBox(height: 4),
                  const Text(verifyWarningHindi,
                      style: SurakshaText.bodyEnglish),
                  const SizedBox(height: 8),
                  for (final c in officialContacts)
                    Card(
                      color: Colors.white,
                      child: ListTile(
                        minTileHeight: 64,
                        leading: const Icon(Icons.verified,
                            color: SurakshaColors.deepGreen, size: 30),
                        title: Text(c.hindiName,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w600)),
                        subtitle: Text(c.englishName),
                        trailing: Text(c.number,
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: SurakshaColors.deepGreen)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bigButton({
    required IconData icon,
    required String hindi,
    required VoidCallback onPressed,
    bool filled = false,
  }) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 28),
        const SizedBox(width: 12),
        Text(hindi,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: filled ? Colors.white : SurakshaColors.deepGreen,
            )),
      ],
    );
    return SizedBox(
      height: surakshaMinTouchTarget,
      child: filled
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                  backgroundColor: SurakshaColors.deepGreen),
              child: child)
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: SurakshaColors.deepGreen,
                side: const BorderSide(
                    color: SurakshaColors.deepGreen, width: 2),
              ),
              child: child),
    );
  }
}

class _RehearsalScreen extends StatefulWidget {
  const _RehearsalScreen();
  @override
  State<_RehearsalScreen> createState() => _RehearsalScreenState();
}

class _RehearsalScreenState extends State<_RehearsalScreen> {
  final _session = RehearsalSession();
  String? _rule;
  RehearsalScenario? _answered;

  @override
  Widget build(BuildContext context) {
    final s = _answered ?? _session.current;
    return Scaffold(
      backgroundColor: SurakshaColors.paper,
      appBar: AppBar(
        backgroundColor: SurakshaColors.deepGreen,
        foregroundColor: Colors.white,
        title: const Text('धोखा पहचान अभ्यास'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: s == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.verified,
                      size: 72, color: SurakshaColors.safeGreen),
                  const SizedBox(height: 16),
                  Text(_session.hindiSummary,
                      textAlign: TextAlign.center,
                      style: SurakshaText.headlineHindi),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.hindiTitle, style: SurakshaText.headlineHindi),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: SurakshaColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('“${s.hindiScammerLine}”',
                        style: SurakshaText.bodyHindi),
                  ),
                  const SizedBox(height: 16),
                  const Text('आप क्या करेंगे?',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  for (var i = 0; i < s.choices.length; i++) ...[
                    SizedBox(
                      height: surakshaMinTouchTarget,
                      child: OutlinedButton(
                        onPressed: _rule == null
                            ? () => setState(() {
                                  _answered = s;
                                  _rule = _session.answer(i);
                                })
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SurakshaColors.deepGreen,
                          side: const BorderSide(
                              color: SurakshaColors.deepGreen, width: 2),
                        ),
                        child: Text(s.choices[i].hindiText,
                            style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (_rule != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color:
                            SurakshaColors.deepGreen.withValues(alpha: 0.08),
                        border:
                            Border.all(color: SurakshaColors.deepGreen),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_rule!, style: SurakshaText.bodyHindi),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: surakshaMinTouchTarget,
                      child: FilledButton(
                        onPressed: () => setState(() {
                              _rule = null;
                              _answered = null;
                            }),
                        style: FilledButton.styleFrom(
                            backgroundColor: SurakshaColors.deepGreen),
                        child: const Text('आगे बढ़ें',
                            style: SurakshaText.buttonHindi),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
