import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../avatar/avatar_studio.dart';
import '../events/threat_events.dart';
import '../settings/app_settings.dart';
import '../settings/language_screen.dart';
import '../suraksha/safety_tools.dart';
import '../suraksha/shield_overlay_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.watch(context);
    final l = settings.activeLanguage;
    void open(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    return SafetyPage(
      title: l.text('Settings', 'सेटिंग', 'Settings'),
      icon: Icons.settings_outlined,
      children: [
        SafetyTile(
          icon: Icons.language_rounded,
          title: l.text('Language & bot name', 'भाषा और साथी का नाम',
              'Bhasha aur bot name'),
          subtitle: '${l.label} · ${settings.botName}',
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (route) =>
                LanguageScreen(onDone: () => Navigator.pop(route)),
          )),
        ),
        SwitchListTile(
          title: Text(l.text(
            'Wake word ("${settings.botName}")',
            'पुकारकर जगाएं ("${settings.botName}")',
            'Pukaar kar jagaayein ("${settings.botName}")',
          )),
          subtitle: Text(l.text(
            'Say "${settings.botName}" when overlay is active',
            'ओवरले चालू होने पर "${settings.botName}" बोलकर जगाएं',
            'Overlay on hone par "${settings.botName}" bolkar jagaayein',
          )),
          secondary: const Icon(Icons.hearing_rounded),
          value: settings.wakeWordEnabled,
          onChanged: (enabled) async {
            var granted = true;
            try {
              granted = await ShieldOverlayService().setWakeWordEnabled(enabled);
            } catch (_) {}
            await settings.setWakeWordEnabled(enabled && granted);
          },
        ),
        SwitchListTile(
          title: Text(l.text('Dark appearance', 'गहरा रंग', 'Dark appearance')),
          secondary: const Icon(Icons.dark_mode_outlined),
          value: settings.darkMode,
          onChanged: settings.setDark,
        ),
        const SizedBox(height: 12),
        SafetyTile(
          icon: Icons.group_outlined,
          title: l.text(
              'Family safety', 'परिवार की सुरक्षा', 'Parivar ki suraksha'),
          onTap: () => open(const FamilySafetyScreen()),
        ),
        SafetyTile(
          icon: Icons.notifications_outlined,
          title: l.text('Notification access', 'नोटिफिकेशन अनुमति',
              'Notification permission'),
          onTap: () => open(const NotificationPermissionScreen()),
        ),
        SafetyTile(
          icon: Icons.animation_rounded,
          title: l.text('Avatar studio', 'अवतार स्टूडियो', 'Avatar studio'),
          onTap: () => open(const AvatarStudio()),
        ),
        SafetyTile(
          icon: Icons.lock_outline_rounded,
          title: l.text('Privacy and local data', 'गोपनीयता और फ़ोन का डेटा',
              'Privacy aur local data'),
          onTap: () => open(const _PrivacyAndLimits()),
        ),
      ],
    );
  }
}

class _PrivacyAndLimits extends StatelessWidget {
  const _PrivacyAndLimits();

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    return SafetyPage(
      title: l.text('Privacy and local data', 'गोपनीयता और फ़ोन का डेटा',
          'Privacy aur local data'),
      icon: Icons.lock_outline,
      children: [
        Text(l.text(
            'Suraksha helps you notice and interrupt possible scams. It has no access to WhatsApp caller audio. Notification text and call-check speech are processed on your phone.',
            'सुरक्षा संभावित धोखे पहचानने और रोकने में मदद करती है। इसे WhatsApp कॉल का ऑडियो नहीं मिलता। नोटिफिकेशन और आपकी बोली की जाँच फ़ोन पर होती है।',
            'Suraksha mumkin dhokhe pehchanne aur rokne mein madad karti hai. Use WhatsApp call audio nahi milta. Notifications aur aapki boli phone par check hoti hai.')),
        const SizedBox(height: 12),
        Text(l.text(
            'The payment-during-call feature is a preview. SOS opens the official reporting site only when you choose to open it.',
            'कॉल के दौरान भुगतान की सुरक्षा अभी एक झलक है। SOS में आपकी मर्ज़ी से ही सरकारी रिपोर्टिंग वेबसाइट खुलती है।',
            'Call ke dauran payment guard abhi preview hai. SOS mein sarkaari reporting site tabhi khulti hai jab aap chunein.')),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          icon: const Icon(Icons.delete_outline),
          onPressed: () async {
            final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                      title: Text(l.text(
                          'Clear family data and scan history?',
                          'परिवार का डेटा और जाँच इतिहास मिटाएँ?',
                          'Parivar ka data aur scan history mita dein?')),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(dialog),
                            child: Text(l.text(
                                'Cancel', 'रद्द करें', 'Cancel karein'))),
                        FilledButton(
                            onPressed: () => Navigator.pop(dialog, true),
                            child: Text(l.text('Clear data', 'डेटा मिटाएँ',
                                'Data mita dein'))),
                      ],
                    ));
            if (confirmed != true) return;
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove('suraksha_family_phone');
            await prefs.remove('suraksha_family_code');
            await AppSettings.instance.setContact('');
            await EventLog().clear();
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(l.text(
                    'Local data cleared.',
                    'फ़ोन का डेटा मिटा दिया गया।',
                    'Local data mita diya gaya.')),
              ));
          },
          label: Text(l.text('Clear local data', 'फ़ोन का डेटा मिटाएँ',
              'Local data mita dein')),
        ),
      ],
    );
  }
}
