import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/audio_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../logic/level_gen.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/common.dart';
import 'game_screen.dart';

const double _rowH = 104;

double _xFor(int n, double width) => sin(n * 0.85) * width * 0.27;

class LevelMapScreen extends StatefulWidget {
  const LevelMapScreen({super.key});

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen> with SingleTickerProviderStateMixin {
  late final ScrollController _sc;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    final app = AppScope.read(context);
    _sc = ScrollController(initialScrollOffset: max(0.0, (app.level - 3) * _rowH));
  }

  @override
  void dispose() {
    _pulse.dispose();
    _sc.dispose();
    super.dispose();
  }

  void _open(int n) {
    final app = AppScope.read(context);
    if (n > app.level) {
      AudioService.I.play('error');
      toast(context, tr('level_locked'), icon: Icons.lock_rounded);
      return;
    }
    Navigator.of(context).push(fadeRoute(GameScreen(levelNum: n)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: tr('levels'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, color: kGold, size: 22),
                  const SizedBox(width: 3),
                  Text('${app.totalStars}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  const SizedBox(width: 10),
                  CoinChip(app: app),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final width = c.maxWidth;
                  return ListView.builder(
                    controller: _sc,
                    reverse: true,
                    itemExtent: _rowH,
                    itemCount: app.level + 30,
                    itemBuilder: (context, index) {
                      final n = index + 1;
                      return _LevelRow(
                        n: n,
                        width: width,
                        current: app.level,
                        stars: app.starsFor(n),
                        theme: th,
                        pulse: _pulse,
                        onTap: () => _open(n),
                      );
                    },
                  );
                },
              ),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  final int n;
  final double width;
  final int current;
  final int stars;
  final GameTheme theme;
  final Animation<double> pulse;
  final VoidCallback onTap;

  const _LevelRow({
    required this.n,
    required this.width,
    required this.current,
    required this.stars,
    required this.theme,
    required this.pulse,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final spec = specForLevel(n);
    final isCurrent = n == current;
    final locked = n > current;
    final done = n < current && stars > 0;
    final boss = spec.boss;
    final x = _xFor(n, width);
    final size = boss ? 78.0 : 64.0;

    final List<Color> grad;
    if (locked) {
      grad = const [Color(0xFF4A4A6A), Color(0xFF34344F)];
    } else if (boss) {
      grad = const [Color(0xFFFFC83D), Color(0xFFFF2D95)];
    } else if (isCurrent) {
      grad = [theme.accent, theme.accent2];
    } else {
      grad = const [Color(0xFF00E676), Color(0xFF00B8D4)];
    }

    IconData? tag;
    if (spec.mystery) {
      tag = Icons.help_outline_rounded;
    } else if (spec.hard) {
      tag = Icons.local_fire_department_rounded;
    }

    Widget bubble = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: grad, begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: op(Colors.white, locked ? 0.2 : 0.7), width: 2.2),
        boxShadow: locked ? null : [BoxShadow(color: op(grad.first, 0.6), blurRadius: 16)],
      ),
      child: Center(
        child: locked
            ? const Icon(Icons.lock_rounded, color: Colors.white54, size: 26)
            : (boss && !done && !isCurrent)
                ? const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 34)
                : Text(
                    '$n',
                    style: TextStyle(
                      fontSize: boss ? 28 : 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      shadows: const [Shadow(color: Colors.black38, blurRadius: 4)],
                    ),
                  ),
      ),
    );

    if (isCurrent) {
      bubble = AnimatedBuilder(
        animation: pulse,
        builder: (context, child) => Transform.scale(scale: 1.0 + 0.09 * pulse.value, child: child),
        child: bubble,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: _PathPainter(n: n, width: width, color: op(Colors.white, 0.22), doneColor: op(const Color(0xFF00E676), 0.6), current: current),
        child: SizedBox(
          width: width,
          height: _rowH,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(x, -6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        bubble,
                        if (tag != null && !done)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: spec.mystery ? const Color(0xFF7C4DFF) : const Color(0xFFFF7043),
                                border: Border.all(color: Colors.white, width: 1.3),
                              ),
                              child: Icon(tag, size: 14, color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    if (done) StarRow(stars: stars, size: 16) else const SizedBox(height: 16),
                  ],
                ),
              ),
              if ((n - 1) % 10 == 0)
                Positioned(
                  left: x > 0 ? 14 : null,
                  right: x > 0 ? null : 14,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: op(Colors.black, 0.35),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: op(theme.accent, 0.6)),
                    ),
                    child: Text(
                      tr('world_${((n - 1) ~/ 10) % 5}', [((n - 1) ~/ 10) + 1]),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  final int n;
  final double width;
  final Color color;
  final Color doneColor;
  final int current;
  _PathPainter({
    required this.n,
    required this.width,
    required this.color,
    required this.doneColor,
    required this.current,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = width / 2;
    final x = cx + _xFor(n, width);
    final xUp = cx + _xFor(n + 1, width);
    final xDown = cx + _xFor(n - 1, width);
    final y = size.height / 2 - 6;
    final paint = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // üst yarı: n -> n+1
    paint.color = n < current ? doneColor : color;
    final up = Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(x, 0, (x + xUp) / 2, 0);
    canvas.drawPath(up, paint);
    // alt yarı: n-1 -> n
    if (n > 1) {
      paint.color = (n - 1) < current ? doneColor : color;
      final down = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x, size.height, (x + xDown) / 2, size.height);
      canvas.drawPath(down, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PathPainter old) => old.current != current || old.width != width;
}
