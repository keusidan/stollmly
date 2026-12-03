import 'package:flutter/material.dart';

import '../expression.dart';
import '../models.dart';

/// 画像を持たないキャラクター向けの、描画した立ち絵。表情ごとに描き分ける。
class Portrait extends StatelessWidget {
  const Portrait({super.key, required this.character, required this.mood});

  final Character? character;
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${character?.name ?? 'キャラクター'}の立ち絵 (${mood.label})',
      image: true,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: AspectRatio(
          key: ValueKey('${character?.id}-${mood.name}'),
          aspectRatio: 0.78,
          child: CustomPaint(painter: _PortraitPainter(Color(character?.colorValue ?? 0xFFF47296), mood)),
        ),
      ),
    );
  }
}

/// 顔だけを丸く切り抜いた小さな表情アイコン。
class MiniPortrait extends StatelessWidget {
  const MiniPortrait({super.key, required this.character, required this.mood, this.size = 40});

  final Character? character;
  final Mood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Color(character?.colorValue ?? 0xFFF47296);
    return Semantics(
      label: '${character?.name ?? 'キャラクター'} (${mood.label})',
      image: true,
      child: ClipOval(
        child: ColoredBox(
          color: color.withValues(alpha: 0.18),
          child: CustomPaint(size: Size.square(size), painter: _PortraitPainter(color, mood, faceOnly: true)),
        ),
      ),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.color, this.mood, {this.faceOnly = false});

  final Color color;
  final Mood mood;
  final bool faceOnly;

  static const _skin = Color(0xFFFFEBE0);
  static const _line = Color(0xFF4A3040);

  @override
  void paint(Canvas canvas, Size size) {
    // 設計座標は幅 100 × 高さ 128
    canvas.save();
    if (faceOnly) {
      canvas.scale(size.width / 66);
      canvas.translate(-17, -13);
    } else {
      final s = (size.width / 100).clamp(0.0, size.height / 128);
      canvas.translate((size.width - 100 * s) / 2, size.height - 128 * s);
      canvas.scale(s);
    }

    final hair = Color.lerp(color, const Color(0xFF3A2438), 0.18)!;
    final hairLight = Color.lerp(color, Colors.white, 0.35)!;
    Paint fill(Color c) => Paint()..color = c;
    Paint stroke(double w, [Color c = _line]) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;

    // 後ろ髪
    canvas.drawPath(
      Path()
        ..moveTo(50, 8)
        ..cubicTo(14, 8, 14, 48, 17, 66)
        ..cubicTo(19, 84, 12, 96, 16, 106)
        ..cubicTo(28, 108, 34, 98, 36, 88)
        ..lineTo(64, 88)
        ..cubicTo(66, 98, 72, 108, 84, 106)
        ..cubicTo(88, 96, 81, 84, 83, 66)
        ..cubicTo(86, 48, 86, 8, 50, 8),
      fill(hair),
    );
    // 首と肩
    canvas.drawRRect(RRect.fromLTRBR(44, 66, 56, 84, const Radius.circular(5)), fill(_skin));
    canvas.drawPath(
      Path()
        ..moveTo(12, 128)
        ..cubicTo(14, 98, 28, 82, 50, 82)
        ..cubicTo(72, 82, 86, 98, 88, 128)
        ..close(),
      fill(Color.lerp(color, Colors.white, 0.55)!),
    );
    canvas.drawPath(
      Path()
        ..moveTo(38, 83)
        ..lineTo(50, 98)
        ..lineTo(62, 83),
      stroke(2.4, Colors.white),
    );
    canvas.drawCircle(const Offset(50, 99), 3.4, fill(color));
    // 顔
    canvas.drawPath(
      Path()
        ..moveTo(27, 40)
        ..cubicTo(27, 62, 38, 74, 50, 74)
        ..cubicTo(62, 74, 73, 62, 73, 40)
        ..cubicTo(73, 18, 27, 18, 27, 40),
      fill(_skin),
    );

    _paintFace(canvas, fill, stroke);

    // 前髪
    canvas.drawPath(
      Path()
        ..moveTo(25, 46)
        ..cubicTo(20, 20, 34, 11, 50, 11)
        ..cubicTo(68, 11, 80, 20, 75, 46)
        ..cubicTo(70, 38, 68, 32, 66, 29)
        ..quadraticBezierTo(62, 38, 56, 39)
        ..quadraticBezierTo(57, 33, 55, 28)
        ..quadraticBezierTo(48, 40, 38, 41)
        ..quadraticBezierTo(40, 36, 39, 31)
        ..quadraticBezierTo(32, 36, 25, 46),
      fill(hair),
    );
    canvas.drawPath(
      Path()
        ..moveTo(34, 20)
        ..quadraticBezierTo(48, 13, 64, 19),
      stroke(2.2, hairLight),
    );
    canvas.restore();
  }

