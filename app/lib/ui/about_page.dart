import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'anim.dart';
import 'widgets.dart';

const appVersion = '1.0.0';

/// Créditos de creación de la app.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _author = 'José de Jesús Milian Rivera';
  static const _role = 'Ingeniero de Software · Flutter · Microservicios · AWS';
  static const _city = 'Ciudad de México';
  static const _links = [
    (Icons.language_rounded, 'Portafolio', 'https://milianriv.github.io/'),
    (Icons.code_rounded, 'GitHub', 'https://github.com/MilianRiv'),
    (Icons.work_outline_rounded, 'LinkedIn', 'https://www.linkedin.com/in/jose-de-jesus-milian-rivera-651914327/'),
  ];

  static void _open(String url) => Process.run('xdg-open', [url]);

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final tt = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 48),
      children: [
        // ---------- la app ----------
        Center(
          child: Column(children: [
            FadeInUp(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [pal.accent, Color.lerp(pal.accent, const Color(0xFF4A2BD8), .5)!],
                  ),
                  boxShadow: [BoxShadow(color: pal.accent.withValues(alpha: .35), blurRadius: 40, spreadRadius: 2)],
                ),
                child: Icon(Icons.graphic_eq_rounded, size: 52, color: pal.onAccent),
              ),
            ),
            const SizedBox(height: 16),
            Text('Música', style: tt.headlineMedium),
            const SizedBox(height: 4),
            Text('Versión $appVersion · Cliente de escritorio para YouTube Music',
                style: TextStyle(color: pal.textMuted)),
            const SizedBox(height: 14),
            const NowPlayingBars(size: 28),
          ]),
        ),

        // ---------- autor ----------
        const _Heading('Creada por'),
        FadeInUp(
          index: 1,
          child: Panel(
            color: pal.surfaceHigh,
            padding: const EdgeInsets.all(22),
            child: LayoutBuilder(builder: (context, box) {
              final photo = Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: pal.accent, width: 2)),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: 'https://github.com/MilianRiv.png',
                    width: 92,
                    height: 92,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => Container(
                      width: 92,
                      height: 92,
                      color: pal.accent,
                      alignment: Alignment.center,
                      child: Text('JM',
                          style: TextStyle(color: pal.onAccent, fontSize: 30, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              );
              final info = Column(
                crossAxisAlignment: box.maxWidth > 560 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                children: [
                  Text(_author,
                      textAlign: box.maxWidth > 560 ? TextAlign.start : TextAlign.center,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.3)),
                  const SizedBox(height: 4),
                  Text(_role,
                      textAlign: box.maxWidth > 560 ? TextAlign.start : TextAlign.center,
                      style: TextStyle(color: pal.accent, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.place_outlined, size: 15, color: pal.textMuted),
                    const SizedBox(width: 4),
                    Text(_city, style: TextStyle(color: pal.textMuted)),
                  ]),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (icon, label, url) in _links)
                      Tooltip(
                        message: url,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _open(url),
                          icon: Icon(icon, size: 18),
                          label: Text(label),
                        ),
                      ),
                  ]),
                ],
              );
              if (box.maxWidth > 560) {
                return Row(children: [photo, const SizedBox(width: 22), Expanded(child: info)]);
              }
              return Column(children: [photo, const SizedBox(height: 14), info]);
            }),
          ),
        ),
        const SizedBox(height: 12),
        FadeInUp(
          index: 2,
          child: Text(
            'Diseño, desarrollo y pruebas: $_author. Interfaz en Flutter con temas personalizables, '
            'reproducción con libmpv e integración con YouTube Music a través de un servicio local en Python.',
            style: TextStyle(color: pal.textMuted, height: 1.5),
          ),
        ),

        // ---------- tecnología ----------
        const _Heading('Hecha con'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in const [
            'Flutter',
            'Dart',
            'media_kit (libmpv)',
            'Lottie',
            'Python',
            'FastAPI',
            'ytmusicapi',
            'yt-dlp',
            'MPRIS / D-Bus',
            'Hyprland · Omarchy',
          ])
            Chip(label: Text(t, style: const TextStyle(fontSize: 13))),
        ]),

        // ---------- créditos de terceros ----------
        const _Heading('Créditos de terceros'),
        Panel(
          color: pal.surfaceHigh,
          child: Column(children: [
            _CreditRow(
              title: 'Animaciones de LottieFiles',
              subtitle: '"Music play", "Music loading" y "Equalizer" · Lottie Simple License',
              url: 'https://lottiefiles.com/',
            ),
            Divider(height: 1, color: pal.divider),
            _CreditRow(
              title: 'ytmusicapi',
              subtitle: 'Biblioteca no oficial de YouTube Music · Licencia MIT',
              url: 'https://github.com/sigma67/ytmusicapi',
            ),
            Divider(height: 1, color: pal.divider),
            _CreditRow(
              title: 'yt-dlp',
              subtitle: 'Obtención del audio y del video · Unlicense',
              url: 'https://github.com/yt-dlp/yt-dlp',
            ),
            Divider(height: 1, color: pal.divider),
            _CreditRow(
              title: 'media_kit',
              subtitle: 'Reproductor para Flutter basado en libmpv · Licencia MIT',
              url: 'https://github.com/media-kit/media-kit',
            ),
          ]),
        ),
        const SizedBox(height: 20),
        Text(
          'App personal sin fines comerciales. No está afiliada a Google ni a YouTube; '
          '"YouTube Music" es una marca de Google LLC.',
          style: TextStyle(color: pal.textMuted, fontSize: 12.5, height: 1.5),
        ),
        const SizedBox(height: 6),
        Text('© ${DateTime.now().year} $_author',
            style: TextStyle(color: pal.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 34, bottom: 12),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}

class _CreditRow extends StatelessWidget {
  const _CreditRow({required this.title, required this.subtitle, required this.url});
  final String title;
  final String subtitle;
  final String url;
  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: TextStyle(color: context.pal.textMuted, fontSize: 12.5)),
        trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.pal.textMuted),
        onTap: () => AboutPage._open(url),
      );
}
