import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/app_settings.dart';
import '../suraksha/safety_tools.dart';
import '../suraksha/shield_overlay_service.dart';
import 'avatar_motion.dart';
import 'suraksha_avatar.dart';

class AvatarStudio extends StatefulWidget {
  const AvatarStudio({super.key});

  @override
  State<AvatarStudio> createState() => _AvatarStudioState();
}

class _AvatarStudioState extends State<AvatarStudio> {
  AvatarMotion _draft = AppSettings.instance.avatarMotion;
  bool _saving = false;
  AvatarMood _preview = AvatarMood.calm;

  Future<void> _save() async {
    setState(() => _saving = true);
    final l = AppSettings.instance.activeLanguage;
    try {
      await AppSettings.instance.setAvatarMotion(_draft);
      try {
        await ShieldOverlayService().setAvatarMotion(_draft);
      } on MissingPluginException {
        // The editor can render its saved motion without Android.
      }
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l.text(
          'Avatar motion saved.',
          'अवतार की चाल सेव हुई।',
          'Avatar ki motion save ho gayi.',
        ))));
    } on PlatformException {
      if (mounted) showSafetyError(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    final scheme = Theme.of(context).colorScheme;
    return SafetyPage(
      title: l.text('Avatar studio', 'अवतार स्टूडियो', 'Avatar studio'),
      icon: Icons.animation_rounded,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant)),
          alignment: Alignment.center,
          child: SurakshaAvatar(mood: _preview, motion: _draft, size: 188),
        ),
        const SizedBox(height: 14),
        Text(l.text('Preview mood', 'अवतार का भाव देखें', 'Mood preview dekhein'),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                )),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final mood in AvatarMood.values)
            ChoiceChip(
              selected: _preview == mood,
              label: Text(switch (mood) {
                AvatarMood.calm => l.text('Normal', 'सामान्य', 'Normal'),
                AvatarMood.listening =>
                  l.text('Listening', 'सुन रही हूँ', 'Sun rahi hoon'),
                AvatarMood.working =>
                  l.text('Working', 'काम कर रही है', 'Kaam kar rahi hai'),
                AvatarMood.speaking =>
                  l.text('Speaking', 'बोल रही है', 'Bol rahi hai'),
                AvatarMood.greeting =>
                  l.text('Greeting', 'अभिवादन', 'Greeting'),
                AvatarMood.caution => l.text('Alert', 'चेतावनी', 'Alert'),
              }),
              onSelected: (_) => setState(() => _preview = mood),
            ),
        ]),
        const SizedBox(height: 14),
        Text(l.text('Motion style', 'चाल का प्रकार', 'Motion style'),
            style: Theme.of(context).textTheme.titleLarge),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final move in AvatarMove.values)
            ChoiceChip(
              selected: _draft.move == move,
              label: Text(switch (move) {
                AvatarMove.float => l.text('Float', 'तैरना', 'Tairna'),
                AvatarMove.nod => l.text('Nod', 'सिर हिलाना', 'Sir hilana'),
                AvatarMove.bounce => l.text('Bounce', 'उछलना', 'Uchhalna'),
              }),
              onSelected: (_) =>
                  setState(() => _draft = _draft.copyWith(move: move)),
            ),
        ]),
        const SizedBox(height: 10),
        Text(l.text('Speed', 'गति', 'Raftaar')),
        Slider(
            value: _draft.speed,
            min: .6,
            max: 1.6,
            divisions: 10,
            label: '${_draft.speed.toStringAsFixed(1)}×',
            onChanged: (value) =>
                setState(() => _draft = _draft.copyWith(speed: value))),
        Text(l.text('Movement size', 'चाल की दूरी', 'Motion ki doori')),
        Slider(
            value: _draft.travel,
            divisions: 10,
            label: '${(_draft.travel * 100).round()}%',
            onChanged: (value) =>
                setState(() => _draft = _draft.copyWith(travel: value))),
        OutlinedButton(
            onPressed: () => setState(() {
                  _preview = _preview == AvatarMood.greeting
                      ? AvatarMood.calm
                      : AvatarMood.greeting;
                }),
            child: Text(l.text('Preview greeting', 'अभिवादन देखें',
                'Greeting preview dekhein'))),
        const SizedBox(height: 10),
        FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(l.text('Save avatar motion', 'अवतार की चाल सेव करें',
                'Avatar motion save karein'))),
      ],
    );
  }
}
