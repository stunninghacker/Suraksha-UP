import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../events/threat_events.dart';
import '../settings/app_settings.dart';
import '../settings/language_screen.dart';
import '../suraksha/model_picker.dart';
import '../suraksha/safety_tools.dart';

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
          title: l.text('Language', 'भाषा', 'Bhasha'),
          subtitle: l.label,
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (route) =>
                LanguageScreen(onDone: () => Navigator.pop(route)),
          )),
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
          icon: Icons.memory_rounded,
          title: l.text('Model options preview', 'मॉडल विकल्पों की झलक',
              'Model options ka preview'),
          onTap: () => open(const _ModelPreview()),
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

class _ModelPreview extends StatefulWidget {
  const _ModelPreview();

  @override
  State<_ModelPreview> createState() => _ModelPreviewState();
}

class _ModelPreviewState extends State<_ModelPreview> {
  ModelTier? _recommended;

  @override
  void initState() {
    super.initState();
    _readSpecs();
  }

  Future<void> _readSpecs() async {
    try {
      final map = await const MethodChannel('suraksha/shield')
          .invokeMapMethod<String, int>('deviceCapacity');
      if (map == null || !mounted) return;
      setState(() => _recommended = recommendTier(
          ramGb: map['ramGb'] ?? 0, freeStorageMb: map['freeMb'] ?? 0));
    } on PlatformException {
      // Keep the tier preview available without hardware data.
    } on MissingPluginException {
      // Device capacity is only implemented on Android.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppSettings.watch(context).activeLanguage;
    return SafetyPage(
      title: l.text('Model options preview', 'मॉडल विकल्पों की झलक',
          'Model options ka preview'),
      icon: Icons.memory_outlined,
      children: [
        Text(l.text(
            'Lite is active. Standard and Pro are previews. Model downloads are unavailable in this version.',
            'लाइट चालू है। स्टैंडर्ड और प्रो अभी सिर्फ़ झलक हैं। इस संस्करण में मॉडल डाउनलोड उपलब्ध नहीं है।',
            'Lite active hai. Standard aur Pro sirf preview hain. Is version mein model download available nahi hai.')),
        const SizedBox(height: 12),
        for (final tier in ModelTier.values)
          ListTile(
            leading: Icon(tier == ModelTier.lite
                ? Icons.check_circle_outline
                : Icons.lock_outline),
            title: Text(l.text(
              switch (tier) {
                ModelTier.lite => 'Lite',
                ModelTier.standard => 'Standard',
                ModelTier.pro => 'Pro'
              },
              tier.hindiName,
              switch (tier) {
                ModelTier.lite => 'Lite',
                ModelTier.standard => 'Standard',
                ModelTier.pro => 'Pro'
              },
            )),
            subtitle: Text(tier == _recommended
                ? l.text('Matches device capacity', 'फ़ोन की क्षमता के अनुसार',
                    'Phone ki capacity ke hisaab se')
                : '${tier.downloadMb} MB'),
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
