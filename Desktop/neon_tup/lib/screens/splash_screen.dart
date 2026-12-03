import 'package:flutter/material.dart';

import '../core/ad_service.dart';
import '../core/app_scope.dart';
import '../core/audio_service.dart';
import '../core/iap_service.dart';
import '../core/l10n.dart';
import '../widgets/common.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _boot();
    }
  }

  Future<void> _boot() async {
    final app = AppScope.read(context);
    final started = DateTime.now();
    await AudioService.I.init();
    // Reklam ve satın alma servisleri arka planda başlar; açılışı beklemez.
    AdService.I.init(app);
    IapService.I.init(app);
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < 1900) {
      await Future<void>.delayed(Duration(milliseconds: 1900 - elapsed));
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(fadeRoute(const HomeScreen()));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeOutBack.transform(_c.value.clamp(0.0, 1.0));
            return Opacity(
              opacity: _c.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.7 + 0.3 * t,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ShaderMask(
                      shaderCallback: (r) => LinearGradient(
                        colors: [app.theme.accent, app.theme.accent2],
                      ).createShader(r),
                      child: const Text(
                        'NEON TÜP',
                        style: TextStyle(
                          fontSize: 46,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('tagline').toUpperCase(),
                      style: const TextStyle(
                        fontSize: 13,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      width: 150,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: _c.value,
                          backgroundColor: Colors.white12,
                          valueColor: AlwaysStoppedAnimation<Color>(app.theme.accent),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
