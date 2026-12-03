import 'dart:math';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../logic/puzzle.dart';
import 'tube_painter.dart';

/// Devam eden bir "döküm" animasyonunun bilgisi.
class PourAnim {
  final int from;
  final int to;
  final int count;
  final int color;
  const PourAnim(this.from, this.to, this.count, this.color);
}

class BoardLayout {
  final double w;
  final double h;
  final List<Offset> pos;
  final double gap;
  const BoardLayout(this.w, this.h, this.pos, this.gap);
}

/// Tüp sayısına ve ekran boyutuna göre ızgara yerleşimi hesaplar.
/// 1-4 satır denenir, en büyük tüp boyutunu veren düzen seçilir.
BoardLayout computeBoardLayout(Size area, int n, int cap) {
  final ratio = cap * 0.72 + 0.55; // yükseklik / genişlik
  final avail = max(60.0, area.height - 26); // seçili tüp için yukarı boşluk
  double bestW = -1;
  double bestH = 0;
  int bestRows = 1;
  double bestGap = 12;
  double bestRowGap = 20;
  for (int rows = 1; rows <= min(4, n); rows++) {
    final perRow = (n / rows).ceil();
    final gap = perRow >= 6 ? 8.0 : 14.0;
    final rowGap = rows >= 3 ? 14.0 : 22.0;
    double w = min(64.0, (area.width - 16 - gap * (perRow - 1)) / perRow);
    double h = w * ratio;
    final need = rows * h + (rows - 1) * rowGap;
    if (need > avail) {
      h = (avail - (rows - 1) * rowGap) / rows;
      w = min(w, h / ratio);
      h = w * ratio;
    }
    if (w > bestW + 0.5) {
      bestW = w;
      bestH = h;
      bestRows = rows;
      bestGap = gap;
      bestRowGap = rowGap;
    }
  }
  final w = max(20.0, bestW);
  final h = bestH > 0 ? bestH : w * ratio;
  final rows = bestRows;
  final perRow = (n / rows).ceil();
  final totalH = rows * h + (rows - 1) * bestRowGap;
  final top = 22 + max(0.0, (avail - totalH) / 2);
  final pos = <Offset>[];
  for (int i = 0; i < n; i++) {
    final row = i ~/ perRow;
    final col = i % perRow;
    final inRow = min(perRow, n - row * perRow);
    final rowW = inRow * w + (inRow - 1) * bestGap;
    final x0 = (area.width - rowW) / 2 + col * (w + bestGap);
    final y0 = top + row * (h + bestRowGap);
    pos.add(Offset(x0, y0));
  }
  return BoardLayout(w, h, pos, bestGap);
}

class BoardView extends StatelessWidget {
  final List<List<int>> tubes;
  final int capacity;
  final GameTheme theme;
  final int? selected;
  final Move? hint;
  final PourAnim? pour;
  final Animation<double> pourT;
  final Animation<double> pulse;
  final Animation<double> sparkleT;
  final Set<int> sparkleIdx;
  final void Function(int) onTap;

  const BoardView({
    super.key,
    required this.tubes,
    required this.capacity,
    required this.theme,
    required this.selected,
    required this.hint,
    required this.pour,
    required this.pourT,
    required this.pulse,
    required this.sparkleT,
    required this.sparkleIdx,
    required this.onTap,
  });

  static double _ease(double x) => Curves.easeInOut.transform(x.clamp(0.0, 1.0));

