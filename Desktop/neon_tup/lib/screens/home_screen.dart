import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/audio_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/common.dart';
import '../widgets/tube_painter.dart';
import 'game_screen.dart';
import 'how_to_play.dart';
import 'level_map_screen.dart';
import 'rewards_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  static bool _autoOpenedRewards = false;

  late final AnimationController _bob =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstRun());
  }

  Future<void> _firstRun() async {
    if (!mounted) return;
    final app = AppScope.read(context);
    AudioService.I.startMusic();
    if (!app.tutorialSeen) {
      app.setTutorialSeen();
      await showHowToPlay(context);
      return;
    }
    // Günlük ödül hazırsa gün başında bir kez otomatik aç: güçlü bir alışkanlık tetikleyicisi.
    if (!_autoOpenedRewards && app.canClaimDaily && mounted) {
      _autoOpenedRewards = true;
      Navigator.of(context).push(fadeRoute(const RewardsScreen(initialTab: 0)));
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  void _play() {
    final app = AppScope.read(context);
    Navigator.of(context).push(fadeRoute(GameScreen(levelNum: app.level)));
  }

  void _daily() {
    final app = AppScope.read(context);
    if (app.dailyChallengeDone) {
      toast(context, tr('daily_done_toast'), icon: Icons.check_circle_rounded, color: kOk);
      return;
    }
    Navigator.of(context).push(fadeRoute(const GameScreen(levelNum: 0, daily: true)));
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(fadeRoute(const RewardsScreen(initialTab: 0))),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        color: op(Colors.black, 0.35),
                        border: Border.all(color: op(const Color(0xFFFF7043), 0.7), width: 1.2),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF7043), size: 22),
                          const SizedBox(width: 4),
                          Text(
                            app.streakBroken ? '0' : '${app.dailyStreak}',
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  CoinChip(
                    app: app,
                    onTap: () => Navigator.of(context).push(fadeRoute(const ShopScreen())),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ShaderMask(
                        shaderCallback: (r) => LinearGradient(colors: [th.accent, th.accent2]).createShader(r),
                        child: const Text(
                          'NEON TÜP',
                          style: TextStyle(
                            fontSize: 50,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr('tagline').toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          letterSpacing: 3,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 26),
                      _HeroTubes(anim: _bob, theme: th),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  NeonButton(
                    label: tr('play_level', [app.level]),
                    icon: Icons.play_arrow_rounded,
                    height: 66,
                    fontSize: 22,
                    colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
                    onTap: _play,
                  ),
                  const SizedBox(height: 12),
                  NeonButton(
                    label: tr('daily_challenge'),
                    icon: Icons.bolt_rounded,
                    height: 54,
                    fontSize: 17,
                    colors: const [Color(0xFFFF9100), Color(0xFFFF2D95)],
                    badge: app.dailyChallengeDone ? null : '!',
                    onTap: _daily,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: NeonButton(
                          label: tr('levels'),
                          icon: Icons.map_rounded,
                          height: 50,
                          fontSize: 15,
                          colors: const [Color(0xFF7C4DFF), Color(0xFF5C6BC0)],
                          onTap: () => Navigator.of(context).push(fadeRoute(const LevelMapScreen())),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: NeonButton(
                          label: tr('rewards'),
                          icon: Icons.card_giftcard_rounded,
                          height: 50,
                          fontSize: 15,
                          colors: const [Color(0xFFE040FB), Color(0xFF7C4DFF)],
                          badge: app.rewardsBadge ? '!' : null,
                          onTap: () => Navigator.of(context).push(fadeRoute(const RewardsScreen())),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      RoundIconButton(
                        icon: Icons.storefront_rounded,
                        onTap: () => Navigator.of(context).push(fadeRoute(const ShopScreen())),
                      ),
                      const SizedBox(width: 16),
                      RoundIconButton(
                        icon: Icons.help_outline_rounded,
                        onTap: () => showHowToPlay(context),
                      ),
                      const SizedBox(width: 16),
                      RoundIconButton(
                        icon: Icons.settings_rounded,
                        onTap: () => Navigator.of(context).push(fadeRoute(const SettingsScreen())),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }
}

/// Ana menüdeki süslü, hafifçe sallanan üç tüp.
class _HeroTubes extends StatelessWidget {
  final Animation<double> anim;
  final GameTheme theme;
  const _HeroTubes({required this.anim, required this.theme});

  static const List<List<int>> _sets = [
    [0, 6, 8, 2],
    [4, 9, 1, 6],
    [7, 3, 10, 5],
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: anim,
      builder: (context, _) {
        final t = anim.value * 2 * pi;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Transform.translate(
                  offset: Offset(0, sin(t + i * 1.7) * 7),
                  child: Transform.rotate(
                    angle: sin(t + i * 1.7) * 0.05,
                    child: TubeView(
                      w: 62,
                      h: 168,
                      painter: TubePainter(
                        layers: [for (final c in _sets[i]) Layer(c, 1.0, false)],
                        cap: 4,
                        palette: theme.liquids,
                        glow: i == 1 ? theme.accent : null,
                        glowAlpha: 0.35,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
