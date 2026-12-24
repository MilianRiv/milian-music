import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../settings.dart';
import '../env.dart';
import '../theme.dart';
import 'about_page.dart';
import 'sidebar.dart';
import 'widgets.dart';

/// Datos de la cuenta conectada + acción de desconectar.
class AccountInfo {
  const AccountInfo({required this.name, this.photo, required this.logout});
  final String name;
  final String? photo;
  final VoidCallback logout;
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    final pal = context.pal;
    final account = context.read<AccountInfo?>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 48),
      children: [
        Text('Ajustes', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(webDemo ? 'En la app de escritorio todo se guarda al instante en ~/.config/milian-music/settings.json' : 'Todo se guarda al instante en ~/.config/milian-music/settings.json',
            style: TextStyle(color: pal.textMuted)),

        // ---------------- temas ----------------
        const _Heading('Tema', 'Colores de toda la app. "Omarchy" sigue tu tema del sistema en vivo.'),
        LayoutBuilder(builder: (context, box) {
          final cols = (box.maxWidth / 210).floor().clamp(2, 6);
          const gap = 14.0;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final p in s.allPalettes)
              SizedBox(
                width: w,
                child: _ThemeCard(
                  palette: p,
                  selected: s.themeId == p.id,
                  onTap: () => s.update((s) => s.themeId = p.id),
                ),
              ),
          ]);
        }),

        // ---------------- interfaz ----------------
        const _Heading('Interfaz', 'Cómo se distribuye la pantalla.'),
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth > 900 ? 4 : 2;
          const gap = 14.0;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final l in AppLayout.values)
              SizedBox(
                width: w,
                child: _LayoutCard(
                  layout: l,
                  selected: s.layout == l,
                  onTap: () => s.update((s) => s.layout = l),
                ),
              ),
          ]);
        }),

        // ---------------- personalizar ----------------
        const _Heading('Personalizar', 'Ajusta el tema elegido a tu gusto.'),
        _Group(children: [
          _Row(
            title: 'Color de acento',
            subtitle: s.accentOverride == null ? 'El del tema' : toHex(s.accentOverride!),
            child: _ColorPicker(
              value: s.accentOverride,
              allowNone: true,
              onChanged: (c) => s.update((s) => s.accentOverride = c),
            ),
          ),
          if (s.themeId == 'custom') ...[
            _Row(
              title: 'Fondo del tema personalizado',
              subtitle: toHex(s.customBase),
              child: _ColorPicker(
                value: s.customBase,
                swatches: const [
                  Color(0xFF0B0B0F), Color(0xFF15151C), Color(0xFF1A1B26), Color(0xFF1E1E2E), Color(0xFF232634),
                  Color(0xFF1B2421), Color(0xFF231A1A), Color(0xFF241B2F), Color(0xFF2B2B2B), Color(0xFFF4F4F6),
                ],
                onChanged: (c) => s.update((s) => s.customBase = c!),
              ),
            ),
            _Row(
              title: 'Acento del tema personalizado',
              subtitle: toHex(s.customAccent),
              child: _ColorPicker(value: s.customAccent, onChanged: (c) => s.update((s) => s.customAccent = c!)),
            ),
          ],
          _Row(
            title: 'Efecto cristal',
            subtitle: 'Fondos translúcidos que dejan ver el blur de Hyprland.',
            trailing: Switch(value: s.glass, onChanged: (v) => s.update((s) => s.glass = v)),
          ),
          if (s.glass)
            _Row(
              title: 'Opacidad',
              subtitle: '${(s.glassOpacity * 100).round()} %',
              child: Slider(
                value: s.glassOpacity,
                min: .25,
                max: .95,
                onChanged: (v) => s.update((s) => s.glassOpacity = v),
              ),
            ),
          _Row(
            title: 'Esquinas redondeadas',
            subtitle: '${s.radius.round()} px',
            child: Slider(value: s.radius, min: 0, max: 28, divisions: 14, onChanged: (v) => s.update((s) => s.radius = v)),
          ),
          _Row(
            title: 'Fuente',
            subtitle: s.font == 'omarchy' ? 'La de Omarchy (${s.omarchyFont ?? '—'})' : null,
            trailing: DropdownButton<String>(
              value: s.font,
              underline: const SizedBox(),
              borderRadius: BorderRadius.circular(8),
              items: [
                const DropdownMenuItem(value: 'omarchy', child: Text('Omarchy')),
                const DropdownMenuItem(value: 'default', child: Text('Predeterminada')),
                for (final f in s.availableFonts) DropdownMenuItem(value: f, child: Text(f, style: TextStyle(fontFamily: f))),
              ],
              onChanged: (v) => s.update((s) => s.font = v ?? 'omarchy'),
            ),
          ),
          _Row(
            title: 'Cabeceras con el color de la portada',
            subtitle: 'Degradados de playlists, álbumes e inicio según la imagen.',
            trailing: Switch(value: s.dynamicHeaders, onChanged: (v) => s.update((s) => s.dynamicHeaders = v)),
          ),
        ]),

        // ---------------- reproducción ----------------
        const _Heading('Reproducción', null),
        _Group(children: [
          _Row(
            title: 'Radio automática',
            subtitle: 'Al terminar la cola, sigue con canciones parecidas.',
            trailing: Switch(value: s.autoRadio, onChanged: (v) => s.update((s) => s.autoRadio = v)),
          ),
          _Row(
            title: 'Retomar donde lo dejé',
            subtitle: 'Al abrir la app, carga la última canción y la cola (en pausa).',
            trailing: Switch(value: s.restoreSession, onChanged: (v) => s.update((s) => s.restoreSession = v)),
          ),
        ]),

        // ---------------- atajos ----------------
        const _Heading('Atajos de teclado', 'Las teclas multimedia y la barra de Omarchy también controlan la app.'),
        _Group(children: [
          for (final (k, d) in const [
            ('Espacio', 'Reproducir / pausar'),
            ('Ctrl + →  /  Ctrl + ←', 'Siguiente / anterior'),
            ('Ctrl + ↑  /  Ctrl + ↓', 'Subir / bajar volumen'),
            ('Ctrl + K', 'Buscar'),
            ('Ctrl + L', 'Me gusta'),
            ('Ctrl + S  /  Ctrl + R', 'Aleatorio / repetir'),
            ('F11', 'Reproductor a pantalla completa'),
            ('Ctrl + ,', 'Ajustes'),
            ('Alt + ←', 'Atrás'),
          ])
            _Row(title: d, trailing: _Kbd(k)),
        ]),

        // ---------------- acerca de ----------------
        const _Heading('Acerca de', null),
        _Group(children: [
          _Row(
            title: 'Música $appVersion',
            subtitle: 'Creada por José de Jesús Milian Rivera',
            leading: Icon(Icons.info_outline_rounded, color: pal.accent),
            trailing: TextButton(onPressed: goAbout, child: const Text('Créditos')),
          ),
        ]),

        // ---------------- cuenta ----------------
        if (account != null) ...[
          const _Heading('Cuenta', null),
          _Group(children: [
            _Row(
              title: account.name,
              subtitle: webDemo ? 'Demo sin cuenta: catálogo de prueba' : 'Conectada con YouTube Music',
              leading: CircleAvatar(
                radius: 20,
                backgroundImage: account.photo != null ? NetworkImage(account.photo!) : null,
              ),
              trailing: webDemo ? null : OutlinedButton(onPressed: account.logout, child: const Text('Desconectar')),
            ),
          ]),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 36, bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: TextStyle(color: context.pal.textMuted)),
          ],
        ]),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Panel(
        color: context.pal.surfaceHigh,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: context.pal.divider),
            children[i],
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.title, this.subtitle, this.trailing, this.child, this.leading});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? child;
  final Widget? leading;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 14)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(color: context.pal.textMuted, fontSize: 12.5)),
              ]),
            ),
            ?trailing,
          ]),
          if (child != null) ...[const SizedBox(height: 10), child!],
        ]),
      );
}

