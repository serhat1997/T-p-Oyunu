import 'dart:math';

import 'package:flutter/material.dart';

/// Kazanma anında ekrandan yağan konfeti.
class ConfettiOverlay extends StatefulWidget {
  final List<Color> colors;
  const ConfettiOverlay({super.key, required this.colors});

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _Particle {
  final double x, delay, speed, size, spin, drift;
  final int colorIdx;
  _Particle(this.x, this.delay, this.speed, this.size, this.spin, this.drift, this.colorIdx);
}

class _ConfettiOverlayState extends State<ConfettiOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..forward();
  late final List<_Particle> _ps;

  @override
  void initState() {
    super.initState();
    final r = Random();
    _ps = List.generate(
      90,
      (i) => _Particle(
        r.nextDouble(),
        r.nextDouble() * 0.45,
        0.7 + r.nextDouble() * 0.9,
        6 + r.nextDouble() * 8,
        r.nextDouble() * 8,
        (r.nextDouble() - 0.5) * 0.35,
        r.nextInt(widget.colors.length),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ConfettiPainter(_c, _ps, widget.colors),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> anim;
  final List<_Particle> ps;
  final List<Color> colors;
  _ConfettiPainter(this.anim, this.ps, this.colors) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    for (final p in ps) {
      final lt = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (lt <= 0) continue;
      final y = -20 + lt * p.speed * (size.height + 60);
      final x = p.x * size.width + sin(lt * 9 + p.spin) * 22 + p.drift * lt * size.width;
      final fade = lt > 0.85 ? (1 - lt) / 0.15 : 1.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(lt * p.spin * 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
          const Radius.circular(2),
        ),
        Paint()..color = colors[p.colorIdx].withAlpha((255 * fade).round()),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}
