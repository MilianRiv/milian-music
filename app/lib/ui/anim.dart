import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../theme.dart';

// Animaciones de LottieFiles (Lottie Simple License, uso libre):
//  music-play               https://lottiefiles.com/7290-music-play
//  music-loading            https://lottiefiles.com/free-animation/music-loading-jSHEqBkunL
//  equalizer-wide           https://lottiefiles.com/free-animation/equalizer-8l4FEfc2p1
// Se recolorean con el acento del tema activo.

List<ValueDelegate> _tint(Color c) => [
      ValueDelegate.color(const ['**'], value: c),
      ValueDelegate.strokeColor(const ['**'], value: c),
    ];

/// Barras que bailan: "esta canción está sonando".
class NowPlayingBars extends StatelessWidget {
  const NowPlayingBars({super.key, this.size = 18, this.playing = true, this.color});
  final double size;
  final bool playing;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Lottie.asset(
          'assets/lottie/music-play.json',
          animate: playing,
          delegates: LottieDelegates(values: _tint(color ?? context.pal.accent)),
          frameRate: FrameRate.max,
        ),
      );
}

/// Indicador de carga con notas musicales.
class MusicLoader extends StatelessWidget {
  const MusicLoader({super.key, this.size = 96, this.label});
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: size,
          height: size,
          child: Lottie.asset(
            'assets/lottie/music-loading.json',
            delegates: LottieDelegates(values: _tint(context.pal.accent)),
            frameRate: FrameRate.max,
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 8),
          Text(label!, style: TextStyle(color: context.pal.textMuted)),
        ],
      ]);
}

/// Onda de audio horizontal.
class WaveLoader extends StatelessWidget {
  const WaveLoader({super.key, this.width = 240, this.color, this.animate = true});
  final double width;
  final Color? color;
  final bool animate;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: width * 40 / 312,
        child: Lottie.asset(
          'assets/lottie/equalizer-wide.json',
          animate: animate,
          delegates: LottieDelegates(values: _tint(color ?? context.pal.accent)),
          frameRate: FrameRate.max,
        ),
      );
}

/// Estallido al dar "Me gusta": anillo que se expande y partículas que
/// salen en círculo, con los colores del tema. Dibujado a mano (ligero y
/// sin capas raras); se coloca centrado sobre el botón y no afecta al layout.
class HeartBurst extends StatefulWidget {
  const HeartBurst({super.key, required this.size, required this.onDone});
  final double size;
  final VoidCallback onDone;
  @override
  State<HeartBurst> createState() => _HeartBurstState();
}

class _HeartBurstState extends State<HeartBurst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
    ..forward().whenComplete(() => widget.onDone());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _BurstPainter(_c, pal.accent, Color.lerp(pal.accent, Colors.white, .45)!),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.a, this.c1, this.c2) : super(repaint: a);
  final Animation<double> a;
  final Color c1;
  final Color c2;

  @override
  void paint(Canvas canvas, Size size) {
    final t = a.value;
    final center = size.center(Offset.zero);
    final maxR = size.width / 2;

    // Anillo: crece rápido y se adelgaza hasta desaparecer.
    final ringT = Curves.easeOutCubic.transform((t / .55).clamp(0, 1));
    if (ringT < 1) {
      canvas.drawCircle(
        center,
        maxR * .2 + maxR * .5 * ringT,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1 - ringT) * maxR * .22
          ..color = c1.withValues(alpha: (1 - ringT) * .9),
      );
    }

    // Partículas: 10 puntos (dos tonos) que salen y se desvanecen.
    final pT = Curves.easeOutQuart.transform(((t - .12) / .88).clamp(0, 1));
    if (pT > 0) {
      const n = 10;
      for (var i = 0; i < n; i++) {
        final angle = (i / n) * 2 * 3.14159265 + (i.isEven ? 0 : .3);
        final dist = maxR * (.35 + .55 * pT) * (i.isEven ? 1 : .8);
        final pos = center + Offset.fromDirection(angle, dist);
        final r = maxR * (i.isEven ? .085 : .06) * (1 - pT * .7);
        canvas.drawCircle(pos, r, Paint()..color = (i.isEven ? c1 : c2).withValues(alpha: 1 - pT));
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.c1 != c1 || old.c2 != c2;
}

/// Aparece con un leve desplazamiento hacia arriba, escalonado por [index].
/// Solo anima los primeros elementos que se construyen justo al abrir la vista,
/// para no distraer al desplazarse.
class FadeInUp extends StatefulWidget {
  const FadeInUp({super.key, required this.child, this.index = 0, this.offset = 14});
  final Widget child;
  final int index;
  final double offset;
  @override
  State<FadeInUp> createState() => _FadeInUpState();
}

class _FadeInUpState extends State<FadeInUp> with SingleTickerProviderStateMixin {
  static DateTime _routeStamp = DateTime.now();

  /// Llamar al abrir una vista para que sus elementos vuelvan a animarse.
  static void markRoute() => _routeStamp = DateTime.now();

  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  late final _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  Timer? _t;

  @override
  void initState() {
    super.initState();
    final fresh = DateTime.now().difference(_routeStamp) < const Duration(milliseconds: 900);
    if (!fresh || widget.index > 24) {
      _c.value = 1;
    } else {
      _t = Timer(Duration(milliseconds: 28 * widget.index), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (context, child) => Opacity(
          opacity: _curve.value,
          child: Transform.translate(offset: Offset(0, (1 - _curve.value) * widget.offset), child: child),
        ),
      );
}

void markRouteForEntrance() => _FadeInUpState.markRoute();
