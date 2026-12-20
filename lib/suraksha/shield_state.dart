/// Shield traffic-light state. Pure Dart, no Flutter imports, so the
/// escalation rules are unit-testable without a device.
///
/// Green = silence. Yellow = gentle caution. Red = rare, and only on
/// combined signals (see notification_guard.dart). Warning fatigue is
/// treated as a bug: the shield must not cry wolf.
library;

enum ShieldLevel { green, yellow, red }

extension ShieldLevelX on ShieldLevel {
  /// Hindi word shown/spoken with the colour. Colour is never the
  /// only cue (colour-blind users, bright sunlight, cheap displays).
  String get hindiWord => switch (this) {
        ShieldLevel.green => 'सुरक्षित',
        ShieldLevel.yellow => 'सावधान',
        ShieldLevel.red => 'खतरा',
      };

  String get englishWord => switch (this) {
        ShieldLevel.green => 'Safe',
        ShieldLevel.yellow => 'Caution',
        ShieldLevel.red => 'Danger',
      };

  /// Vibration pattern (ms) per level: none / one short / three long.
  List<int> get vibrationPattern => switch (this) {
        ShieldLevel.green => const [],
        ShieldLevel.yellow => const [0, 200],
        ShieldLevel.red => const [0, 400, 150, 400, 150, 400],
      };

  bool get isAlert => this != ShieldLevel.green;
}

/// Immutable snapshot of what the shield is currently showing.
class ShieldState {
  final ShieldLevel level;

  /// Hindi headline, e.g. 'धोखे की आशंका'. Empty when green.
  final String hindiHeadline;

  /// One clear action in Hindi, e.g. 'कॉल बंद करें'. Empty when green.
  final String hindiAction;

  /// When this state was set. Used for auto-decay back to green so a
  /// stale red does not sit on screen all day.
  final DateTime since;

  const ShieldState({
    required this.level,
    this.hindiHeadline = '',
    this.hindiAction = '',
    required this.since,
  });

  factory ShieldState.safe(DateTime now) =>
      ShieldState(level: ShieldLevel.green, since: now);

  /// Yellow decays after 10 minutes, red after 30, unless refreshed by
  /// a new signal. Green never decays.
  ShieldState decayed(DateTime now) {
    final age = now.difference(since);
    final limit = switch (level) {
      ShieldLevel.green => null,
      ShieldLevel.yellow => const Duration(minutes: 10),
      ShieldLevel.red => const Duration(minutes: 30),
    };
    if (limit != null && age > limit) return ShieldState.safe(now);
    return this;
  }

  /// A new signal may raise the level, or refresh the same level, but
  /// a weaker signal never silently lowers an active stronger alert.
  ShieldState escalate(ShieldState next) {
    if (next.level.index < level.index) return this;
    return next;
  }

  Map<String, dynamic> toChannelMap() => {
        'level': level.name,
        'hindiHeadline': hindiHeadline,
        'hindiAction': hindiAction,
      };
}
