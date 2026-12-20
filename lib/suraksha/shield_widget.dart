/// In-app floating shield + expanded warning panel.
///
/// This is the Flutter-side twin of the native overlay: same look,
/// same Hindi copy, used inside the app and as the design reference
/// for ShieldOverlayService.kt. Solid colours, shield motif, large
/// touch targets — a public-safety product, not a chat app.
library;

import 'package:flutter/material.dart';

import 'shield_state.dart';
import 'suraksha_theme.dart';

Color shieldColor(ShieldLevel level) => switch (level) {
      ShieldLevel.green => SurakshaColors.safeGreen,
      ShieldLevel.yellow => SurakshaColors.cautionAmber,
      ShieldLevel.red => SurakshaColors.dangerRed,
    };

IconData shieldIcon(ShieldLevel level) => switch (level) {
      ShieldLevel.green => Icons.shield,
      ShieldLevel.yellow => Icons.shield_outlined,
      ShieldLevel.red => Icons.gpp_bad,
    };

/// The small floating shield bubble. Colour + icon + Hindi word.
class ShieldBubble extends StatelessWidget {
  final ShieldState state;
  final VoidCallback? onTap;
  const ShieldBubble({super.key, required this.state, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = shieldColor(state.level);
    return Semantics(
      button: true,
      label: 'Suraksha shield: ${state.level.englishWord}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(shieldIcon(state.level), color: Colors.white, size: 30),
              Text(
                state.level.hindiWord,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expanded panel shown when the shield is tapped: Hindi headline,
/// one clear action, and two big buttons (SOS 1930 / family alert).
class ShieldPanel extends StatelessWidget {
  final ShieldState state;
  final VoidCallback? onSos;
  final VoidCallback? onFamilyAlert;
  final VoidCallback? onDismiss;
  const ShieldPanel({
    super.key,
    required this.state,
    this.onSos,
    this.onFamilyAlert,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final color = shieldColor(state.level);
    return Container(
      decoration: BoxDecoration(
        color: SurakshaColors.paper,
        border: Border.all(color: SurakshaColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Saffron accent rule over deep-green header band.
          Container(height: 5, color: SurakshaColors.saffron),
          Container(
            color: SurakshaColors.deepGreen,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.shield, color: Colors.white, size: 28),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'सुरक्षा UP',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    state.level.hindiWord,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.level == ShieldLevel.green
                      ? 'आप सुरक्षित हैं'
                      : state.hindiHeadline,
                  style: SurakshaText.headlineHindi,
                ),
                if (state.hindiAction.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(state.hindiAction, style: SurakshaText.bodyHindi),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SizedBox(
                  height: surakshaMinTouchTarget,
                  child: FilledButton.icon(
                    onPressed: onSos,
                    style: FilledButton.styleFrom(
                      backgroundColor: SurakshaColors.dangerRed,
                    ),
                    icon: const Icon(Icons.call, size: 28),
                    label: const Text('1930 पर कॉल करें',
                        style: SurakshaText.buttonHindi),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: surakshaMinTouchTarget,
                  child: OutlinedButton.icon(
                    onPressed: onFamilyAlert,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: SurakshaColors.deepGreen,
                      side: const BorderSide(
                          color: SurakshaColors.deepGreen, width: 2),
                    ),
                    icon: const Icon(Icons.family_restroom, size: 28),
                    label: const Text(
                      'परिवार को बताएं',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: SurakshaColors.deepGreen,
                      ),
                    ),
                  ),
                ),
                if (onDismiss != null)
                  TextButton(
                    onPressed: onDismiss,
                    child: const Text('बंद करें',
                        style: TextStyle(fontSize: 17)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
