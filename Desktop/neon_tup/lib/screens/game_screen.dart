import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../core/ad_service.dart';
import '../core/app_scope.dart';
import '../core/audio_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../logic/level_gen.dart';
import '../logic/puzzle.dart';
import '../logic/solver.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/board_view.dart';
import '../widgets/common.dart';
import '../widgets/confetti.dart';

class _Snap {
  final List<List<int>> tubes;
  final int moves;
  const _Snap(this.tubes, this.moves);
}

class GameScreen extends StatefulWidget {
  final int levelNum;
  final bool daily;
  const GameScreen({super.key, required this.levelNum, this.daily = false});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  Level? _level;
  List<List<int>> _tubes = <List<int>>[];
  final List<_Snap> _history = <_Snap>[];
  int _moves = 0;
  int _pours = 0;
  int? _selected;
  PourAnim? _anim;
  Move? _hint;
  bool _busy = false;
  bool _won = false;
  bool _extraTube = false;
  Set<int> _sparkleIdx = <int>{};

  late final AnimationController _pourC =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  late final AnimationController _sparkle =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 750));

  int get _cap => _level?.capacity ?? 4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _pourC.dispose();
    _pulse.dispose();
    _sparkle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // İlk kare çizilsin (yükleniyor göstergesi) sonra seviyeyi üret.
    await Future<void>.delayed(const Duration(milliseconds: 40));
    if (!mounted) return;
    final lv = widget.daily ? generateDaily(DateTime.now()) : generateLevel(widget.levelNum);
    setState(() {
      _level = lv;
      _tubes = Puzzle.copy(lv.tubes);
    });
    _autoHintForTutorial();
  }

  void _autoHintForTutorial() {
    if (widget.daily || widget.levelNum != 1 || _moves >= 5 || _level == null) return;
    final m = Solver.hint(_tubes, _cap);
    if (m != null && mounted) setState(() => _hint = m);
  }

  // ------------------------------------------------------------------
  // Oyun akışı
  // ------------------------------------------------------------------
  void _onTapTube(int i) {
    if (_busy || _won || _level == null) return;
    final t = _tubes[i];
    if (_selected == null) {
      if (t.isEmpty) return;
      setState(() {
        _selected = i;
        if (!(widget.levelNum == 1 && !widget.daily)) _hint = null;
      });
      AudioService.I.play('select');
      AudioService.I.haptic(0);
      return;
    }
    final from = _selected!;
    if (from == i) {
      setState(() => _selected = null);
      AudioService.I.play('tap');
      return;
    }
    if (Puzzle.canPour(_tubes, from, i, _cap)) {
      _doMove(from, i);
    } else {
      AudioService.I.play('error');
      AudioService.I.haptic(1);
      setState(() => _selected = t.isNotEmpty ? i : null);
    }
  }

  Future<void> _doMove(int a, int b) async {
    final cap = _cap;
    final count = Puzzle.pourCount(_tubes, a, b, cap);
    if (count == 0) return;
    final color = segColor(_tubes[a].last);
    _history.add(_Snap(Puzzle.copy(_tubes), _moves));
    setState(() {
      _busy = true;
      _selected = null;
      _hint = null;
      _sparkleIdx = <int>{};
      _anim = PourAnim(a, b, count, color);
    });
    AudioService.I.play('pour');
    AudioService.I.haptic(1);
    _pourC.duration = Duration(milliseconds: 640 + 130 * count);
    try {
      await _pourC.forward(from: 0);
    } catch (_) {}
    if (!mounted) return;

    final before = <int>{
      for (int i = 0; i < _tubes.length; i++)
        if (Puzzle.tubeComplete(_tubes[i], cap)) i
    };
    Puzzle.pour(_tubes, a, b, cap);
    _moves++;
    _pours++;
    final newly = <int>{
      for (int i = 0; i < _tubes.length; i++)
        if (Puzzle.tubeComplete(_tubes[i], cap) && !before.contains(i)) i
    };
    setState(() {
      _anim = null;
      _busy = false;
      _sparkleIdx = newly;
    });
    _pourC.value = 0;
    if (newly.isNotEmpty) {
      AudioService.I.play('complete');
      AudioService.I.haptic(2);
      _sparkle.forward(from: 0);
    }
    if (Puzzle.isSolved(_tubes, cap)) {
      _onWin();
      return;
    }
    if (!Puzzle.hasMoves(_tubes, cap)) {
      _onStuck();
      return;
    }
    _autoHintForTutorial();
  }

  void _restart() {
    final lv = _level;
    if (lv == null) return;
    setState(() {
      _tubes = Puzzle.copy(lv.tubes);
      _history.clear();
      _moves = 0;
      _pours = 0;
      _selected = null;
      _hint = null;
      _busy = false;
      _won = false;
      _extraTube = false;
      _anim = null;
      _sparkleIdx = <int>{};
    });
    _pourC.value = 0;
    AudioService.I.play('tap');
    _autoHintForTutorial();
  }

  // ------------------------------------------------------------------
  // Yardımcı eylemler
  // ------------------------------------------------------------------
  Future<bool> _watchAd() async {
    final ok = await AdService.I.showRewarded();
    if (!ok && mounted) {
      toast(context, tr('ad_failed'), icon: Icons.ondemand_video_rounded);
    }
    return ok;
  }

  Future<String?> _offerDialog({
    required String title,
    required String desc,
    required IconData icon,
    required int cost,
  }) {
    return showNeonDialog<String>(
      context,
      child: Builder(builder: (ctx) {
        final app = AppScope.of(ctx);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: op(kGold, 0.18),
                border: Border.all(color: kGold, width: 2),
              ),
              child: Icon(icon, size: 40, color: kGold),
            ),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 18),
            NeonButton(
              label: tr('watch_ad'),
              icon: Icons.ondemand_video_rounded,
              colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
              onTap: () => Navigator.of(ctx).pop('ad'),
            ),
            const SizedBox(height: 10),
            NeonButton(
              label: tr('buy_with_coins', [cost]),
              icon: Icons.monetization_on_rounded,
              colors: const [kGold, kGoldDark],
              textColor: Colors.black87,
              onTap: app.coins >= cost ? () => Navigator.of(ctx).pop('coins') : null,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(tr('cancel'), style: const TextStyle(color: Colors.white60)),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _undo() async {
    if (_busy || _won || _level == null) return;
    final app = AppScope.read(context);
    if (_history.isEmpty) {
      toast(context, tr('nothing_to_undo'), icon: Icons.undo_rounded);
      return;
    }
    if (app.undos <= 0) {
      final r = await _offerDialog(
        title: tr('out_of_undo'),
        desc: tr('refill_desc', [Config.undoPackQty]),
        icon: Icons.undo_rounded,
        cost: Config.undoPackCost,
      );
      if (!mounted) return;
      if (r == 'ad') {
        if (await _watchAd() && mounted) {
          app.addReward(undos: Config.undoPackQty);
        }
      } else if (r == 'coins') {
        if (app.spendCoins(Config.undoPackCost)) app.addReward(undos: Config.undoPackQty);
      }
      return;
    }
    app.useUndo();
    final s = _history.removeLast();
    setState(() {
      _tubes = Puzzle.copy(s.tubes);
      _moves = s.moves;
      _selected = null;
      _hint = null;
      _sparkleIdx = <int>{};
    });
    AudioService.I.play('tap');
    AudioService.I.haptic(1);
  }

  Future<void> _useHint() async {
    if (_busy || _won || _level == null) return;
    final app = AppScope.read(context);
    if (app.hints <= 0) {
      final r = await _offerDialog(
        title: tr('out_of_hint'),
        desc: tr('refill_desc_hint', [Config.hintPackQty]),
        icon: Icons.lightbulb_rounded,
        cost: Config.hintPackCost,
      );
      if (!mounted) return;
      if (r == 'ad') {
        if (await _watchAd() && mounted) {
          app.addReward(hints: Config.hintPackQty);
        }
      } else if (r == 'coins') {
        if (app.spendCoins(Config.hintPackCost)) app.addReward(hints: Config.hintPackQty);
      }
      return;
    }
    final m = Solver.hint(_tubes, _cap);
    if (m == null) {
      toast(context, tr('no_moves_left'), icon: Icons.block_rounded);
      return;
    }
    app.useHint();
    setState(() {
      _hint = m;
      _selected = null;
    });
    AudioService.I.play('star');
    AudioService.I.haptic(1);
  }

  Future<void> _addTube() async {
    if (_busy || _won || _level == null) return;
    if (_extraTube) {
      toast(context, tr('tube_already'), icon: Icons.info_outline_rounded);
      return;
    }
    final app = AppScope.read(context);
    final r = await _offerDialog(
      title: tr('add_tube'),
      desc: tr('add_tube_desc'),
      icon: Icons.add_circle_rounded,
      cost: Config.addTubeCost,
    );
    if (!mounted || r == null) return;
    bool ok = false;
    if (r == 'ad') {
      ok = await _watchAd();
    } else if (r == 'coins') {
      ok = app.spendCoins(Config.addTubeCost);
    }
    if (!ok || !mounted) return;
    _grantTube();
  }

  void _grantTube() {
    setState(() {
      _tubes.add(<int>[]);
      _extraTube = true;
      _history.clear(); // tüp eklendikten sonra eski kayıtlara dönülemez
      _selected = null;
      _hint = null;
    });
    AudioService.I.play('coin');
    AudioService.I.haptic(2);
  }

  // ------------------------------------------------------------------
  // Kazanma / takılma / duraklatma
  // ------------------------------------------------------------------
  int _starsFor() {
    final par = _level?.par ?? 1;
    if (_moves <= (par * 1.25).ceil()) return 3;
    if (_moves <= (par * 1.8).ceil()) return 2;
    return 1;
  }

  Future<void> _onWin() async {
    final app = AppScope.read(context);
    setState(() {
      _won = true;
      _busy = true;
      _selected = null;
      _hint = null;
    });
    final stars = _starsFor();
    int reward;
    if (widget.daily) {
      reward = app.completeDaily(pours: _pours);
    } else {
      reward = app.completeLevel(levelNum: widget.levelNum, starsEarned: stars, pours: _pours);
    }
    AudioService.I.play('win');
    AudioService.I.haptic(3);
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    final res = await showNeonDialog<String>(
      context,
      dismissible: false,
      child: _WinPanel(
        daily: widget.daily,
        levelNum: widget.levelNum,
        stars: stars,
        moves: _moves,
        par: _level?.par ?? 0,
        reward: reward,
        boss: _level?.spec.boss ?? false,
      ),
    );
    if (!mounted) return;
    if (res == 'next' && !widget.daily) {
      await AdService.I.maybeShowInterstitial(widget.levelNum);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(fadeRoute(GameScreen(levelNum: widget.levelNum + 1)));
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _onStuck() async {
    setState(() => _busy = true);
    AudioService.I.play('error');
    AudioService.I.haptic(2);
    final res = await showNeonDialog<String>(
      context,
      dismissible: false,
      child: Builder(builder: (ctx) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sentiment_dissatisfied_rounded, size: 56, color: kGold),
            const SizedBox(height: 10),
            Text(tr('stuck_title'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(tr('stuck_desc'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 18),
            if (_history.isNotEmpty)
              NeonButton(
                label: tr('undo_free'),
                icon: Icons.undo_rounded,
                colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
                onTap: () => Navigator.of(ctx).pop('undo'),
              ),
            if (_history.isNotEmpty) const SizedBox(height: 10),
            if (!_extraTube)
              NeonButton(
                label: tr('add_tube_ad'),
                icon: Icons.ondemand_video_rounded,
                colors: const [Color(0xFF7C4DFF), Color(0xFF00B0FF)],
                onTap: () => Navigator.of(ctx).pop('tube'),
              ),
            if (!_extraTube) const SizedBox(height: 10),
            NeonButton(
              label: tr('restart'),
              icon: Icons.refresh_rounded,
              colors: const [Color(0xFFFF9100), Color(0xFFFF2D95)],
              onTap: () => Navigator.of(ctx).pop('restart'),
            ),
          ],
        );
      }),
    );
    if (!mounted) return;
    if (res == 'undo' && _history.isNotEmpty) {
      final s = _history.removeLast();
      setState(() {
        _tubes = Puzzle.copy(s.tubes);
        _moves = s.moves;
        _busy = false;
        _selected = null;
      });
    } else if (res == 'tube') {
      final ok = await _watchAd();
      if (!mounted) return;
      if (ok) {
        _grantTube();
        setState(() => _busy = false);
      } else {
        _onStuck();
      }
    } else {
      _restart();
    }
  }

  Future<void> _pause() async {
    if (_busy && !_won && _anim != null) return;
    final res = await showNeonDialog<String>(
      context,
      child: Builder(builder: (ctx) {
        final app = AppScope.of(ctx);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('paused'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 1)),
            const SizedBox(height: 16),
            NeonButton(
              label: tr('resume'),
              icon: Icons.play_arrow_rounded,
              colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
              onTap: () => Navigator.of(ctx).pop('resume'),
            ),
            const SizedBox(height: 10),
            NeonButton(
              label: tr('restart'),
              icon: Icons.refresh_rounded,
              colors: const [Color(0xFFFF9100), Color(0xFFFF2D95)],
              onTap: () => Navigator.of(ctx).pop('restart'),
            ),
            const SizedBox(height: 10),
            NeonButton(
              label: tr('home'),
              icon: Icons.home_rounded,
              colors: const [Color(0xFF7C4DFF), Color(0xFF5C6BC0)],
              onTap: () => Navigator.of(ctx).pop('home'),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ToggleIcon(
                  icon: app.sfx ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  on: app.sfx,
                  onTap: () => app.setSfx(!app.sfx),
                ),
                const SizedBox(width: 14),
                _ToggleIcon(
                  icon: app.music ? Icons.music_note_rounded : Icons.music_off_rounded,
                  on: app.music,
                  onTap: () => app.setMusic(!app.music),
                ),
                const SizedBox(width: 14),
                _ToggleIcon(
                  icon: Icons.vibration_rounded,
                  on: app.haptics,
                  onTap: () => app.setHaptics(!app.haptics),
                ),
              ],
            ),
          ],
        );
      }),
    );
    if (!mounted) return;
    if (res == 'restart') {
      _restart();
    } else if (res == 'home') {
      Navigator.of(context).pop();
    }
  }

  // ------------------------------------------------------------------
  // Arayüz
  // ------------------------------------------------------------------
  String? _coach() {
    if (widget.daily || widget.levelNum > 2 || _moves >= 6 || _won) return null;
    return _selected == null ? tr('coach_1') : tr('coach_2');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final th = app.theme;
    final lv = _level;
    final coach = _coach();

    String title;
    if (widget.daily) {
      title = tr('daily_challenge');
    } else {
      title = tr('level_n', [widget.levelNum]);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: Row(
                    children: [
                      RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              title,
                              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  tr('moves_n', [_moves]),
                                  style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w700),
                                ),
                                if (lv != null && lv.spec.mystery) _tag(tr('tag_mystery'), const Color(0xFF7C4DFF)),
                                if (lv != null && lv.spec.hard) _tag(tr('tag_hard'), const Color(0xFFFF7043)),
                                if (lv != null && lv.spec.boss) _tag(tr('tag_boss'), kGold),
                              ],
                            ),
                          ],
                        ),
                      ),
                      CoinChip(app: app),
                      const SizedBox(width: 8),
                      RoundIconButton(icon: Icons.pause_rounded, onTap: _pause),
                    ],
                  ),
                ),
                Expanded(
                  child: lv == null
                      ? Center(child: CircularProgressIndicator(color: th.accent))
                      : BoardView(
                          tubes: _tubes,
                          capacity: lv.capacity,
                          theme: th,
                          selected: _selected,
                          hint: _hint,
                          pour: _anim,
                          pourT: _pourC,
                          pulse: _pulse,
                          sparkleT: _sparkle,
                          sparkleIdx: _sparkleIdx,
                          onTap: _onTapTube,
                        ),
                ),
                if (coach != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                    child: GlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      borderColor: op(th.accent, 0.7),
                      child: Row(
                        children: [
                          Icon(Icons.touch_app_rounded, color: th.accent),
                          const SizedBox(width: 10),
                          Expanded(child: Text(coach, style: const TextStyle(fontWeight: FontWeight.w700))),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _PowerButton(
                        icon: Icons.undo_rounded,
                        label: tr('undo'),
                        badge: app.undos > 0 ? '${app.undos}' : null,
                        adBadge: app.undos <= 0,
                        colors: const [Color(0xFF00B0FF), Color(0xFF3D5AFE)],
                        onTap: _undo,
                      ),
                      _PowerButton(
                        icon: Icons.lightbulb_rounded,
                        label: tr('hint'),
                        badge: app.hints > 0 ? '${app.hints}' : null,
                        adBadge: app.hints <= 0,
                        colors: const [kGold, kGoldDark],
                        onTap: _useHint,
                      ),
                      _PowerButton(
                        icon: Icons.add_rounded,
                        label: tr('tube'),
                        badge: null,
                        adBadge: !_extraTube,
                        colors: const [Color(0xFFE040FB), Color(0xFF7C4DFF)],
                        dim: _extraTube,
                        onTap: _addTube,
                      ),
                      _PowerButton(
                        icon: Icons.refresh_rounded,
                        label: tr('restart'),
                        badge: null,
                        adBadge: false,
                        colors: const [Color(0xFFFF9100), Color(0xFFFF2D95)],
                        onTap: _restart,
                      ),
                    ],
                  ),
                ),
                const BannerAdWidget(),
              ],
            ),
            if (_won) Positioned.fill(child: ConfettiOverlay(colors: th.liquids)),
          ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color c) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: op(c, 0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c, width: 1),
      ),
      child: Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
    );
  }
}