  void _paintFace(Canvas canvas, Paint Function(Color) fill, Paint Function(double, [Color]) stroke) {
    const left = Offset(39, 49);
    const right = Offset(61, 49);

    void openEye(Offset c, {double h = 11, Offset look = Offset.zero}) {
      canvas.drawOval(Rect.fromCenter(center: c + look, width: 8, height: h), fill(_line));
      canvas.drawOval(
        Rect.fromCenter(center: c + look + const Offset(0, 2), width: 5.4, height: h * 0.45),
        fill(Color.lerp(color, Colors.white, 0.2)!),
      );
      canvas.drawCircle(c + look + const Offset(-1.6, -2.4), 1.7, fill(Colors.white));
    }

    void arcEye(Offset c) =>
        canvas.drawArc(Rect.fromCenter(center: c, width: 9, height: 8), 3.34, 2.74, false, stroke(2));

    void brow(Offset eye, {double inner = 0, double outer = 0}) {
      final isLeft = eye.dx < 50;
      canvas.drawLine(
        Offset(eye.dx - 4.5, eye.dy - 10 + (isLeft ? outer : inner)),
        Offset(eye.dx + 4.5, eye.dy - 10 + (isLeft ? inner : outer)),
        stroke(1.3),
      );
    }

    void blush(double alpha) {
      for (final x in [34.0, 66.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 59), width: 10, height: 5),
          fill(const Color(0xFFFF7A96).withValues(alpha: alpha)),
        );
      }
    }

    void mouthCurve(double bend, {double y = 65, double width = 10}) => canvas.drawPath(
      Path()
        ..moveTo(50 - width / 2, y)
        ..quadraticBezierTo(50, y + bend, 50 + width / 2, y),
      stroke(1.8),
    );

    switch (mood) {
      case Mood.neutral:
        openEye(left);
        openEye(right);
        brow(left);
        brow(right);
        blush(0.28);
        mouthCurve(3);
      case Mood.happy:
        arcEye(left);
        arcEye(right);
        brow(left, inner: -1);
        brow(right, inner: -1);
        blush(0.45);
        canvas.drawPath(
          Path()
            ..moveTo(44, 63)
            ..quadraticBezierTo(50, 74, 56, 63)
            ..close(),
          fill(const Color(0xFFB8405A)),
        );
      case Mood.shy:
        openEye(left, h: 9, look: const Offset(-1.4, 1));
        openEye(right, h: 9, look: const Offset(-1.4, 1));
        brow(left, inner: -2);
        brow(right, inner: -2);
        blush(0.7);
        for (final x in [31.0, 34.0, 63.0, 66.0]) {
          canvas.drawLine(Offset(x, 61), Offset(x + 2, 57), stroke(0.9, const Color(0xFFE0506E)));
        }
        mouthCurve(-1.5, width: 6);
      case Mood.surprised:
        openEye(left, h: 13);
        openEye(right, h: 13);
        brow(left, inner: -3, outer: -3);
        brow(right, inner: -3, outer: -3);
        blush(0.28);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(50, 66), width: 6, height: 8),
          fill(const Color(0xFFB8405A)),
        );
      case Mood.sad:
        openEye(left, h: 9);
        openEye(right, h: 9);
        brow(left, inner: -3, outer: 1);
        brow(right, inner: -3, outer: 1);
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(33, 57), width: 3.4, height: 6),
          fill(const Color(0xFF8FD0FF)),
        );
        mouthCurve(-4);
      case Mood.angry:
        openEye(left, h: 8);
        openEye(right, h: 8);
        brow(left, inner: 3, outer: -2);
        brow(right, inner: 3, outer: -2);
        blush(0.35);
        mouthCurve(-3, width: 8);
      case Mood.thinking:
        openEye(left, look: const Offset(1.4, -1.4));
        openEye(right, look: const Offset(1.4, -1.4));
        brow(left, inner: -3, outer: -1);
        brow(right);
        blush(0.2);
        canvas.drawLine(const Offset(47, 66), const Offset(54, 64.5), stroke(1.8));
    }
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.color != color || old.mood != mood || old.faceOnly != faceOnly;
}
