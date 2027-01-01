import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'avatar_motion.dart';

/// Original handcrafted shield companion ("Suraksha Saathi").
/// Features a warm jade shield body, cream stitched face plate, rosy cheeks,
/// expressive glossy eyes, marigold crest jewel, and distinct animations for
/// calm idle, attentive listening (sound-wave rings + perked posture + cupped
/// ear hand), speaking, greeting, and caution states.
class SurakshaAvatar extends StatefulWidget {
  const SurakshaAvatar({
    super.key,
    required this.mood,
    this.size = 144,
    this.motion = const AvatarMotion(),
    this.voiceLevel = 0,
  });

  final AvatarMood mood;
  final double size;
  final AvatarMotion motion;
  final double voiceLevel;

  @override
  State<SurakshaAvatar> createState() => _SurakshaAvatarState();
}

class _SurakshaAvatarState extends State<SurakshaAvatar>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant SurakshaAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood ||
        oldWidget.motion.period != widget.motion.period ||
        oldWidget.motion.travel != widget.motion.travel) {
      _sync();
    }
  }

  Duration get _period => switch (widget.mood) {
        AvatarMood.speaking => const Duration(milliseconds: 440),
        AvatarMood.listening => const Duration(milliseconds: 1150),
        AvatarMood.working => const Duration(milliseconds: 900),
        AvatarMood.greeting => const Duration(milliseconds: 950),
        AvatarMood.caution => const Duration(milliseconds: 1200),
        AvatarMood.calm => widget.motion.period,
      };

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced ||
        (widget.motion.travel == 0 && widget.mood == AvatarMood.calm)) {
      _clock.stop();
      _clock.value = 0;
    } else {
      _clock.repeat(period: _period);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _PuppetPainter(
            _clock,
            widget.mood,
            widget.motion,
            voiceLevel: widget.voiceLevel.clamp(0.0, 1.0),
            reduced: MediaQuery.disableAnimationsOf(context),
          ),
        ),
      );
}

class _PuppetPainter extends CustomPainter {
  _PuppetPainter(
    this.clock,
    this.mood,
    this.motion, {
    required this.voiceLevel,
    required this.reduced,
  }) : super(repaint: clock);

  final Animation<double> clock;
  final AvatarMood mood;
  final AvatarMotion motion;
  final double voiceLevel;
  final bool reduced;

  static const _ink = Color(0xff12382d);
  static const _jade = Color(0xff1f8a6b);
  static const _jadeShade = Color(0xff156850);
  static const _amber = Color(0xffc97d1d);
  static const _amberShade = Color(0xff9e5e10);
  static const _mint = Color(0xffdff4e8);
  static const _warmFace = Color(0xfffff2d6);
  static const _paper = Color(0xfffff8e7);
  static const _saffron = Color(0xffe8832a);
  static const _gold = Color(0xffffc45c);
  static const _cheek = Color(0xfff49a7e);

  static final _body = Path()
    ..moveTo(60, 23)
    ..cubicTo(74, 29, 86, 29, 96, 34)
    ..cubicTo(99, 71, 83, 93, 60, 103)
    ..cubicTo(37, 93, 21, 71, 24, 34)
    ..cubicTo(34, 29, 46, 29, 60, 23)
    ..close();

  static final _innerRim = Path()
    ..moveTo(60, 27.5)
    ..cubicTo(72, 32.5, 82, 32.8, 91, 37)
    ..cubicTo(93.5, 69, 79.5, 88.5, 60, 97.5)
    ..cubicTo(40.5, 88.5, 26.5, 69, 29, 37)
    ..cubicTo(38, 32.8, 48, 32.5, 60, 27.5)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = clock.value;
    final phase = t * math.pi * 2;
    final awake = !reduced;
    final swing = awake ? math.sin(phase) : 0.0;
    final bob = awake ? math.sin(phase * 2) : 0.0;
    final story = mood == AvatarMood.caution
        ? .28
        : mood == AvatarMood.listening
            ? .55
            : motion.travel;

