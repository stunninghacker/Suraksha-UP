/// Feature 3 — Explainable Fraud Risk Card (widget).
///
/// Hindi-first, solid colours, traffic-light header, reasons with
/// warning icons, one big action. A district-administration notice
/// board, not an AI dashboard.
library;

import 'package:flutter/material.dart';

import 'risk_card.dart';
import 'shield_state.dart';
import 'shield_widget.dart' show shieldColor, shieldIcon;
import 'suraksha_theme.dart';

class ExplainableRiskCard extends StatelessWidget {
  final RiskCardData data;

  /// Reads the card aloud in Hindi (same words as shown).
  final VoidCallback? onListen;
  final VoidCallback? onSos;

  const ExplainableRiskCard({
    super.key,
    required this.data,
    this.onListen,
    this.onSos,
  });

  @override
  Widget build(BuildContext context) {
    final color = shieldColor(data.level);
    return Container(
      decoration: BoxDecoration(
        color: SurakshaColors.paper,
        border: Border.all(color: SurakshaColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(height: 5, color: SurakshaColors.saffron),
          // Traffic-light header band.
          Container(
            color: color,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(shieldIcon(data.level), color: Colors.white, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    data.hindiHeadline,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  data.level.hindiWord,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (data.reasons.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('सावधान रहने के कारण',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: SurakshaColors.deepGreen,
                  )),
            ),
            for (final r in data.reasons)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber,
                        color: SurakshaColors.dangerRed, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.hindi, style: SurakshaText.bodyHindi),
                          Text(r.english, style: SurakshaText.bodyEnglish),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SurakshaColors.deepGreen.withValues(alpha: 0.08),
              border: Border.all(color: SurakshaColors.deepGreen),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle,
                    color: SurakshaColors.deepGreen, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(data.hindiAction,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: SurakshaColors.ink,
                      )),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: surakshaMinTouchTarget,
                    child: OutlinedButton.icon(
                      onPressed: onListen,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SurakshaColors.deepGreen,
                        side: const BorderSide(
                            color: SurakshaColors.deepGreen, width: 2),
                      ),
                      icon: const Icon(Icons.volume_up, size: 28),
                      label: const Text('सुनें',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: surakshaMinTouchTarget,
                    child: FilledButton.icon(
                      onPressed: onSos,
                      style: FilledButton.styleFrom(
                        backgroundColor: SurakshaColors.dangerRed,
                      ),
                      icon: const Icon(Icons.call, size: 28),
                      label: const Text('1930',
                          style: SurakshaText.buttonHindi),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
