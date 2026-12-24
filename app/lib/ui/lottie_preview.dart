import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Página de depuración: muestra todas las animaciones Lottie incluidas.
class LottiePreview extends StatelessWidget {
  const LottiePreview({super.key});
  static const names = [
    'equalizer-wide', 'music-loading', 'music-play',
  ];
  @override
  Widget build(BuildContext context) => Wrap(spacing: 16, runSpacing: 16, children: [
        for (final n in names)
          for (final bg in const [Color(0xFF121212), Color(0xFFEEEEEE)])
            Container(
              width: 200, height: 220, color: bg, padding: const EdgeInsets.all(8),
              child: Column(children: [
                Expanded(child: Lottie.asset('assets/lottie/$n.json')),
                Text(n, style: TextStyle(color: bg.computeLuminance() > .5 ? Colors.black : Colors.white, fontSize: 11)),
              ]),
            ),
      ]);
}