    final dy = switch (mood) {
      AvatarMood.listening => 3.5 + swing * 2.0, // leans down slightly
      AvatarMood.working => -2.0 + bob * 2.2,
      AvatarMood.greeting => -swing.abs() * 6.5,
      AvatarMood.speaking => -swing.abs() * 3.0,
      AvatarMood.caution => bob * 1.4,
      AvatarMood.calm => switch (motion.move) {
          AvatarMove.float => swing * story * 4.5,
          AvatarMove.nod => swing * story * 2.0,
          AvatarMove.bounce => -swing.abs() * story * 8.0,
        },
    };

    final tilt = switch (mood) {
      AvatarMood.listening => -.12 + swing * .03,
      AvatarMood.working => swing * .05,
      AvatarMood.greeting => swing * .085,
      AvatarMood.speaking => swing * .035,
      AvatarMood.caution => swing * .025,
      AvatarMood.calm => motion.move == AvatarMove.nod
          ? swing * story * .12
          : swing * story * .04,
    };

    final isCaution = mood == AvatarMood.caution;
    final isListening = mood == AvatarMood.listening;
    final isWorking = mood == AvatarMood.working;
    final bodyFill = isCaution ? _amber : _jade;
    final bodyEdge = isCaution ? _amberShade : _jadeShade;
    final faceFill = isCaution ? _warmFace : _mint;

