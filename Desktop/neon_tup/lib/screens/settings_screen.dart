import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../core/ad_service.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/audio_service.dart';
import '../core/iap_service.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'how_to_play.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    bool ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok && context.mounted) {
      toast(context, tr('cannot_open'), icon: Icons.error_outline_rounded);
    }
  }

  Future<void> _confirmReset(BuildContext context) async {
    final yes = await showNeonDialog<bool>(
      context,
      child: Builder(builder: (ctx) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded, size: 56, color: kDanger),
            const SizedBox(height: 10),
            Text(tr('reset_title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(tr('reset_desc'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 18),
            NeonButton(
              label: tr('reset_confirm'),
              colors: const [Color(0xFFFF5252), Color(0xFFD50000)],
              onTap: () => Navigator.of(ctx).pop(true),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr('cancel'), style: const TextStyle(color: Colors.white60)),
            ),
          ],
        );
      }),
    );
    if (yes == true && context.mounted) {
      await AppScope.read(context).resetProgress();
      if (context.mounted) toast(context, tr('reset_done'), icon: Icons.check_circle_rounded, color: kOk);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(title: tr('settings')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  _header(tr('sound_section')),
                  GlassCard(
                    child: Column(
                      children: [
                        _SwitchRow(
                          icon: Icons.volume_up_rounded,
                          label: tr('sfx'),
                          value: app.sfx,
                          onChanged: app.setSfx,
                        ),
                        const Divider(color: Colors.white12, height: 1),
                        _SwitchRow(
                          icon: Icons.music_note_rounded,
                          label: tr('music'),
                          value: app.music,
                          onChanged: app.setMusic,
                        ),
                        const Divider(color: Colors.white12, height: 1),
                        _SwitchRow(
                          icon: Icons.vibration_rounded,
                          label: tr('haptics'),
                          value: app.haptics,
                          onChanged: app.setHaptics,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _header(tr('language')),
                  GlassCard(
                    child: Row(
                      children: [
                        _langChip(app, 'auto', tr('lang_auto')),
                        const SizedBox(width: 8),
                        _langChip(app, 'tr', 'Türkçe'),
                        const SizedBox(width: 8),
                        _langChip(app, 'en', 'English'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _header(tr('about_section')),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: Column(
                      children: [
                        _LinkRow(
                          icon: Icons.help_outline_rounded,
                          label: tr('how_to_play'),
                          onTap: () => showHowToPlay(context),
                        ),
                        _LinkRow(
                          icon: Icons.star_rate_rounded,
                          label: tr('rate_us'),
                          onTap: () => _open(context, 'market://details?id=${Config.packageId}'),
                        ),
                        _LinkRow(
                          icon: Icons.privacy_tip_rounded,
                          label: tr('privacy'),
                          onTap: () => _open(context, Config.privacyPolicyUrl),
                        ),
                        FutureBuilder<bool>(
                          future: AdService.I.privacyOptionsRequired(),
                          builder: (context, snap) {
                            if (snap.data != true) return const SizedBox.shrink();
                            return _LinkRow(
                              icon: Icons.ads_click_rounded,
                              label: tr('ad_privacy'),
                              onTap: AdService.I.showPrivacyOptions,
                            );
                          },
                        ),
                        _LinkRow(
                          icon: Icons.restore_rounded,
                          label: tr('restore_purchases'),
                          onTap: () async {
                            await IapService.I.restore();
                            if (context.mounted) {
                              toast(context, tr('restore_started'), icon: Icons.restore_rounded);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _header(tr('data_section')),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: _LinkRow(
                      icon: Icons.delete_forever_rounded,
                      label: tr('reset_progress'),
                      color: kDanger,
                      onTap: () => _confirmReset(context),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Text(
                      '${Config.appName}  v${Config.version}',
                      style: const TextStyle(color: Colors.white38, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(fontSize: 13, letterSpacing: 2, fontWeight: FontWeight.w900, color: Colors.white70),
        ),
      );

  Widget _langChip(AppState app, String code, String label) {
    final selected = app.lang == code;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          AudioService.I.play('click');
          app.setLang(code);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: selected ? op(app.theme.accent, 0.3) : op(Colors.white, 0.06),
            border: Border.all(color: selected ? app.theme.accent : op(Colors.white, 0.2), width: 1.6),
          ),
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        AudioService.I.play('click');
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(
          children: [
            Icon(icon, color: value ? kOk : Colors.white54),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 54,
              height: 30,
              padding: const EdgeInsets.all(3),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: value ? kOk : op(Colors.white, 0.18),
              ),
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  const _LinkRow({required this.icon, required this.label, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        AudioService.I.play('click');
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
        child: Row(
          children: [
            Icon(icon, color: color ?? Colors.white70),
            const SizedBox(width: 14),
            Expanded(
              child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
            ),
            Icon(Icons.chevron_right_rounded, color: color ?? Colors.white38),
          ],
        ),
      ),
    );
  }
}
