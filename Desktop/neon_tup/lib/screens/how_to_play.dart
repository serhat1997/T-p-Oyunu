import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

Future<void> showHowToPlay(BuildContext context) {
  return showNeonDialog<void>(
    context,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('how_title'),
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
        const SizedBox(height: 16),
        _step(Icons.touch_app_rounded, const Color(0xFF00E5FF), tr('how_1')),
        _step(Icons.swap_horiz_rounded, const Color(0xFFFF2D95), tr('how_2')),
        _step(Icons.science_rounded, const Color(0xFFFFC83D), tr('how_3')),
        _step(Icons.lightbulb_rounded, const Color(0xFF3DDC84), tr('how_4')),
        const SizedBox(height: 14),
        Builder(
          builder: (ctx) => NeonButton(
            label: tr('got_it'),
            onTap: () => Navigator.of(ctx).pop(),
            colors: const [Color(0xFF00E676), Color(0xFF00B8D4)],
          ),
        ),
      ],
    ),
  );
}

Widget _step(IconData icon, Color color, String text) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: op(color, 0.2),
            border: Border.all(color: op(color, 0.8), width: 1.5),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.25),
          ),
        ),
      ],
    ),
  );
}
