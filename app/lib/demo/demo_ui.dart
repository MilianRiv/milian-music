import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme.dart';

const repoUrl = 'https://github.com/MilianRiv/milian-music';
const downloadUrl = 'https://github.com/MilianRiv/milian-music/releases/latest';

void openUrl(String url) => launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');

/// Botón de la barra superior de la demo web: lleva a la descarga.
class DemoDownloadButton extends StatelessWidget {
  const DemoDownloadButton({super.key});
  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 1560;
    return Tooltip(
      message: 'Descarga la app de escritorio para Linux',
      child: wide
          ? FilledButton.icon(
              onPressed: () => openUrl(downloadUrl),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Descargar para Linux'),
            )
          : IconButton.filled(onPressed: () => openUrl(downloadUrl), icon: const Icon(Icons.download_rounded)),
    );
  }
}

bool _welcomeShown = false;

/// Explica qué es la demo la primera vez que se abre.
Future<void> showDemoWelcome(BuildContext context) async {
  if (_welcomeShown) return;
  _welcomeShown = true;
  final pal = context.pal;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(Icons.graphic_eq_rounded, size: 40, color: pal.accent),
      title: const Text('Demo de Milian Music'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(
            'Esta es la interfaz real de la app, funcionando en tu navegador con un catálogo de prueba.',
            style: TextStyle(height: 1.45),
          ),
          const SizedBox(height: 12),
          for (final (icon, text) in const [
            (Icons.music_note_rounded, 'Artistas, portadas y canciones son inventados; la música es original y generada para la demo.'),
            (Icons.palette_outlined, 'Prueba los temas y las 4 interfaces desde el botón de ajustes.'),
            (Icons.fullscreen_rounded, 'Abre la pantalla completa (F11) con la letra y la cola.'),
            (Icons.desktop_windows_outlined, 'La app de escritorio (Linux) se conecta a tu cuenta de YouTube Music y reproduce videoclips.'),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 18, color: pal.accent),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: TextStyle(color: pal.textMuted, height: 1.4))),
              ]),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => openUrl(repoUrl), child: const Text('Ver código')),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Explorar la demo')),
      ],
    ),
  );
}