class _Kbd extends StatelessWidget {
  const _Kbd(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: context.pal.surfaceHighest,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: context.pal.divider),
        ),
        child: Text(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5)),
      );
}

// ---------------------------------------------------------------------------
// Selector de color
// ---------------------------------------------------------------------------

class _ColorPicker extends StatefulWidget {
  const _ColorPicker({required this.value, required this.onChanged, this.allowNone = false, this.swatches});
  final Color? value;
  final ValueChanged<Color?> onChanged;
  final bool allowNone;
  final List<Color>? swatches;
  @override
  State<_ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<_ColorPicker> {
  static const _accents = [
    Color(0xFF1ED760), Color(0xFFFF4E45), Color(0xFFE53935), Color(0xFFFF7A00), Color(0xFFF9E2AF),
    Color(0xFFA6E3A1), Color(0xFF94E2D5), Color(0xFF89B4FA), Color(0xFF7AA2F7), Color(0xFFCBA6F7),
    Color(0xFFFF79C6), Color(0xFFEBBCBA), Color(0xFFFFFFFF),
  ];
  late final _hexCtrl = TextEditingController(text: widget.value == null ? '' : toHex(widget.value!));

  @override
  void didUpdateWidget(covariant _ColorPicker old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _hexCtrl.text = widget.value == null ? '' : toHex(widget.value!);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final swatches = widget.swatches ?? _accents;
    Widget dot(Color? c) {
      final sel = c == null ? widget.value == null : widget.value?.toARGB32() == c.toARGB32();
      return Tooltip(
        message: c == null ? 'Del tema' : toHex(c),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => widget.onChanged(c),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c ?? pal.surfaceHighest,
              border: Border.all(color: sel ? pal.text : pal.divider, width: sel ? 3 : 1),
            ),
            child: c == null ? Icon(Icons.auto_awesome_rounded, size: 15, color: pal.textMuted) : null,
          ),
        ),
      );
    }

    return Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (widget.allowNone) dot(null),
      for (final c in swatches) dot(c),
      SizedBox(
        width: 120,
        height: 34,
        child: TextField(
          controller: _hexCtrl,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[#0-9a-fA-F]')), LengthLimitingTextInputFormatter(7)],
          decoration: InputDecoration(
            hintText: '#RRGGBB',
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          ),
          onSubmitted: (v) {
            try {
              if (v.replaceAll('#', '').length == 6) widget.onChanged(hex(v));
            } catch (_) {}
          },
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Vistas previas
// ---------------------------------------------------------------------------

class _SelectableCard extends StatelessWidget {
  const _SelectableCard({required this.selected, required this.onTap, required this.child});
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = appRadius(context) * .8;
    return Hoverable(
      builder: (context, hover) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r + 3),
          border: Border.all(
            color: selected ? pal.accent : (hover ? pal.text.withValues(alpha: .3) : Colors.transparent),
            width: 2.5,
          ),
        ),
        padding: const EdgeInsets.all(3),
        child: Material(
          color: pal.surfaceHigh,
          borderRadius: BorderRadius.circular(r),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.palette, required this.selected, required this.onTap});
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return _SelectableCard(
      selected: selected,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(aspectRatio: 16 / 10, child: _MiniApp(p: p, layout: AppLayout.paneles)),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(p.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.pal.textMuted, fontSize: 12)),
              ]),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: context.pal.accent, size: 20),
          ]),
        ),
      ]),
    );
  }
}

