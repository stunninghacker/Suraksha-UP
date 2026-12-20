import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'avatar_motion.dart';

/// An original local vector puppet. Only the paint layer repaints on each frame.
class SurakshaAvatar extends StatefulWidget {
  const SurakshaAvatar({
    super.key,
    required this.mood,
    this.size = 144,
    this.motion = const AvatarMotion(),
  });

  final AvatarMood mood;
  final double size;
  final AvatarMotion motion;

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
        oldWidget.motion.travel != widget.motion.travel) _sync();
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced ||
        (widget.motion.travel == 0 && widget.mood == AvatarMood.calm)) {
      _clock.stop();
      _clock.value = 0;
    } else {
      _clock.repeat(
          period: widget.mood == AvatarMood.speaking
              ? const Duration(milliseconds: 420)
              : widget.motion.period);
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
          painter: _PuppetPainter(_clock, widget.mood, widget.motion,
              reduced: MediaQuery.disableAnimationsOf(context)),
        ),
      );
}

class _PuppetPainter extends CustomPainter {
  _PuppetPainter(this.clock, this.mood, this.motion, {required this.reduced})
      : super(repaint: clock);

  final Animation<double> clock;
  final AvatarMood mood;
  final AvatarMotion motion;
  final bool reduced;

  static const _ink = Color(0xff123d35);
  static const _jade = Color(0xff26987a);
  static const _mint = Color(0xffa8e4c6);
  static const _paper = Color(0xfffff6d9);
  static const _gold = Color(0xffffbf62);

  static final _body = Path()
    ..moveTo(60, 22)
    ..cubicTo(72, 28, 83, 28, 94, 32)
    ..cubicTo(97, 69, 81, 90, 60, 100)
    ..cubicTo(37, 89, 23, 67, 26, 32)
    ..cubicTo(37, 28, 48, 28, 60, 22)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final phase = clock.value * math.pi * 2;
    final awake = !reduced;
    final swing = awake ? math.sin(phase) : 0.0;
    final story = mood == AvatarMood.caution ? .25 : motion.travel;
    final dy = switch (motion.move) {
      AvatarMove.float => swing * story * 5,
      AvatarMove.nod => swing * story * 2,
      AvatarMove.bounce => -swing.abs() * story * 9,
    };
    final tilt = mood == AvatarMood.greeting
        ? swing * .065
        : motion.move == AvatarMove.nod
            ? swing * story * .13
            : swing * story * .04;
    final ink = Paint()..isAntiAlias = true;
    void fill(Color color) => ink
      ..style = PaintingStyle.fill
      ..color = color;
    void line(double width, Color color) => ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.save();
    canvas.scale(size.width / 120, size.height / 120);
    fill(_ink.withValues(alpha: .16));
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(60, 106), width: 55 - dy, height: 8),
        ink);
    canvas.translate(60, 61 + dy);
    canvas.rotate(tilt);
    canvas.translate(-60, -61);

    // Rounded stitched silhouette, with gloves on either side.
    line(5.5, _ink);
    canvas.drawLine(const Offset(31, 63), Offset(18, 70 - swing * 2), ink);
    canvas.drawLine(const Offset(89, 63),
        Offset(102, mood == AvatarMood.greeting ? 53 + swing * 6 : 69), ink);
    fill(_paper);
    canvas.drawCircle(Offset(17, 71 - swing * 2), 5.5, ink);
    canvas.drawCircle(
        Offset(103, mood == AvatarMood.greeting ? 51 + swing * 6 : 70),
        5.5,
        ink);
    fill(_jade);
    canvas.drawPath(_body, ink);
    line(4, _ink);
    canvas.drawPath(_body, ink);
    fill(_mint);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(36, 40, 48, 34), const Radius.circular(16)),
        ink);

    final blink = awake &&
        clock.value > .86 &&
        clock.value < .91 &&
        mood == AvatarMood.calm;
    if (mood == AvatarMood.caution) {
      line(2.5, _ink);
      canvas.drawLine(const Offset(44, 48), const Offset(52, 50), ink);
      canvas.drawLine(const Offset(68, 50), const Offset(76, 48), ink);
    }
    if (blink) {
      line(2, _ink);
      canvas.drawLine(const Offset(46, 55), const Offset(52, 55), ink);
      canvas.drawLine(const Offset(68, 55), const Offset(74, 55), ink);
    } else {
      fill(_ink);
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(49, 55),
              width: 5,
              height: mood == AvatarMood.listening ? 9 : 7),
          ink);
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(71, 55),
              width: 5,
              height: mood == AvatarMood.listening ? 9 : 7),
          ink);
    }
    if (mood == AvatarMood.speaking) {
      fill(_ink);
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(60, 64),
              width: 9,
              height: 4 + 6 * swing.abs()),
          ink);
    } else if (mood == AvatarMood.caution || mood == AvatarMood.listening) {
      line(2, _ink);
      canvas.drawLine(const Offset(56, 65), const Offset(64, 65), ink);
    } else {
      line(2, _ink);
      canvas.drawArc(
          const Rect.fromLTWH(55, 56, 10, 13), .34, 2.46, false, ink);
    }
    fill(_paper);
    canvas.drawCircle(const Offset(60, 82), 8, ink);
    line(2.2, _ink);
    canvas.drawLine(const Offset(56, 82), const Offset(59, 85), ink);
    canvas.drawLine(const Offset(59, 85), const Offset(64, 79), ink);
    fill(_gold);
    canvas.drawCircle(const Offset(60, 20), 4.5, ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PuppetPainter oldDelegate) =>
      mood != oldDelegate.mood ||
      motion != oldDelegate.motion ||
      reduced != oldDelegate.reduced;
}
