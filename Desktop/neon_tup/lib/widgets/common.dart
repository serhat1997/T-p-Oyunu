import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/audio_service.dart';
import '../core/theme.dart';

// ----------------------------------------------------------------------
// Arka plan (uygulama kökünde bir kez kullanılır)
// ----------------------------------------------------------------------
class AppBackground extends StatefulWidget {
  final GameTheme theme;
  final Widget child;
  const AppBackground({super.key, required this.theme, required this.child});

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _Bubble {
  final double x, speed, size, phase, alpha;
  _Bubble(this.x, this.speed, this.size, this.phase, this.alpha);
}

class _AppBackgroundState extends State<AppBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final List<_Bubble> _bubbles;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
    final r = Random(11);
    _bubbles = List.generate(
      18,
      (i) => _Bubble(r.nextDouble(), 0.6 + r.nextDouble() * 1.4, 6 + r.nextDouble() * 26,
          r.nextDouble(), 0.05 + r.nextDouble() * 0.12),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: t.bg,
            ),
          ),
        ),
        RepaintBoundary(
          child: CustomPaint(
            painter: _BubblesPainter(_c, _bubbles, t.accent),
            size: Size.infinite,
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _BubblesPainter extends CustomPainter {
  final Animation<double> anim;
  final List<_Bubble> bubbles;
  final Color color;
  _BubblesPainter(this.anim, this.bubbles, this.color) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * 60; // saniye
    for (final b in bubbles) {
      final p = ((t * 0.02 * b.speed) + b.phase) % 1.0;
      final y = size.height * (1.1 - p * 1.25);
      final x = b.x * size.width + sin((p + b.phase) * pi * 4) * 14;
      final paint = Paint()
        ..color = op(color, b.alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawCircle(Offset(x, y), b.size, paint);
      canvas.drawCircle(
        Offset(x - b.size * 0.3, y - b.size * 0.3),
        b.size * 0.18,
        Paint()..color = op(Colors.white, b.alpha * 1.4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BubblesPainter old) => false;
}

// ----------------------------------------------------------------------
// Düğmeler
// ----------------------------------------------------------------------
class NeonButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final List<Color>? colors;
  final double height;
  final double fontSize;
  final bool expand;
  final Color textColor;
  final bool silent;
  final String? badge;

  const NeonButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.colors,
    this.height = 54,
    this.fontSize = 18,
    this.expand = true,
    this.textColor = Colors.white,
    this.silent = false,
    this.badge,
  });

  @override
  State<NeonButton> createState() => _NeonButtonState();
}

class _NeonButtonState extends State<NeonButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final cols = widget.colors ?? const [Color(0xFF7C4DFF), Color(0xFF00B0FF)];
    final c = enabled ? cols : [const Color(0xFF4A4A63), const Color(0xFF3A3A52)];
    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.icon != null) ...[
          Icon(widget.icon, color: widget.textColor, size: widget.fontSize + 6),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: enabled ? widget.textColor : Colors.white54,
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ],
    );

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              if (!widget.silent) {
                AudioService.I.play('click');
              }
              AudioService.I.haptic(0);
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 90),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: c),
                borderRadius: BorderRadius.circular(widget.height / 2.6),
                border: Border.all(color: op(Colors.white, 0.35), width: 1.2),
                boxShadow: enabled
                    ? [BoxShadow(color: op(c.first, 0.55), blurRadius: 16, offset: const Offset(0, 5))]
                    : null,
              ),
              child: content,
            ),
            if (widget.badge != null)
              Positioned(
                right: -4,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: kDanger,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.4),
                  ),
                  child: Text(widget.badge!,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool dot;
  final Color? color;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.dot = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.I.play('click');
        AudioService.I.haptic(0);
        onTap();
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: op(Colors.white, 0.12),
              border: Border.all(color: op(Colors.white, 0.28), width: 1.2),
            ),
            child: Icon(icon, color: color ?? Colors.white, size: size * 0.52),
          ),
          if (dot)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: kDanger,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.6),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Kartlar, çipler
// ----------------------------------------------------------------------
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? tint;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 22,
    this.tint,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tint ?? op(Colors.white, 0.09),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? op(Colors.white, 0.18), width: 1.2),
      ),
      child: child,
    );
  }
}

class CoinChip extends StatelessWidget {
  final AppState app;
  final VoidCallback? onTap;
  const CoinChip({super.key, required this.app, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: op(Colors.black, 0.35),
          border: Border.all(color: op(kGold, 0.6), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.monetization_on_rounded, color: kGold, size: 22),
            const SizedBox(width: 5),
            Text(
              '${app.coins}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(color: kOk, shape: BoxShape.circle),
                child: const Icon(Icons.add, size: 14, color: Colors.black),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class StarRow extends StatelessWidget {
  final int stars;
  final double size;
  final int max;
  const StarRow({super.key, required this.stars, this.size = 18, this.max = 3});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < max; i++)
          Icon(
            i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: i < stars ? kGold : op(Colors.white, 0.35),
          ),
      ],
    );
  }
}

class ScreenHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;

  const ScreenHeader({super.key, required this.title, this.trailing, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 0.8),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class RedDot extends StatelessWidget {
  const RedDot({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: kDanger,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.6),
        ),
      );
}

class RewardChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const RewardChip({super.key, required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 3),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Diyalog ve toast yardımcıları
// ----------------------------------------------------------------------
Future<T?> showNeonDialog<T>(
  BuildContext context, {
  required Widget child,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'dialog',
    barrierColor: op(Colors.black, 0.65),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, a1, a2) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Material(
              color: Colors.transparent,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2A2170), Color(0xFF14123F)],
                    ),
                    border: Border.all(color: op(Colors.white, 0.28), width: 1.4),
                    boxShadow: [BoxShadow(color: op(Colors.black, 0.5), blurRadius: 30)],
                  ),
                  padding: const EdgeInsets.all(20),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, sec, widget) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween<double>(begin: 0.85, end: 1.0).animate(curved), child: widget),
      );
    },
  );
}

void toast(BuildContext context, String msg, {IconData? icon, Color? color}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1E1A5A),
      duration: const Duration(milliseconds: 2200),
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 90),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: op(color ?? Colors.white, 0.5)),
      ),
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: color ?? Colors.white),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(msg, style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    ),
  );
}

/// Sağdan sola kayan + solma geçişli sayfa rotası.
Route<T> fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, a, b) => page,
    transitionsBuilder: (ctx, a, b, child) {
      final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}