  List<Layer> _baseLayers(List<int> segs) =>
      [for (final s in segs) Layer(segColor(s), 1.0, !segRevealed(s))];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final area = Size(c.maxWidth, c.maxHeight);
      final lay = computeBoardLayout(area, tubes.length, capacity);
      return AnimatedBuilder(
        animation: Listenable.merge([pourT, pulse, sparkleT]),
        builder: (context, _) => _buildBoard(lay),
      );
    });
  }

  Widget _buildBoard(BoardLayout lay) {
    final t = pourT.value;
    final PourAnim? pa = pour;
    final w = lay.w;
    final h = lay.h;

    // ---- animasyon evreleri ----
    final bool animating = pa != null;
    double approach = 0;
    double f = 0; // aktarım oranı 0..1
    if (animating) {
      if (t < 0.28) {
        approach = _ease(t / 0.28);
      } else if (t < 0.78) {
        approach = 1;
        f = _ease((t - 0.28) / 0.5);
      } else {
        approach = 1 - _ease((t - 0.78) / 0.22);
        f = 1;
      }
    }

    final children = <Widget>[];
    Widget? moving;
    Widget? stream;

    for (int i = 0; i < tubes.length; i++) {
      final bool isSrc = pa != null && i == pa.from;
      final layers = _baseLayers(tubes[i]);

      if (pa != null && i == pa.from) {
        double rem = pa.count * f;
        for (int k = layers.length - 1; k >= 0 && rem > 1e-6; k--) {
          final take = min(1.0, rem);
          layers[k] = Layer(layers[k].color, 1.0 - take, layers[k].hidden);
          rem -= take;
        }
      } else if (pa != null && i == pa.to && f > 0) {
        layers.add(Layer(pa.color, pa.count * f, false));
      }

      final bool complete = Puzzle.tubeComplete(tubes[i], capacity) && !(pa != null && i == pa.to);
      Color? glow;
      double glowAlpha = 0;
      if (selected == i) {
        glow = theme.accent;
        glowAlpha = 0.95;
      } else if (hint != null && (hint!.from == i || hint!.to == i)) {
        glow = hint!.from == i ? theme.accent : theme.accent2;
        glowAlpha = 0.45 + 0.5 * pulse.value;
      }

      final sparkle = sparkleIdx.contains(i) ? sparkleT.value : 0.0;

      if (pa != null && isSrc) {
        // Kaynak tüp: hedefin üstüne gidip eğilir.
        final tgt = lay.pos[pa.to];
        final src = lay.pos[pa.from];
        final dir = tgt.dx >= src.dx ? 1.0 : -1.0;
        final maxTilt = 0.75 + 0.3 * f;
        final lipX = tgt.dx + w / 2 - dir * w * 0.12;
        final lipY = tgt.dy - w * 0.28;
        final lipOff = Offset(dir * (w / 2 - 3) * cos(maxTilt), (w / 2 - 3) * sin(maxTilt));
        final mouthHover = Offset(lipX, lipY) - lipOff;
        final mouthHome = Offset(src.dx + w / 2, src.dy);
        final mouth = Offset.lerp(mouthHome, mouthHover, approach)!;
        final angle = dir * maxTilt * approach;
        moving = Positioned(
          left: mouth.dx - w / 2,
          top: mouth.dy,
          width: w,
          height: h,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: angle,
              alignment: Alignment.topCenter,
              child: TubeView(
                w: w,
                h: h,
                painter: TubePainter(
                  layers: layers,
                  cap: capacity,
                  palette: theme.liquids,
                  tilt: angle,
                  glow: theme.accent,
                  glowAlpha: 0.5,
                ),
              ),
            ),
          ),
        );

        // Akış çizgisi
        if (t > 0.28 && t < 0.8) {
          final alpha = min(1.0, min((t - 0.28) / 0.05, (0.8 - t) / 0.05));
          final geo = TubeGeo(w, h, capacity);
          final dstAmt = tubes[pa.to].length + pa.count * f;
          final surfaceY = tgt.dy + geo.surfaceY(dstAmt);
          final lipWorld = mouth + Offset(dir * (w / 2 - 3) * cos(angle.abs()), (w / 2 - 3) * sin(angle.abs()));
          stream = Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _StreamPainter(
                  from: lipWorld,
                  to: Offset(tgt.dx + w / 2 - dir * w * 0.05, surfaceY),
                  color: theme.liquid(pa.color),
                  alpha: alpha.clamp(0.0, 1.0),
                  width: max(4.0, w * 0.1),
                ),
              ),
            ),
          );
        }
        continue;
      }

      final pos = lay.pos[i];
      children.add(Positioned(
        left: pos.dx - lay.gap / 2,
        top: pos.dy - 22,
        width: w + lay.gap,
        height: h + 22,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: animating ? null : () => onTap(i),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.zero,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: selected == i ? -min(20.0, h * 0.13) : 0),
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                builder: (context, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
                child: TubeView(
                  w: w,
                  h: h,
                  painter: TubePainter(
                    layers: layers,
                    cap: capacity,
                    palette: theme.liquids,
                    complete: complete,
                    glow: glow,
                    glowAlpha: glowAlpha,
                    sparkle: sparkle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
    }

    if (stream != null) children.add(stream);
    if (moving != null) children.add(moving);
    return Stack(clipBehavior: Clip.none, children: children);
  }
}

class _StreamPainter extends CustomPainter {
  final Offset from;
  final Offset to;
  final Color color;
  final double alpha;
  final double width;
  _StreamPainter({
    required this.from,
    required this.to,
    required this.color,
    required this.alpha,
    required this.width,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha <= 0) return;
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(from.dx + (to.dx - from.dx) * 0.15, from.dy + (to.dy - from.dy) * 0.55, to.dx, to.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = op(color, 0.35 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 2.2
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = op(color, alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = op(Colors.white, 0.35 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 0.3
        ..strokeCap = StrokeCap.round,
    );
    // sıçrama
    canvas.drawCircle(to, width * 0.9, Paint()..color = op(color, 0.5 * alpha));
  }

  @override
  bool shouldRepaint(covariant _StreamPainter old) => true;
}
