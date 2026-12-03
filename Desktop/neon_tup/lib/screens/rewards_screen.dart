import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/ad_service.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/audio_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Ödül kazanıldığında gösterilen pencere (+ isteğe bağlı "x2 için reklam izle").
Future<void> showRewardPopup(
  BuildContext context, {
  int coins = 0,
  int hints = 0,
  int undos = 0,
  bool canDouble = true,
  String? title,
}) {
  AudioService.I.play('coin');
  AudioService.I.haptic(2);
  return showNeonDialog<void>(
    context,
    child: _RewardPopup(coins: coins, hints: hints, undos: undos, canDouble: canDouble, title: title),
  );
}

class _RewardPopup extends StatefulWidget {
  final int coins;
  final int hints;
  final int undos;
  final bool canDouble;
  final String? title;
  const _RewardPopup({
    required this.coins,
    required this.hints,
    required this.undos,
    required this.canDouble,
    this.title,
  });

  @override
  State<_RewardPopup> createState() => _RewardPopupState();
}

class _RewardPopupState extends State<_RewardPopup> {
  bool _doubled = false;
  bool _busy = false;

  Future<void> _double() async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await AdService.I.showRewarded();
    if (!mounted) return;
    if (ok) {
      AppScope.read(context).addReward(coins: widget.coins, hints: widget.hints, undos: widget.undos);
      AudioService.I.play('coin');
      setState(() {
        _doubled = true;
        _busy = false;
      });
    } else {
      setState(() => _busy = false);
      toast(context, tr('ad_failed'), icon: Icons.ondemand_video_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = _doubled ? 2 : 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.3, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.elasticOut,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: const Icon(Icons.card_giftcard_rounded, size: 84, color: kGold),
        ),
        const SizedBox(height: 8),
        Text(widget.title ?? tr('reward_got'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 18,
          runSpacing: 8,
          children: [
            if (widget.coins > 0)
              RewardChip(icon: Icons.monetization_on_rounded, color: kGold, text: '+${widget.coins * m}'),
            if (widget.hints > 0)
              RewardChip(icon: Icons.lightbulb_rounded, color: const Color(0xFFFFEE58), text: '+${widget.hints * m}'),
            if (widget.undos > 0)
              RewardChip(icon: Icons.undo_rounded, color: const Color(0xFF40C4FF), text: '+${widget.undos * m}'),
          ],
        ),
        const SizedBox(height: 18),
        if (widget.canDouble && !_doubled) ...[
          NeonButton(
            label: _busy ? '...' : tr('double_reward'),
            icon: Icons.ondemand_video_rounded,
            colors: const [kGold, kGoldDark],
            textColor: Colors.black87,
            onTap: _busy ? null : _double,
          ),
          const SizedBox(height: 10),
        ],
        NeonButton(
          label: tr('great'),
          colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

// ======================================================================
// Ekran
// ======================================================================
class RewardsScreen extends StatefulWidget {
  final int initialTab;
  const RewardsScreen({super.key, this.initialTab = 0});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tc =
      TabController(length: 4, vsync: this, initialIndex: widget.initialTab.clamp(0, 3));

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Widget _tab(IconData icon, bool dot) {
    return Tab(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, size: 26),
          if (dot) const Positioned(right: -6, top: -4, child: RedDot()),
        ],
      ),
    );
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
            ScreenHeader(title: tr('rewards'), trailing: CoinChip(app: app)),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: op(Colors.black, 0.3),
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                controller: _tc,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: [th.accent2, th.accent]),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white60,
                tabs: [
                  _tab(Icons.calendar_month_rounded, app.canClaimDaily),
                  _tab(Icons.casino_rounded, app.freeSpinAvailable),
                  _tab(Icons.checklist_rounded, app.questClaimable),
                  _tab(Icons.emoji_events_rounded, app.anyAchClaimable),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                controller: _tc,
                children: const [
                  _DailyTab(),
                  _WheelTab(),
                  _QuestsTab(),
                  _AchievementsTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// 1) Günlük giriş ödülü
// ======================================================================
class _Countdown extends StatefulWidget {
  const _Countdown();

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    final d = next.difference(now);
    String two(int n) => n.toString().padLeft(2, '0');
    return Text(
      '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}',
      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2),
    );
  }
}

class _DailyTab extends StatelessWidget {
  const _DailyTab();

  Future<void> _claim(BuildContext context) async {
    final app = AppScope.read(context);
    final r = app.claimDaily();
    if (r == null) return;
    await showRewardPopup(context, coins: r.coins, hints: r.hints, undos: r.undos, title: tr('daily_reward'));
  }

  Future<void> _restore(BuildContext context) async {
    final app = AppScope.read(context);
    final ok = await AdService.I.showRewarded();
    if (!context.mounted) return;
    if (ok) {
      app.restoreStreak();
      toast(context, tr('streak_saved'), icon: Icons.local_fire_department_rounded, color: const Color(0xFFFF7043));
    } else {
      toast(context, tr('ad_failed'), icon: Icons.ondemand_video_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    final claimable = app.canClaimDaily;
    final cur = app.nextDailyIndex;
    final claimedToday = !claimable;

    Widget card(int i, {bool wide = false}) {
      final r = kDailyRewards[i];
      final bool done = claimedToday ? i <= cur : i < cur;
      final bool today = claimable && i == cur;
      final bool big = i == 6;
      final border = today ? th.accent : (done ? kOk : op(Colors.white, 0.2));
      return Expanded(
        child: Container(
          height: wide ? 96 : 112,
          margin: const EdgeInsets.all(5),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: today
                  ? [op(th.accent, 0.45), op(th.accent2, 0.35)]
                  : (big ? [op(kGold, 0.28), op(kGoldDark, 0.18)] : [op(Colors.white, 0.1), op(Colors.white, 0.05)]),
            ),
            border: Border.all(color: border, width: today ? 2.4 : 1.4),
            boxShadow: today ? [BoxShadow(color: op(th.accent, 0.5), blurRadius: 16)] : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(tr('day_n', [i + 1]),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: op(Colors.white, 0.8))),
              if (done)
                const Icon(Icons.check_circle_rounded, color: kOk, size: 34)
              else
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    if (r.coins > 0)
                      RewardChip(icon: Icons.monetization_on_rounded, color: kGold, text: '${r.coins}'),
                    if (r.hints > 0)
                      RewardChip(icon: Icons.lightbulb_rounded, color: const Color(0xFFFFEE58), text: '${r.hints}'),
                    if (r.undos > 0)
                      RewardChip(icon: Icons.undo_rounded, color: const Color(0xFF40C4FF), text: '${r.undos}'),
                  ],
                ),
              Icon(big ? Icons.redeem_rounded : Icons.card_giftcard_rounded,
                  size: 16, color: op(Colors.white, 0.5)),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_fire_department_rounded, color: Color(0xFFFF7043), size: 30),
            const SizedBox(width: 6),
            Text(
              tr('streak_days', [app.streakBroken ? 0 : app.dailyStreak]),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(children: [card(0), card(1), card(2)]),
        Row(children: [card(3), card(4), card(5)]),
        Row(children: [card(6, wide: true)]),
        const SizedBox(height: 16),
        if (claimable) ...[
          NeonButton(
            label: tr('claim_reward'),
            icon: Icons.redeem_rounded,
            height: 60,
            fontSize: 20,
            colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
            onTap: () => _claim(context),
          ),
          if (app.streakBroken) ...[
            const SizedBox(height: 12),
            GlassCard(
              borderColor: op(const Color(0xFFFF7043), 0.7),
              child: Column(
                children: [
                  Text(
                    tr('streak_broken', [app.dailyStreak]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  NeonButton(
                    label: tr('save_streak'),
                    icon: Icons.ondemand_video_rounded,
                    colors: const [Color(0xFFFF9100), Color(0xFFFF2D95)],
                    onTap: () => _restore(context),
                  ),
                ],
              ),
            ),
          ],
        ] else
          GlassCard(
            child: Column(
              children: [
                Text(tr('next_reward_in'), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const _Countdown(),
              ],
            ),
          ),
      ],
    );
  }
}

// ======================================================================
// 2) Şans çarkı
// ======================================================================
class _Slice {
  final int coins;
  final int hints;
  final int undos;
  final int weight;
  final Color color;
  const _Slice({this.coins = 0, this.hints = 0, this.undos = 0, required this.weight, required this.color});
}

const List<_Slice> _slices = [
  _Slice(coins: 20, weight: 24, color: Color(0xFF3D5AFE)),
  _Slice(hints: 1, weight: 12, color: Color(0xFFE040FB)),
  _Slice(coins: 50, weight: 18, color: Color(0xFF00B8D4)),
  _Slice(undos: 2, weight: 12, color: Color(0xFFFF2D95)),
  _Slice(coins: 30, weight: 16, color: Color(0xFF7C4DFF)),
  _Slice(hints: 2, weight: 6, color: Color(0xFFFF9100)),
  _Slice(coins: 100, weight: 8, color: Color(0xFF00C853)),
  _Slice(coins: 200, weight: 4, color: Color(0xFFFFC83D)),
];

class _WheelTab extends StatefulWidget {
  const _WheelTab();

  @override
  State<_WheelTab> createState() => _WheelTabState();
}

class _WheelTabState extends State<_WheelTab> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4300));
  double _from = 0;
  double _to = 0;
  double _rot = 0;
  bool _spinning = false;
  final Random _rnd = Random();

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      final v = Curves.easeOutCubic.transform(_c.value);
      setState(() => _rot = _from + (_to - _from) * v);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int _pick() {
    final total = _slices.fold<int>(0, (a, s) => a + s.weight);
    int r = _rnd.nextInt(total);
    for (int i = 0; i < _slices.length; i++) {
      r -= _slices[i].weight;
      if (r < 0) return i;
    }
    return 0;
  }

  Future<void> _spin({required bool extra}) async {
    if (_spinning) return;
    final app = AppScope.read(context);
    if (extra) {
      final ok = await AdService.I.showRewarded();
      if (!mounted) return;
      if (!ok) {
        toast(context, tr('ad_failed'), icon: Icons.ondemand_video_rounded);
        return;
      }
    }
    app.consumeSpin(extra: extra);
    final idx = _pick();
    final seg = 2 * pi / _slices.length;
    // İşaretçi tepede (-pi/2). Dilim k'nın merkezi: k*seg + seg/2 (tepeden saat yönünde).
    final center = idx * seg + seg / 2;
    final jitter = (_rnd.nextDouble() - 0.5) * seg * 0.6;
    final base = _rot - (_rot % (2 * pi));
    _from = _rot;
    _to = base + 2 * pi * 6 + (2 * pi - center) + jitter;
    setState(() => _spinning = true);
    AudioService.I.play('spin');
    await _c.forward(from: 0);
    if (!mounted) return;
    setState(() => _spinning = false);
    final s = _slices[idx];
    app.addReward(coins: s.coins, hints: s.hints, undos: s.undos);
    await showRewardPopup(context, coins: s.coins, hints: s.hints, undos: s.undos, canDouble: false, title: tr('wheel_win'));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    final free = app.freeSpinAvailable;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Center(
          child: SizedBox(
            width: 300,
            height: 320,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  top: 24,
                  child: SizedBox(
                    width: 280,
                    height: 280,
                    child: CustomPaint(painter: _WheelPainter(_rot, th.accent)),
                  ),
                ),
                const Positioned(
                  top: 0,
                  child: Icon(Icons.arrow_drop_down_rounded, size: 64, color: kGold),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (free)
          NeonButton(
            label: tr('spin_free'),
            icon: Icons.casino_rounded,
            height: 60,
            fontSize: 20,
            colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
            onTap: _spinning ? null : () => _spin(extra: false),
          )
        else ...[
          NeonButton(
            label: tr('spin_ad', [app.extraSpinsLeft]),
            icon: Icons.ondemand_video_rounded,
            height: 56,
            colors: const [kGold, kGoldDark],
            textColor: Colors.black87,
            onTap: (_spinning || app.extraSpinsLeft <= 0) ? null : () => _spin(extra: true),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              children: [
                Text(tr('next_free_spin'), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                const _Countdown(),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  final double rot;
  final Color accent;
  _WheelPainter(this.rot, this.accent);

  void _text(Canvas canvas, String s, Offset c, double size, Color color,
      {IconData? icon, bool bold = true}) {
    final span = icon != null
        ? TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: color),
          )
        : TextSpan(
            text: s,
            style: TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w900 : FontWeight.w600),
          );
    final tp = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final R = size.width / 2 - 6;
    final seg = 2 * pi / _slices.length;

    canvas.drawCircle(c, R + 6, Paint()..color = op(accent, 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rot);
    for (int i = 0; i < _slices.length; i++) {
      final s = _slices[i];
      final start = -pi / 2 + i * seg;
      final rect = Rect.fromCircle(center: Offset.zero, radius: R);
      canvas.drawArc(rect, start, seg, true, Paint()..color = s.color);
      canvas.drawArc(
        rect,
        start,
        seg,
        true,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = op(Colors.white, 0.6),
      );
      // etiket
      final mid = start + seg / 2;
      canvas.save();
      canvas.rotate(mid);
      canvas.translate(R * 0.66, 0);
      canvas.rotate(pi / 2);
      if (s.coins > 0) {
        _text(canvas, '', const Offset(0, -12), 22, kGold, icon: Icons.monetization_on_rounded);
        _text(canvas, '${s.coins}', const Offset(0, 12), 19, Colors.white);
      } else if (s.hints > 0) {
        _text(canvas, '', const Offset(0, -12), 22, const Color(0xFFFFEE58), icon: Icons.lightbulb_rounded);
        _text(canvas, 'x${s.hints}', const Offset(0, 12), 19, Colors.white);
      } else {
        _text(canvas, '', const Offset(0, -12), 22, Colors.white, icon: Icons.undo_rounded);
        _text(canvas, 'x${s.undos}', const Offset(0, 12), 19, Colors.white);
      }
      canvas.restore();
    }
    canvas.restore();

    // dış halka + göbek
    canvas.drawCircle(
      c,
      R,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = op(Colors.white, 0.9),
    );
    canvas.drawCircle(c, 26, Paint()..color = const Color(0xFF1A1050));
    canvas.drawCircle(
      c,
      26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = kGold,
    );
    _text(canvas, '', c, 26, kGold, icon: Icons.star_rounded);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.rot != rot;
}

// ======================================================================
// 3) Günlük görevler
// ======================================================================
class _QuestsTab extends StatelessWidget {
  const _QuestsTab();

  String _title(QuestType t, int target) {
    switch (t) {
      case QuestType.win:
        return tr('quest_win', [target]);
      case QuestType.stars:
        return tr('quest_stars', [target]);
      case QuestType.pours:
        return tr('quest_pours', [target]);
      case QuestType.daily:
        return tr('quest_daily');
      case QuestType.spin:
        return tr('quest_spin');
    }
  }

  IconData _icon(QuestType t) {
    switch (t) {
      case QuestType.win:
        return Icons.flag_rounded;
      case QuestType.stars:
        return Icons.star_rounded;
      case QuestType.pours:
        return Icons.science_rounded;
      case QuestType.daily:
        return Icons.bolt_rounded;
      case QuestType.spin:
        return Icons.casino_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text(tr('quests_hint'),
            textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        for (int i = 0; i < app.questTypes.length; i++) ...[
          _QuestCard(
            icon: _icon(app.questType(i)),
            title: _title(app.questType(i), app.questTargets[i]),
            progress: app.questProgress[i],
            target: app.questTargets[i],
            reward: AppState.questRewardFor(app.questType(i)),
            claimed: app.questClaimed[i] == 1,
            color: th.accent,
            onClaim: () async {
              final r = app.claimQuest(i);
              if (r > 0) await showRewardPopup(context, coins: r, title: tr('quest_done'));
            },
          ),
          const SizedBox(height: 10),
        ],
        GlassCard(
          tint: op(kGold, 0.12),
          borderColor: op(kGold, 0.6),
          child: Row(
            children: [
              const Icon(Icons.redeem_rounded, color: kGold, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('quest_bonus'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    const SizedBox(height: 4),
                    const Row(
                      children: [
                        RewardChip(icon: Icons.monetization_on_rounded, color: kGold, text: '80'),
                        SizedBox(width: 14),
                        RewardChip(icon: Icons.lightbulb_rounded, color: Color(0xFFFFEE58), text: '1'),
                      ],
                    ),
                  ],
                ),
              ),
              if (app.questBonusClaimed)
                const Icon(Icons.check_circle_rounded, color: kOk, size: 34)
              else
                SizedBox(
                  width: 96,
                  child: NeonButton(
                    label: tr('claim'),
                    height: 42,
                    fontSize: 14,
                    colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
                    onTap: app.allQuestsClaimed
                        ? () async {
                            if (app.claimQuestBonus()) {
                              await showRewardPopup(context, coins: 80, hints: 1, title: tr('quest_done'));
                            }
                          }
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuestCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final int progress;
  final int target;
  final int reward;
  final bool claimed;
  final Color color;
  final VoidCallback onClaim;

  const _QuestCard({
    required this.icon,
    required this.title,
    required this.progress,
    required this.target,
    required this.reward,
    required this.claimed,
    required this.color,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final done = progress >= target;
    return GlassCard(
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, color: op(color, 0.2), border: Border.all(color: color)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    minHeight: 9,
                    value: (progress / target).clamp(0.0, 1.0),
                    backgroundColor: Colors.white12,
                    valueColor: AlwaysStoppedAnimation<Color>(done ? kOk : color),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text('$progress / $target', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    const Spacer(),
                    RewardChip(icon: Icons.monetization_on_rounded, color: kGold, text: '$reward'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (claimed)
            const Icon(Icons.check_circle_rounded, color: kOk, size: 34)
          else
            SizedBox(
              width: 82,
              child: NeonButton(
                label: tr('claim'),
                height: 40,
                fontSize: 13,
                colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
                onTap: done ? onClaim : null,
              ),
            ),
        ],
      ),
    );
  }
}

// ======================================================================
// 4) Başarımlar
// ======================================================================
class _AchievementsTab extends StatelessWidget {
  const _AchievementsTab();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: AppState.achievements.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final a = AppState.achievements[i];
        final prog = a.progress(app);
        final claimed = app.achClaimed.contains(a.id);
        final can = app.achClaimable(a);
        return GlassCard(
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: op(claimed ? kOk : kGold, 0.2),
                  border: Border.all(color: claimed ? kOk : kGold),
                ),
                child: Icon(Icons.emoji_events_rounded, color: claimed ? kOk : kGold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr(a.titleKey, [a.target]), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        minHeight: 9,
                        value: (prog / a.target).clamp(0.0, 1.0),
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(prog >= a.target ? kOk : th.accent),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text('${min(prog, a.target)} / ${a.target}',
                            style: const TextStyle(fontSize: 12, color: Colors.white70)),
                        const Spacer(),
                        RewardChip(icon: Icons.monetization_on_rounded, color: kGold, text: '${a.reward}'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (claimed)
                const Icon(Icons.check_circle_rounded, color: kOk, size: 34)
              else
                SizedBox(
                  width: 82,
                  child: NeonButton(
                    label: tr('claim'),
                    height: 40,
                    fontSize: 13,
                    colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
                    onTap: can
                        ? () async {
                            if (app.claimAchievement(a)) {
                              await showRewardPopup(context, coins: a.reward, title: tr('ach_unlocked'));
                            }
                          }
                        : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