    final paint = Paint()..isAntiAlias = true;
    void fill(Color color) => paint
      ..style = PaintingStyle.fill
      ..color = color;
    void stroke(double width, Color color) => paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);

    // Listening mode: concentric saffron/jade sound-wave arcs behind mascot.
    if (isListening) {
      for (var i = 0; i < 2; i++) {
        final wave = awake ? (t + i * .5) % 1.0 : i * .45 + .25;
        final radius = 44 + wave * 18;
        final alpha = ((1 - wave) * .55).clamp(0.0, 0.55);
        stroke(2.6, (i == 0 ? _saffron : _jade).withValues(alpha: alpha));
        canvas.drawCircle(const Offset(60, 61), radius, paint);
      }
      // Subtle directional sound arcs beside the cupped ear.
      for (var j = 0; j < 2; j++) {
        final pulse = awake ? (t * 2 + j * .45) % 1.0 : .4;
        final a = ((1 - pulse) * .85).clamp(0.0, 0.85);
        stroke(2.4, _saffron.withValues(alpha: a));
        final r = 10.0 + j * 6.5 + pulse * 3;
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(99, 54), radius: r),
          -.78,
          1.56,
          false,
          paint,
        );
      }
    }

    // Soft grounded shadow that breathes with dy.
    fill(_ink.withValues(alpha: .15));
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(60, 108),
        width: (50 - dy * 1.1).clamp(36.0, 58.0),
        height: 8.5,
      ),
      paint,
    );

    canvas.translate(60, 62 + dy);
    canvas.rotate(tilt);
    canvas.translate(-60, -62);

    // Cute tiny rounded shoulder leaves / ear tufts behind the crest.
    fill(bodyEdge);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(30, 32), width: 12, height: 15),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(90, 32), width: 12, height: 15),
      paint,
    );
    stroke(2.6, _ink);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(30, 32), width: 12, height: 15),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(90, 32), width: 12, height: 15),
      paint,
    );

    // Working mode: rotating saffron/jade orbit dots around crest.
    if (isWorking) {
      for (var i = 0; i < 3; i++) {
        final angle = phase + i * (math.pi * 2 / 3);
        final ox = 60 + math.cos(angle) * 44;
        final oy = 56 + math.sin(angle) * 40;
        fill(i == 0 ? _saffron : _jade);
        canvas.drawCircle(Offset(ox, oy), 3.2, paint);
      }
    }

    // Stubby chubby capsule arms + mittens.
    final leftHandPos = switch (mood) {
      AvatarMood.greeting => Offset(15, 42 + swing * 6), // raised up!
      AvatarMood.listening =>
        Offset(16, 48 - swing * 3 - voiceLevel * 4), // raised forward
      AvatarMood.working => Offset(23, 62 + bob * 3.5), // busy working
      AvatarMood.caution => Offset(15, 50 + bob * 1.5),
      _ => Offset(18, 70 - swing * 2.5),
    };
    final rightHandPos = switch (mood) {
      AvatarMood.greeting => Offset(105, 42 - swing * 6), // raised up!
      AvatarMood.listening =>
        Offset(102, 48 + swing * 3 - voiceLevel * 4), // raised forward
      AvatarMood.working => Offset(97, 62 - bob * 3.5), // busy working
      AvatarMood.caution => Offset(105, 50 - bob * 1.5),
      _ => Offset(102, 70 + swing * 2.2),
    };
    stroke(9.5, _ink);
    canvas.drawLine(const Offset(30, 62), leftHandPos, paint);
    canvas.drawLine(const Offset(90, 62), rightHandPos, paint);
    stroke(5.2, bodyFill);
    canvas.drawLine(const Offset(30, 62), leftHandPos, paint);
    canvas.drawLine(const Offset(90, 62), rightHandPos, paint);
    fill(_paper);
    canvas.drawCircle(leftHandPos, 6.8, paint);
    canvas.drawCircle(rightHandPos, 6.8, paint);
    stroke(2.2, _ink);
    canvas.drawCircle(leftHandPos, 6.8, paint);
    canvas.drawCircle(rightHandPos, 6.8, paint);

    // Shield body with handcrafted shading & top specular highlight.
    fill(bodyFill);
    canvas.drawPath(_body, paint);
    canvas.save();
    canvas.clipPath(_body);
    fill(bodyEdge.withValues(alpha: .38));
    canvas.drawRect(const Rect.fromLTWH(20, 74, 82, 34), paint);
    fill(Colors.white.withValues(alpha: .16));
    canvas.drawOval(const Rect.fromLTWH(28, 26, 64, 20), paint);
    // Warm subtle saffron collar ribbon under the crest.
    fill(_saffron.withValues(alpha: .94));
    canvas.drawRect(const Rect.fromLTWH(22, 23, 76, 10), paint);
    canvas.restore();

    // Inner stitched highlight rim.
    stroke(1.8, _paper.withValues(alpha: .55));
    canvas.drawPath(_innerRim, paint);
    stroke(3.6, _ink);
    canvas.drawPath(_body, paint);

    // Cute cream face window with soft rounded outline.
    fill(faceFill);
    final faceRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(36, 40, 48, 35),
      const Radius.circular(18),
    );
    canvas.drawRRect(faceRect, paint);
    stroke(2.0, _ink.withValues(alpha: .16));
    canvas.drawRRect(faceRect, paint);

    // Warm rosy cheek blushes.
    fill(_cheek.withValues(alpha: isCaution ? .26 : .52));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(43.5, 62.5), width: 8.5, height: 5),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(76.5, 62.5), width: 8.5, height: 5),
      paint,
    );

    // Eyebrows for expression.
    if (isCaution) {
      stroke(2.4, _ink);
      canvas.drawLine(const Offset(43, 47.5), const Offset(52, 50.5), paint);
      canvas.drawLine(const Offset(68, 50.5), const Offset(77, 47.5), paint);
    } else if (isListening) {
      stroke(2.0, _ink.withValues(alpha: .85));
      canvas.drawArc(
        const Rect.fromLTWH(44, 45.5, 9, 5),
        math.pi * 1.1,
        math.pi * .8,
        false,
        paint,
      );
      canvas.drawArc(
        const Rect.fromLTWH(67, 45.5, 9, 5),
        math.pi * 1.1,
        math.pi * .8,
        false,
        paint,
      );
    }

    // Expressive eyes with glossy catchlights.
    final blink =
        awake && mood == AvatarMood.calm && t > .86 && t < .915;
    final happySquint = mood == AvatarMood.greeting && awake && swing > .55;
    if (blink || happySquint) {
      stroke(2.4, _ink);
      if (happySquint) {
        canvas.drawArc(
          const Rect.fromLTWH(45, 52.5, 8, 6.5),
          math.pi * 1.05,
          math.pi * .9,
          false,
          paint,
        );
        canvas.drawArc(
          const Rect.fromLTWH(67, 52.5, 8, 6.5),
          math.pi * 1.05,
          math.pi * .9,
          false,
          paint,
        );
      } else {
        canvas.drawLine(const Offset(45, 55.5), const Offset(52.5, 55.5), paint);
        canvas.drawLine(const Offset(67.5, 55.5), const Offset(75, 55.5), paint);
      }
    } else {
      final eyeH = isListening ? 9.5 : 8.0;
      final eyeW = isListening ? 6.4 : 5.8;
      final gazeX = isListening ? 1.3 : 0.0;
      fill(_ink);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(49 + gazeX, 55.2),
          width: eyeW,
          height: eyeH,
        ),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(71 + gazeX, 55.2),
          width: eyeW,
          height: eyeH,
        ),
        paint,
      );
      // Glossy specular catchlights (big + tiny dot).
      fill(Colors.white);
      canvas.drawCircle(Offset(47.8 + gazeX, 53.0), 1.65, paint);
      canvas.drawCircle(Offset(69.8 + gazeX, 53.0), 1.65, paint);
      canvas.drawCircle(Offset(50.3 + gazeX, 57.1), .75, paint);
      canvas.drawCircle(Offset(72.3 + gazeX, 57.1), .75, paint);
    }

    // Mouths per mood.
    if (mood == AvatarMood.speaking) {
      fill(_ink);
      final h = 4.2 + 5.8 * swing.abs();
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(60, 64.8), width: 9.5, height: h),
        paint,
      );
      fill(_cheek);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(60, 64.8 + h * .22),
          width: 5.5,
          height: (h * .38).clamp(1.2, 3.5),
        ),
        paint,
      );
    } else if (isListening) {
      // Curious small 'o' mouth + animated 3-bar mini equalizer below.
      stroke(2.0, _ink);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(60, 65.2), width: 5.2, height: 4.5),
        paint,
      );
    } else if (isCaution) {
      stroke(2.2, _ink);
      canvas.drawArc(
        const Rect.fromLTWH(55.5, 64.5, 9, 5),
        math.pi * 1.15,
        math.pi * .7,
        false,
        paint,
      );
    } else {
      stroke(2.3, _ink);
      canvas.drawArc(
        const Rect.fromLTWH(54.5, 57.5, 11, 11.5),
        .28,
        2.58,
        false,
        paint,
      );
    }

    // Belly medallion: checkmark (safe/greeting/speaking), equalizer (listening),
    // spinning/pulsing dot (working), or crisp '!' (caution).
    fill(_paper);
    canvas.drawCircle(const Offset(60, 84.5), 9.2, paint);
    stroke(1.9, _ink.withValues(alpha: .7));
    canvas.drawCircle(const Offset(60, 84.5), 9.2, paint);
    if (isListening) {
      stroke(2.4, _saffron);
      for (var i = -1; i <= 1; i++) {
        final baseBar = awake
            ? 3.2 + 3.4 * ((math.sin(phase * 1.5 + i * 1.4) + 1) * .5)
            : (i == 0 ? 6.0 : 3.5);
        final bar = (baseBar + voiceLevel * 4.5).clamp(2.5, 10.5);
        final x = 60.0 + i * 4.0;
        canvas.drawLine(
          Offset(x, 84.5 - bar / 2),
          Offset(x, 84.5 + bar / 2),
          paint,
        );
      }
    } else if (isWorking) {
      stroke(2.4, _saffron);
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(60, 84.5), radius: 4.8),
        phase,
        math.pi * 1.35,
        false,
        paint,
      );
    } else if (isCaution) {
      stroke(2.6, _amberShade);
      canvas.drawLine(const Offset(60, 79.8), const Offset(60, 85.2), paint);
      fill(_amberShade);
      canvas.drawCircle(const Offset(60, 88.6), 1.5, paint);
    } else {
      stroke(2.4, _jade);
      canvas.drawLine(const Offset(55.5, 84.5), const Offset(58.8, 87.8), paint);
      canvas.drawLine(const Offset(58.8, 87.8), const Offset(64.8, 81.2), paint);
    }

    // Marigold crest jewel / crown bindi on top.
    final gemScale = isListening ? 1.15 + swing.abs() * .15 : 1.0;
    fill(_gold);
    canvas.drawCircle(const Offset(60, 19.5), 5.6 * gemScale, paint);
    stroke(2.0, _ink);
    canvas.drawCircle(const Offset(60, 19.5), 5.6 * gemScale, paint);
    fill(Colors.white.withValues(alpha: .85));
    canvas.drawCircle(const Offset(58.2, 17.8), 1.5, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PuppetPainter oldDelegate) =>
      mood != oldDelegate.mood ||
      motion != oldDelegate.motion ||
      voiceLevel != oldDelegate.voiceLevel ||
      reduced != oldDelegate.reduced;
}
