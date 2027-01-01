import 'package:flutter/material.dart';

import '../suraksha/shield_overlay_service.dart';
import 'app_language.dart';
import 'app_settings.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key, this.onDone});

  final VoidCallback? onDone;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  final _voice = ShieldOverlayService();
  late final _name = TextEditingController(text: AppSettings.instance.botName);
  AppLanguage? _selected = AppSettings.instance.language;
  bool _saving = false;

  static const _suggestedNames = ['Suraksha', 'Saathi', 'Raksha', 'Kavach'];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _choose(AppLanguage language) async {
    setState(() => _selected = language);
    await _voice.speak(language.preview, locale: language.voiceLocale);
  }

  Future<void> _save() async {
    final selected = _selected;
    if (selected == null || _saving) return;
    setState(() => _saving = true);
    try {
      final botName =
          _name.text.trim().isEmpty ? 'Suraksha' : _name.text.trim();
      await AppSettings.instance.setLanguage(selected);
      await AppSettings.instance.setBotName(botName);
      await _voice.setLanguage(selected);
      try {
        await _voice.setBotName(botName);
      } catch (_) {}
      if (mounted) widget.onDone?.call();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(selected.text('Could not save your language.',
              'भाषा सेव नहीं हुई।', 'Bhasha save nahi hui.')),
        ));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final selected = _selected;
    return Scaffold(
      appBar: widget.onDone == null ? null : AppBar(),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              shrinkWrap: true,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                    child: const Icon(Icons.translate_rounded, size: 30),
                  ),
                ),
                const SizedBox(height: 20),
                Text('अपनी भाषा चुनें',
                    style: Theme.of(context).textTheme.headlineMedium),
                Text('Choose your language',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(selected?.text(
                        'Tap a language to hear it.',
                        'भाषा सुनने के लिए उसे छुएँ।',
                        'Sunne ke liye bhasha par tap karein.') ??
                    'भाषा को छुएँ और सुनें · Tap to hear'),
                const SizedBox(height: 24),
                for (final language in AppLanguage.values) ...[
                  Semantics(
                    selected: selected == language,
                    child: AnimatedContainer(
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        color: selected == language
                            ? colors.primaryContainer
                            : colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: selected == language
                                ? colors.primary
                                : colors.outlineVariant),
                      ),
                      child: Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            enabled: !_saving,
                            minTileHeight: 72,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                            leading: const Icon(Icons.volume_up_rounded),
                            title: Text(language.label,
                                style: Theme.of(context).textTheme.titleLarge),
                            trailing: selected == language
                                ? const Icon(Icons.check_circle_rounded)
                                : null,
                            onTap: () => _choose(language),
                            onLongPress: () => _choose(language),
                          )),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                Text(
                  selected?.text(
                        'Name your companion (wake word)',
                        'अपने साथी को नाम दें (पुकारने का नाम)',
                        'Apne saathi ko naam dein (wake word)',
                      ) ??
                      'साथी का नाम चुनें · Name your companion',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final preset in _suggestedNames)
                      ChoiceChip(
                        label: Text(preset),
                        selected: _name.text.trim() == preset,
                        onSelected: (_) => setState(() => _name.text = preset),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _name,
                  maxLength: 24,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: selected?.text(
                          'Call this name to wake it up',
                          'जगाने के लिए यही नाम बोलें',
                          'Jagaane ke liye yahi naam bolein',
                        ) ??
                        'Bot name / Wake word',
                    prefixIcon: const Icon(Icons.record_voice_over_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(64)),
                  onPressed: selected == null || _saving ? null : _save,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(
                      selected?.text('Continue', 'आगे बढ़ें', 'Aage badhein') ??
                          'आगे बढ़ें · Continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
