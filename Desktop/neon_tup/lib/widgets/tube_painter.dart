import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Bir tüpteki sıvı katmanı. [amt] segment cinsinden yüksekliktir (0..1).
class Layer {
  final int color;
  final double amt;
  final bool hidden;
  const Layer(this.color, this.amt, this.hidden);
}

/// Tüpün geometrisi (boyayan ve akış animasyonu aynı sayıları kullanır).
class TubeGeo {
  final double w;
  final double h;
  final int cap;
  final double bodyL;
  final double bodyR;
  final double bodyTop;
  final double bodyBottom;
  final double r;
  final double liquidBottom;
  final double liquidTop;
  final double unit;

  TubeGeo(this.w, this.h, this.cap)
      : bodyL = 3,
        bodyR = w - 3,
        bodyTop = 6,
        bodyBottom = h - 2,
        r = (w - 6) / 2,
        liquidBottom = h - 6,
        liquidTop = 11,
        unit = (h - 17) / cap;

  RRect get bodyRRect => RRect.fromLTRBAndCorners(
        bodyL,
        bodyTop,
        bodyR,
        bodyBottom,
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
        bottomLeft: Radius.circular(r),
        bottomRight: Radius.circular(r),
      );

  RRect get innerRRect => RRect.fromLTRBAndCorners(
        bodyL + 3.5,
        bodyTop + 1,
        bodyR - 3.5,
        bodyBottom - 3.5,
        bottomLeft: Radius.circular(max(1.0, r - 3.5)),
        bottomRight: Radius.circular(max(1.0, r - 3.5)),
      );

  /// [amt] segment yüksekliğindeki sıvı yüzeyinin y koordinatı.
  double surfaceY(double amt) => liquidBottom - amt * unit;
}

class TubePainter extends CustomPainter {
  final List<Layer> layers;
  final int cap;
  final List<Color> palette;
  final double tilt; // radyan; tüp döndüğünde sıvı yüzeyi yatay kalır
  final bool complete;
  final Color? glow;
  final double glowAlpha;
  final double sparkle; // 0 = yok, 0..1 = animasyon

  TubePainter({
    required this.layers,
    required this.cap,
    required this.palette,
    this.tilt = 0,
    this.complete = false,
    this.glow,
    this.glowAlpha = 0,
    this.sparkle = 0,
  });

  Color _col(int i) => palette[i % palette.length];

  @override
  void paint(Canvas canvas, Size size) {
    final g = TubeGeo(size.width, size.height, cap);
    final body = g.bodyRRect;
    final inner = g.innerRRect;

    // --- parıltılar ---
    if (glow != null && glowAlpha > 0) {
      canvas.drawRRect(
        body.inflate(2),
        Paint()
          ..color = op(glow!, glowAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      );
    }
    if (complete) {
      canvas.drawRRect(
        body.inflate(1),
        Paint()
          ..color = op(kGold, 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    // --- cam arka planı ---
    canvas.drawRRect(body, Paint()..color = op(Colors.white, 0.07));

    // --- sıvılar ---
    final cx = size.width / 2;
    final slope = tan(tilt.clamp(-1.3, 1.3));
    double yl(double yb, double x) => yb - (x - cx) * slope;
    final xl = g.bodyL - 6;
    final xr = g.bodyR + 6;

    canvas.save();
    canvas.clipRRect(inner);
    double cum = 0;
    Color? topColor;
    double topYBase = g.liquidBottom;
    for (int i = 0; i < layers.length; i++) {
      final l = layers[i];
      if (l.amt <= 0.001) continue;
      final lowBase = i == 0 ? g.liquidBottom + 80 : g.surfaceY(cum);
      cum += l.amt;
      final highBase = g.surfaceY(cum);
      final c = l.hidden ? const Color(0xFF3A3D66) : _col(l.color);
      final path = Path()
        ..moveTo(xl, yl(lowBase, xl))
        ..lineTo(xr, yl(lowBase, xr))
        ..lineTo(xr, yl(highBase, xr))
        ..lineTo(xl, yl(highBase, xl))
        ..close();
      final shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [darken(c, 0.10), lighten(c, 0.08), c, darken(c, 0.12)],
        stops: const [0.0, 0.28, 0.62, 1.0],
      ).createShader(Rect.fromLTRB(g.bodyL, 0, g.bodyR, size.height));
      canvas.drawPath(path, Paint()..shader = shader);

      // katman ayracı
      if (i > 0) {
        canvas.drawLine(
          Offset(xl, yl(lowBase, xl)),
          Offset(xr, yl(lowBase, xr)),
          Paint()
            ..color = op(Colors.black, 0.22)
            ..strokeWidth = 1.4,
        );
      }
      if (l.hidden && l.amt > 0.6) {
        _drawQuestion(canvas, Offset(cx, (lowBase + highBase) / 2), g.w * 0.42);
      }
      topColor = c;
      topYBase = highBase;
    }
    // yüzey parlaması
    if (topColor != null) {
      canvas.drawLine(
        Offset(xl, yl(topYBase, xl)),
        Offset(xr, yl(topYBase, xr)),
        Paint()
          ..color = op(lighten(topColor, 0.28), 0.9)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();

    // --- cam ---
    canvas.drawRRect(
      body,
      Paint()
        ..color = op(Colors.white, 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(g.bodyL + 5.5, g.bodyTop + 16, g.bodyL + 10, size.height - g.r - 10, const Radius.circular(3)),
      Paint()..color = op(Colors.white, 0.24),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(g.bodyR - 9, g.bodyTop + 24, g.bodyR - 6.5, g.bodyTop + 48, const Radius.circular(2)),
      Paint()..color = op(Colors.white, 0.14),
    );

    // --- ağız (rim) ---
    final rim = RRect.fromLTRBR(0, 0, size.width, 9, const Radius.circular(4.5));
    Color rimFill = op(Colors.white, 0.18);
    if (complete && layers.isNotEmpty) {
      rimFill = _col(layers.first.color);
    }
    canvas.drawRRect(rim, Paint()..color = rimFill);
    canvas.drawRRect(
      rim,
      Paint()
        ..color = op(complete ? kGold : Colors.white, 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // --- kıvılcımlar (tüp tamamlanınca) ---
    if (sparkle > 0 && sparkle < 1) {
      final center = Offset(cx, size.height * 0.45);
      for (int k = 0; k < 8; k++) {
        final ang = k * (pi / 4) + 0.3;
        final dist = sparkle * size.width * (0.9 + (k % 2) * 0.4);
        final p = center + Offset(cos(ang) * dist, sin(ang) * dist);
        canvas.drawCircle(
          p,
          (1 - sparkle) * 4.5 + 1,
          Paint()..color = op(k % 2 == 0 ? kGold : Colors.white, 1 - sparkle),
        );
      }
    }
  }

  void _drawQuestion(Canvas canvas, Offset center, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          color: op(Colors.white, 0.55),
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant TubePainter old) => true;
}

/// Tek bir tüpü çizen basit widget.
class TubeView extends StatelessWidget {
  final double w;
  final double h;
  final TubePainter painter;
  const TubeView({super.key, required this.w, required this.h, required this.painter});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(painter: painter, size: Size(w, h)),
    );
  }
}
