import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AvatarMove { float, nod, bounce }

enum AvatarMood { calm, greeting, speaking, listening, working, caution }

@immutable
class AvatarMotion {
  const AvatarMotion(
      {this.move = AvatarMove.float, this.speed = 1, this.travel = 0.5});

  final AvatarMove move;
  final double speed;
  final double travel;

  static const _prefix = 'suraksha_avatar_';

  static AvatarMotion read(SharedPreferences prefs) {
    final move = prefs.getString('${_prefix}move');
    final speed = prefs.getDouble('${_prefix}speed');
    final travel = prefs.getDouble('${_prefix}travel');
    return AvatarMotion(
      move:
          AvatarMove.values.where((value) => value.name == move).firstOrNull ??
              AvatarMove.float,
      speed: speed == null || !speed.isFinite
          ? 1
          : speed.clamp(.6, 1.6).toDouble(),
      travel: travel == null || !travel.isFinite
          ? .5
          : travel.clamp(0, 1).toDouble(),
    );
  }

  AvatarMotion copyWith({AvatarMove? move, double? speed, double? travel}) =>
      AvatarMotion(
        move: move ?? this.move,
        speed: speed ?? this.speed,
        travel: travel ?? this.travel,
      );

  Duration get period => Duration(milliseconds: (3600 / speed).round());

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setString('${_prefix}move', move.name);
    await prefs.setDouble('${_prefix}speed', speed);
    await prefs.setDouble('${_prefix}travel', travel);
  }

  Map<String, Object> toChannelMap() =>
      {'move': move.name, 'speed': speed, 'travel': travel};
}