class _LayoutCard extends StatelessWidget {
  const _LayoutCard({required this.layout, required this.selected, required this.onTap});
  final AppLayout layout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SelectableCard(
      selected: selected,
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(aspectRatio: 16 / 10, child: _MiniApp(p: context.pal, layout: layout)),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(layout.label, style: const TextStyle(fontWeight: FontWeight.w700))),
              if (selected) Icon(Icons.check_circle_rounded, color: context.pal.accent, size: 20),
            ]),
            const SizedBox(height: 2),
            Text(layout.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.pal.textMuted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}

/// Maqueta en miniatura de la app con una paleta y una interfaz.
class _MiniApp extends StatelessWidget {
  const _MiniApp({required this.p, required this.layout});
  final AppPalette p;
  final AppLayout layout;

  @override
  Widget build(BuildContext context) {
    final rounded = layout != AppLayout.clasica;
    final r = rounded ? 4.0 : 0.0;
    final gap = rounded ? 3.0 : 0.0;
    Color s(Color c) => c.withValues(alpha: layout == AppLayout.inmersiva ? .55 : 1);
    Widget box(Color c, {double? w, double? h, double radius = 2}) =>
        Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(radius)));

    final sidebar = Container(
      width: layout == AppLayout.compacta || layout == AppLayout.clasica ? 16 : 40,
      decoration: BoxDecoration(color: s(p.surface), borderRadius: BorderRadius.circular(r)),
      padding: const EdgeInsets.all(4),
      child: Column(children: [
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(children: [
              box(i == 0 ? p.accent : p.surfaceHighest, w: 8, h: 8),
              if (layout == AppLayout.paneles || layout == AppLayout.inmersiva) ...[
                const SizedBox(width: 3),
                Expanded(child: box(p.textMuted.withValues(alpha: .4), h: 3)),
              ],
            ]),
          ),
      ]),
    );

    final content = Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: s(p.surface),
          borderRadius: BorderRadius.circular(r),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [p.accent.withValues(alpha: .35), s(p.surface)],
          ),
        ),
        padding: const EdgeInsets.all(5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          box(p.text.withValues(alpha: .85), w: 34, h: 4),
          const SizedBox(height: 5),
          Expanded(
            child: Row(children: [
              for (var i = 0; i < (layout == AppLayout.compacta ? 4 : 3); i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      AspectRatio(aspectRatio: 1, child: box(i == 1 ? p.accent.withValues(alpha: .7) : p.surfaceHighest)),
                      const SizedBox(height: 2),
                      box(p.text.withValues(alpha: .6), h: 2.5),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );

    final right = (layout == AppLayout.paneles || layout == AppLayout.inmersiva)
        ? Container(
            width: 30,
            margin: EdgeInsets.only(left: gap),
            decoration: BoxDecoration(color: s(p.surface), borderRadius: BorderRadius.circular(r)),
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              AspectRatio(aspectRatio: 1, child: box(p.accent.withValues(alpha: .6))),
              const SizedBox(height: 3),
              box(p.text.withValues(alpha: .6), h: 2.5),
            ]),
          )
        : const SizedBox();

    return Container(
      decoration: BoxDecoration(
        color: p.background.withValues(alpha: 1),
        gradient: layout == AppLayout.inmersiva
            ? LinearGradient(colors: [p.accent.withValues(alpha: .7), p.background.withValues(alpha: 1), p.accent.withValues(alpha: .4)])
            : null,
      ),
      padding: EdgeInsets.all(gap),
      child: Column(children: [
        Expanded(child: Row(children: [sidebar, SizedBox(width: gap), content, right])),
        SizedBox(height: gap),
        Container(
          height: 12,
          color: layout == AppLayout.clasica ? p.surface.withValues(alpha: 1) : Colors.transparent,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            box(p.surfaceHighest, w: 8, h: 8),
            const Spacer(),
            Container(width: 7, height: 7, decoration: BoxDecoration(color: p.text, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            box(p.text.withValues(alpha: .3), w: 40, h: 2),
            const Spacer(),
            box(p.text.withValues(alpha: .3), w: 14, h: 2),
            const SizedBox(width: 4),
          ]),
        ),
      ]),
    );
  }
}
