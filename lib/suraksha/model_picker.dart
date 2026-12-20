/// Feature 11 — model picker tiers. Pure Dart decision logic.
///
/// Protection works at every tier; the model only sharpens judgement
/// on ambiguous cases. App auto-detects RAM/storage and recommends;
/// the user chooses from a dropdown; download only on tap, size
/// announced in Hindi first, hash-verified before loading.
library;

enum ModelTier { lite, standard, pro }

extension ModelTierX on ModelTier {
  String get hindiName => switch (this) {
        ModelTier.lite => 'हल्का (बिना डाउनलोड)',
        ModelTier.standard => 'सामान्य (Gemma 3 1B)',
        ModelTier.pro => 'बड़ा मॉडल',
      };

  /// Approximate download size in MB. Lite downloads nothing.
  int get downloadMb => switch (this) {
        ModelTier.lite => 0,
        ModelTier.standard => 529,
        ModelTier.pro => 2500,
      };

  int get minRamGb => switch (this) {
        ModelTier.lite => 0,
        ModelTier.standard => 4,
        ModelTier.pro => 8,
      };

  String get hindiSizeAnnouncement => downloadMb == 0
      ? 'कोई डाउनलोड नहीं होगा। सुरक्षा तुरंत चालू रहेगी।'
      : 'यह $downloadMb MB डाउनलोड होगा। Wi-Fi पर डाउनलोड करना '
          'बेहतर है। सुरक्षा इस दौरान भी चालू रहेगी।';
}

/// Recommends a tier from device capability. Free storage must hold
/// the model plus headroom; otherwise step down a tier.
ModelTier recommendTier({required int ramGb, required int freeStorageMb}) {
  if (ramGb >= 8 && freeStorageMb >= 3000) return ModelTier.pro;
  if (ramGb >= 4 && freeStorageMb >= 800) return ModelTier.standard;
  return ModelTier.lite;
}

/// Tiers the dropdown may offer on this device (never offer a model
/// the phone cannot run — a crash teaches distrust).
List<ModelTier> availableTiers(
    {required int ramGb, required int freeStorageMb}) {
  return [
    for (final t in ModelTier.values)
      if (ramGb >= t.minRamGb && freeStorageMb >= t.downloadMb + 200) t,
  ];
}

/// Install only a release-provided model that fits this phone. Without an
/// approved asset, the same rule-based safety features continue on Lite.
String? selectBundledModel({
  required Iterable<String> assets,
  required int ramGb,
  required int freeStorageMb,
}) {
  const standard = 'assets/models/gemma-3-1b-it.task';
  final tier = recommendTier(ramGb: ramGb, freeStorageMb: freeStorageMb);
  return tier != ModelTier.lite && assets.contains(standard) ? standard : null;
}
