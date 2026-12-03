import 'package:flutter/material.dart';

import '../config.dart';
import '../core/ad_service.dart';
import '../core/app_scope.dart';
import '../core/audio_service.dart';
import '../core/iap_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/common.dart';

class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  Future<void> _watchForCoins(BuildContext context) async {
    final app = AppScope.read(context);
    if (app.coinAdsLeft <= 0) {
      toast(context, tr('ads_limit'), icon: Icons.hourglass_bottom_rounded);
      return;
    }
    final ok = await AdService.I.showRewarded();
    if (!context.mounted) return;
    if (ok) {
      app.recordCoinAd();
      app.addReward(coins: Config.adCoinReward);
      AudioService.I.play('coin');
      toast(context, tr('plus_coins', [Config.adCoinReward]), icon: Icons.monetization_on_rounded, color: kGold);
    } else {
      toast(context, tr('ad_failed'), icon: Icons.ondemand_video_rounded);
    }
  }

  Future<void> _buyRemoveAds(BuildContext context) async {
    final started = await IapService.I.buyRemoveAds();
    if (!context.mounted) return;
    if (!started) {
      toast(context, tr('iap_unavailable'), icon: Icons.info_outline_rounded);
    }
  }

  void _buyPack(BuildContext context, {required int cost, int hints = 0, int undos = 0}) {
    final app = AppScope.read(context);
    if (app.spendCoins(cost)) {
      app.addReward(hints: hints, undos: undos);
      AudioService.I.play('coin');
      toast(context, tr('purchased'), icon: Icons.check_circle_rounded, color: kOk);
    } else {
      AudioService.I.play('error');
      toast(context, tr('not_enough_coins'), icon: Icons.monetization_on_rounded, color: kDanger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final lang = app.langCode;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: tr('shop'), trailing: CoinChip(app: app)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  // ---- Reklamsız ----
                  GlassCard(
                    tint: op(const Color(0xFF7C4DFF), 0.22),
                    borderColor: op(const Color(0xFFB388FF), 0.8),
                    child: Row(
                      children: [
                        const Icon(Icons.block_rounded, size: 40, color: Color(0xFFB388FF)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('remove_ads'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                              const SizedBox(height: 2),
                              Text(tr('remove_ads_desc'),
                                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (app.adsRemoved)
                          const Icon(Icons.check_circle_rounded, color: kOk, size: 36)
                        else
                          SizedBox(
                            width: 104,
                            child: NeonButton(
                              label: IapService.I.priceLabel.isEmpty ? tr('buy') : IapService.I.priceLabel,
                              height: 44,
                              fontSize: 14,
                              colors: const [Color(0xFF7C4DFF), Color(0xFF00B0FF)],
                              onTap: () => _buyRemoveAds(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ---- Bedava coin ----
                  GlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.monetization_on_rounded, size: 40, color: kGold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tr('free_coins'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                              const SizedBox(height: 2),
                              Text(tr('free_coins_desc', [app.coinAdsLeft]),
                                  style: const TextStyle(fontSize: 12, color: Colors.white70)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 104,
                          child: NeonButton(
                            label: '+${Config.adCoinReward}',
                            icon: Icons.ondemand_video_rounded,
                            height: 44,
                            fontSize: 15,
                            colors: const [kGold, kGoldDark],
                            textColor: Colors.black87,
                            onTap: app.coinAdsLeft > 0 ? () => _watchForCoins(context) : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ---- Güçlendiriciler ----
                  _section(tr('boosters')),
                  GlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.lightbulb_rounded, size: 36, color: Color(0xFFFFEE58)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(tr('hint_pack', [Config.hintPackQty]),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        ),
                        _priceButton(context, Config.hintPackCost,
                            () => _buyPack(context, cost: Config.hintPackCost, hints: Config.hintPackQty)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  GlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.undo_rounded, size: 36, color: Color(0xFF40C4FF)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(tr('undo_pack', [Config.undoPackQty]),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        ),
                        _priceButton(context, Config.undoPackCost,
                            () => _buyPack(context, cost: Config.undoPackCost, undos: Config.undoPackQty)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ---- Temalar ----
                  _section(tr('themes')),
                  for (final th in GameTheme.all) ...[
                    _ThemeCard(theme: th, lang: lang),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
            const BannerAdWidget(),
          ],
        ),
      ),
    );
  }

  Widget _section(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text.toUpperCase(),
            style: const TextStyle(fontSize: 13, letterSpacing: 2, fontWeight: FontWeight.w900, color: Colors.white70)),
      );

  Widget _priceButton(BuildContext context, int cost, VoidCallback onTap) {
    final app = AppScope.of(context);
    return SizedBox(
      width: 104,
      child: NeonButton(
        label: '$cost',
        icon: Icons.monetization_on_rounded,
        height: 44,
        fontSize: 16,
        colors: const [kGold, kGoldDark],
        textColor: Colors.black87,
        onTap: app.coins >= cost ? onTap : null,
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final GameTheme theme;
  final String lang;
  const _ThemeCard({required this.theme, required this.lang});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final owned = app.ownedThemes.contains(theme.id);
    final active = app.themeId == theme.id;

    Widget action;
    if (active) {
      action = Container(
        width: 104,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: op(kOk, 0.2),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: kOk),
        ),
        child: Text(tr('equipped'), style: const TextStyle(fontWeight: FontWeight.w900, color: kOk)),
      );
    } else if (owned) {
      action = SizedBox(
        width: 104,
        child: NeonButton(
          label: tr('equip'),
          height: 44,
          fontSize: 15,
          colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
          onTap: () => app.equipTheme(theme.id),
        ),
      );
    } else {
      action = SizedBox(
        width: 104,
        child: NeonButton(
          label: '${theme.price}',
          icon: Icons.monetization_on_rounded,
          height: 44,
          fontSize: 15,
          colors: const [kGold, kGoldDark],
          textColor: Colors.black87,
          onTap: () {
            if (app.buyTheme(theme)) {
              AudioService.I.play('coin');
              toast(context, tr('purchased'), icon: Icons.check_circle_rounded, color: kOk);
            } else {
              AudioService.I.play('error');
              toast(context, tr('not_enough_coins'), icon: Icons.monetization_on_rounded, color: kDanger);
            }
          },
        ),
      );
    }

    return GlassCard(
      borderColor: active ? op(kOk, 0.8) : null,
      child: Row(
        children: [
          Container(
            width: 74,
            height: 54,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: theme.bg, begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: op(Colors.white, 0.4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < 4; i++)
                  Container(
                    width: 10,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: theme.liquid(i * 2 + 1),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(theme.name(lang), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
          action,
        ],
      ),
    );
  }
}