class _ToggleIcon extends StatelessWidget {
  final IconData icon;
  final bool on;
  final VoidCallback onTap;
  const _ToggleIcon({required this.icon, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? op(kOk, 0.25) : op(Colors.white, 0.08),
          border: Border.all(color: on ? kOk : op(Colors.white, 0.25), width: 1.6),
        ),
        child: Icon(icon, color: on ? kOk : Colors.white54),
      ),
    );
  }
}

class _PowerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? badge;
  final bool adBadge;
  final List<Color> colors;
  final VoidCallback onTap;
  final bool dim;

  const _PowerButton({
    required this.icon,
    required this.label,
    required this.badge,
    required this.adBadge,
    required this.colors,
    required this.onTap,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AudioService.I.play('click');
        onTap();
      },
      child: Opacity(
        opacity: dim ? 0.45 : 1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: op(Colors.white, 0.6), width: 1.6),
                    boxShadow: [BoxShadow(color: op(colors.first, 0.5), blurRadius: 12)],
                  ),
                  child: Icon(icon, color: Colors.white, size: 30),
                ),
                if (badge != null)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: kDanger,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: Colors.white, width: 1.4),
                      ),
                      child: Text(
                        badge!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                if (badge == null && adBadge)
                  Positioned(
                    right: -5,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: kOk,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.4),
                      ),
                      child: const Icon(Icons.ondemand_video_rounded, size: 12, color: Colors.black87),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

