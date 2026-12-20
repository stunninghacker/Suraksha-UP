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
  AppLanguage? _selected = AppSettings.instance.language;
  bool _saving = false;

  Future<void> _choose(AppLanguage language) async {
    setState(() => _selected = language);
    await _voice.speak(language.preview, locale: language.voiceLocale);
  }

  Future<void> _save() async {
    final selected = _selected;
    if (selected == null || _saving) return;
    setState(() => _saving = true);
    try {
      await AppSettings.instance.setLanguage(selected);
      await _voice.setLanguage(selected);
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
