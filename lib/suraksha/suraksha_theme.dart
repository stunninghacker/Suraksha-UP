/// Suraksha UP design language.
///
/// Grounded, trustworthy, government-service-like: deep green primary,
/// restrained saffron accent, warm off-white surfaces, solid colours,
/// large touch targets, Hindi-first text. Deliberately NO gradients,
/// glassmorphism, chatbot bubbles or generic SaaS-dashboard styling —
/// this should look like a public-safety product a district
/// administration could put its name on.
library;

import 'package:flutter/material.dart';

class SurakshaColors {
  /// Deep green — primary identity colour.
  static const deepGreen = Color(0xFF14532D);
  static const deepGreenDark = Color(0xFF0C3B20);

  /// Saffron — used sparingly as an accent rule / highlight only.
  static const saffron = Color(0xFFE87722);

  /// Warm paper-like surface.
  static const paper = Color(0xFFFAF6EE);
  static const ink = Color(0xFF1A1A14);
  static const mutedInk = Color(0xFF5A5A4E);
  static const border = Color(0xFFD8D2C0);

  // Traffic-light states. Solid fills, high contrast, colour is never
  // the only cue (icon + Hindi word + vibration always accompany it).
  static const safeGreen = Color(0xFF1E7A34);
  static const cautionAmber = Color(0xFFB7791F);
  static const dangerRed = Color(0xFFB3261E);
}

class SurakshaText {
  /// Hindi-first headline. Devanagari renders with the platform font;
  /// large sizes because the primary user may be elderly / low-vision.
  static const headlineHindi = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: SurakshaColors.ink,
    height: 1.25,
  );
  static const bodyHindi = TextStyle(
    fontSize: 19,
    color: SurakshaColors.ink,
    height: 1.4,
  );
  static const bodyEnglish = TextStyle(
    fontSize: 15,
    color: SurakshaColors.mutedInk,
    height: 1.35,
  );
  static const buttonHindi = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Colors.white,
  );
}

/// Minimum touch target for every Suraksha UP control. Well above the
/// Material 48dp floor: elderly users, shaky hands, cheap touchscreens.
const double surakshaMinTouchTarget = 64;