/// Seviye sonu paneli: yıldızlar, ödül, "x2 coin (reklam)" ve ilerleme düğmeleri.
class _WinPanel extends StatefulWidget {
  final bool daily;
  final int levelNum;
  final int stars;
  final int moves;
  final int par;
  final int reward;
  final bool boss;

  const _WinPanel({
    required this.daily,
    required this.levelNum,
    required this.stars,
    required this.moves,
    required this.par,
    required this.reward,
    required this.boss,
  });

  @override
  State<_WinPanel> createState() => _WinPanelState();
}

class _WinPanelState extends State<_WinPanel> {
  bool _doubled = false;
  bool _busy = false;
  final List<Timer> _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < widget.stars; i++) {
      _timers.add(Timer(Duration(milliseconds: 350 + 330 * i), () {
        AudioService.I.play('star');
        AudioService.I.haptic(1);
      }));
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  Future<void> _double() async {
    if (_busy || _doubled) return;
    setState(() => _busy = true);
    final ok = await AdService.I.showRewarded();
    if (!mounted) return;
    if (ok) {
      AppScope.read(context).addReward(coins: widget.reward);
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
    final total = _doubled ? widget.reward * 2 : widget.reward;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.daily ? tr('daily_complete') : (widget.boss ? tr('boss_complete') : tr('level_complete')),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        if (!widget.daily)
          Text(tr('level_n', [widget.levelNum]), style: const TextStyle(color: Colors.white60, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        if (!widget.daily)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < 3; i++)
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: i < widget.stars ? 1 : 0.0),
                  duration: Duration(milliseconds: 450 + 330 * i),
                  curve: Curves.elasticOut,
                  builder: (context, v, _) {
                    final earned = i < widget.stars;
                    return Padding(
                      padding: EdgeInsets.only(top: i == 1 ? 0 : 14, left: 3, right: 3),
                      child: Transform.scale(
                        scale: earned ? 0.4 + 0.6 * v : 0.85,
                        child: Icon(
                          earned ? Icons.star_rounded : Icons.star_outline_rounded,
                          size: i == 1 ? 74 : 60,
                          color: earned ? kGold : op(Colors.white, 0.3),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        if (widget.daily) const Icon(Icons.emoji_events_rounded, size: 84, color: kGold),
        const SizedBox(height: 10),
        Text(
          tr('moves_par', [widget.moves, widget.par]),
          style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: op(Colors.black, 0.3),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: op(kGold, 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.monetization_on_rounded, color: kGold, size: 28),
              const SizedBox(width: 6),
              Text('+$total', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: kGold)),
              if (widget.daily) ...[
                const SizedBox(width: 14),
                const Icon(Icons.lightbulb_rounded, color: Color(0xFFFFEE58), size: 24),
                const Text(' +1', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (widget.reward > 0 && !_doubled)
          NeonButton(
            label: _busy ? '...' : tr('double_coins'),
            icon: Icons.ondemand_video_rounded,
            colors: const [kGold, kGoldDark],
            textColor: Colors.black87,
            onTap: _busy ? null : _double,
          ),
        if (widget.reward > 0 && !_doubled) const SizedBox(height: 10),
        NeonButton(
          label: widget.daily ? tr('home') : tr('next_level'),
          icon: widget.daily ? Icons.home_rounded : Icons.arrow_forward_rounded,
          colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
          onTap: () => Navigator.of(context).pop(widget.daily ? 'home' : 'next'),
        ),
        if (!widget.daily) ...[
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.of(context).pop('home'),
            child: Text(tr('home'), style: const TextStyle(color: Colors.white60)),
          ),
        ],
      ],
    );
  }
}
