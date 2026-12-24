import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../player.dart';
import '../settings.dart';
import '../theme.dart';
import 'anim.dart';
import 'nav.dart';
import 'pages.dart';

String fmt(Duration d) {
  final m = d.inMinutes;
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  if (m >= 60) return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}:$s';
  return '$m:$s';
}

double appRadius(BuildContext context) =>
    context.select<AppSettings, double>((s) => s.radius);

// ---------------------------------------------------------------------------
// Básicos
// ---------------------------------------------------------------------------

/// Panel redondeado (las "tarjetas" grandes de la interfaz).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.padding, this.clip = true});
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final r = appRadius(context);
    return Container(
      padding: padding,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: color ?? context.pal.surface,
        borderRadius: BorderRadius.circular(r),
        border: context.pal.glass
            ? Border.all(color: context.pal.text.withValues(alpha: 0.10))
            : null,
      ),
      child: child,
    );
  }
}

class Cover extends StatelessWidget {
  const Cover(this.url, {super.key, this.size = 48, this.radius, this.circle = false, this.icon});
  final String? url;
  final double size;
  final double? radius;
  final bool circle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = radius ?? (appRadius(context) * 0.5).clamp(2, 10).toDouble();
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pal.surfaceHighest.withValues(alpha: 1), pal.surfaceHigh.withValues(alpha: 1)],
        ),
      ),
      child: Icon(icon ?? Icons.music_note_rounded, size: size * .42, color: pal.textMuted),
    );
    final img = url == null
        ? placeholder
        : CachedNetworkImage(
            imageUrl: url!,
            width: size,
            height: size,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 180),
            placeholder: (_, _) => placeholder,
            errorWidget: (_, _, _) => placeholder,
          );
    return ClipRRect(borderRadius: BorderRadius.circular(circle ? size : r), child: img);
  }
}

/// Portada de "Me gusta": degradado con corazón.
class LikedCover extends StatelessWidget {
  const LikedCover({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = (appRadius(context) * 0.5).clamp(2, 10).toDouble();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(pal.accent, const Color(0xFF4A2BD8), 0.55)!,
            Color.lerp(pal.accent, Colors.white, 0.35)!,
          ],
        ),
      ),
      child: Icon(Icons.favorite_rounded, color: Colors.white, size: size * .42),
    );
  }
}

Widget coverFor(CardItem c, double size) =>
    c.id == 'LM' ? LikedCover(size: size) : Cover(c.thumbnail, size: size, circle: c.type == 'artist');

/// Botón circular de reproducir (el del color de acento).
class PlayCircle extends StatelessWidget {
  const PlayCircle({super.key, required this.onPressed, this.size = 48, this.playing = false});
  final VoidCallback? onPressed;
  final double size;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Material(
      color: pal.accent,
      shape: const CircleBorder(),
      elevation: 6,
      shadowColor: Colors.black54,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: pal.onAccent, size: size * .58),
        ),
      ),
    );
  }
}

/// Reacciona al hover (para resaltar filas/tarjetas).
class Hoverable extends StatefulWidget {
  const Hoverable({super.key, required this.builder, this.onEnter, this.onExit});
  final Widget Function(BuildContext context, bool hover) builder;
  final VoidCallback? onEnter;
  final VoidCallback? onExit;
  @override
  State<Hoverable> createState() => _HoverableState();
}

class _HoverableState extends State<Hoverable> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) {
          setState(() => _hover = true);
          widget.onEnter?.call();
        },
        onExit: (_) {
          setState(() => _hover = false);
          widget.onExit?.call();
        },
        child: widget.builder(context, _hover),
      );
}

// ---------------------------------------------------------------------------
// Abrir / reproducir elementos
// ---------------------------------------------------------------------------

void openCard(BuildContext context, CardItem c) {
  switch (c.type) {
    case 'song':
      context.read<PlayerController>().playRadio(c.track!);
    case 'artist':
      AppNav.push(ArtistPage(id: c.id, title: c.title));
    case 'album':
      AppNav.push(CollectionPage.album(c.id, c.title));
    default:
      AppNav.push(CollectionPage.playlist(c.id, c.title));
  }
}

void openAlbum(String id, String title) => AppNav.push(CollectionPage.album(id, title));
void openArtist(String id, String title) => AppNav.push(ArtistPage(id: id, title: title));

/// Reproduce directamente una tarjeta (botón de play sobre la portada).
Future<void> playCard(BuildContext context, CardItem c) async {
  final player = context.read<PlayerController>();
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    switch (c.type) {
      case 'song':
        await player.playRadio(c.track!);
      case 'album':
        await player.playList((await Api.instance.album(c.id)).tracks);
      case 'artist':
        await player.playList((await Api.instance.artist(c.id)).tracks, radio: true);
      default:
        await player.playList((await Api.instance.playlist(c.id)).tracks);
    }
  } catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text('No se pudo reproducir: $e')));
  }
}

void toast(BuildContext context, String msg) => ScaffoldMessenger.maybeOf(context)
    ?.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));

// ---------------------------------------------------------------------------
// Tarjetas y estanterías
// ---------------------------------------------------------------------------

class CardTile extends StatelessWidget {
  const CardTile(this.item, {super.key, this.width = 180});
  final CardItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = appRadius(context);
    final coverSize = width - 24;
    return Hoverable(
      onEnter: item.track == null ? null : () => Api.instance.hoverPrefetch(item.track!.videoId),
      onExit: item.track == null ? null : Api.instance.cancelHoverPrefetch,
      builder: (context, hover) => GestureDetector(
        onTap: () => openCard(context, item),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: width,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hover ? pal.hover : Colors.transparent,
              borderRadius: BorderRadius.circular(r * .75),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(item.type == 'artist' ? coverSize : 8),
                      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    child: coverFor(item, coverSize),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      offset: hover ? Offset.zero : const Offset(0, .35),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 160),
                        opacity: hover ? 1 : 0,
                        child: PlayCircle(size: 46, onPressed: () => playCard(context, item)),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                const SizedBox(height: 3),
                Text(
                  item.type == 'artist' ? 'Artista' : item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: pal.textMuted, fontSize: 13, height: 1.3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 6),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
          ?trailing,
        ]),
      );
}

class Shelf extends StatefulWidget {
  const Shelf(this.section, {super.key});
  final Section section;
  @override
  State<Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<Shelf> {
  final _ctrl = ScrollController();

  void _scroll(double dir) => _ctrl.animateTo(
        (_ctrl.offset + dir * (_ctrl.position.viewportDimension * .8))
            .clamp(0, _ctrl.position.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = context.select<AppSettings, bool>((s) => s.layout == AppLayout.compacta);
    final w = compact ? 160.0 : 188.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          widget.section.title,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            _ArrowBtn(icon: Icons.chevron_left_rounded, onTap: () => _scroll(-1)),
            const SizedBox(width: 6),
            _ArrowBtn(icon: Icons.chevron_right_rounded, onTap: () => _scroll(1)),
          ]),
        ),
        SizedBox(
          height: w + 72,
          child: ListView.builder(
            controller: _ctrl,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: widget.section.items.length,
            itemBuilder: (_, i) => FadeInUp(index: i, child: CardTile(widget.section.items[i], width: w)),
          ),
        ),
      ],
    );
  }
}

class _ArrowBtn extends StatelessWidget {
  const _ArrowBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: context.pal.surfaceHigh,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(4), child: Icon(icon, size: 22)),
        ),
      );
}

class CardGrid extends StatelessWidget {
  const CardGrid(this.items, {super.key, this.header});
  final List<CardItem> items;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final compact = context.select<AppSettings, bool>((s) => s.layout == AppLayout.compacta);
    final w = compact ? 170.0 : 200.0;
    return CustomScrollView(slivers: [
      if (header != null) SliverToBoxAdapter(child: header),
      if (items.isEmpty)
        const SliverFillRemaining(child: Center(child: Text('Nada por aquí todavía')))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: w,
              mainAxisExtent: w + 64,
            ),
            itemCount: items.length,
            itemBuilder: (_, i) => FadeInUp(
              index: i,
              child: LayoutBuilder(builder: (_, box) => CardTile(items[i], width: box.maxWidth)),
            ),
          ),
        ),
    ]);
  }
}

/// Mosaico de accesos rápidos (fila superior de Inicio).
class QuickTile extends StatelessWidget {
  const QuickTile(this.item, {super.key});
  final CardItem item;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = appRadius(context) * .5;
    return Hoverable(
      builder: (context, hover) => Material(
        color: hover ? pal.surfaceHighest : pal.surfaceHigh,
        borderRadius: BorderRadius.circular(r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openCard(context, item),
          child: Row(children: [
            SizedBox(
              width: 56,
              height: 56,
              child: item.id == 'LM'
                  ? const LikedCover(size: 56)
                  : Cover(item.thumbnail, size: 56, radius: 0),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            ),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: hover ? 1 : 0,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PlayCircle(size: 36, onPressed: () => playCard(context, item)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Filas de canciones
// ---------------------------------------------------------------------------

/// Encabezado de la tabla de canciones.
class TrackHeader extends StatelessWidget {
  const TrackHeader({super.key, this.showAlbum = true, this.albumLabel = 'Álbum'});
  final bool showAlbum;
  final String albumLabel;
  @override
  Widget build(BuildContext context) {
    final st = TextStyle(color: context.pal.textMuted, fontSize: 12.5, letterSpacing: .3);
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth > 760 && showAlbum;
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.pal.divider))),
        child: Row(children: [
          SizedBox(width: 32, child: Text('#', style: st, textAlign: TextAlign.center)),
          const SizedBox(width: 12),
          Expanded(flex: 5, child: Text('Título', style: st)),
          if (wide) Expanded(flex: 3, child: Text(albumLabel, style: st)),
          const SizedBox(width: 48),
          SizedBox(width: 48, child: Icon(Icons.schedule_rounded, size: 16, color: context.pal.textMuted)),
          const SizedBox(width: 40),
        ]),
      );
    });
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.index,
    this.showCover = true,
    this.showAlbum = true,
  });
  final Track track;
  final VoidCallback onTap;
  final int? index;
  final bool showCover;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final isCurrent =
        context.select<PlayerController, bool>((c) => c.current?.videoId == track.videoId);
    final playing = context.select<PlayerController, bool>((c) => c.playing);
    final compact = context.select<AppSettings, bool>((s) => s.layout == AppLayout.compacta);
    final r = appRadius(context) * .5;
    final coverSize = compact ? 36.0 : 42.0;

    return Hoverable(
      onEnter: () => Api.instance.hoverPrefetch(track.videoId),
      onExit: Api.instance.cancelHoverPrefetch,
      builder: (context, hover) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: hover ? pal.hover : Colors.transparent,
          borderRadius: BorderRadius.circular(r),
          child: InkWell(
            borderRadius: BorderRadius.circular(r),
            onTap: onTap,
            onDoubleTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 3 : 6),
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth > 740 && showAlbum && track.album != null;
                return Row(children: [
                  SizedBox(
                    width: 32,
                    child: Center(
                      child: hover
                          ? Icon(isCurrent && playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 20)
                          : isCurrent && playing
                              ? const NowPlayingBars(size: 20)
                              : isCurrent
                                  ? Text(index == null ? '•' : '${index! + 1}',
                                      style: TextStyle(color: pal.accent, fontSize: 14, fontWeight: FontWeight.w700))
                              : Text(index == null ? '' : '${index! + 1}',
                                  style: TextStyle(color: pal.textMuted, fontSize: 14)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (showCover) ...[
                    Cover(track.thumbnail, size: coverSize, radius: 4),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: 5,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: isCurrent ? pal.accent : pal.text)),
                      const SizedBox(height: 2),
                      ArtistLinks(track: track, color: hover ? pal.text : pal.textMuted),
                    ]),
                  ),
                  if (wide)
                    Expanded(
                      flex: 3,
                      child: track.albumId == null
                          ? Text(track.album!, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: pal.textMuted, fontSize: 13.5))
                          : _Link(
                              text: track.album!,
                              onTap: () => openAlbum(track.albumId!, track.album!),
                              color: hover ? pal.text : pal.textMuted),
                    ),
                  SizedBox(
                    width: 48,
                    child: (hover || track.liked)
                        ? LikeButton(track: track, size: 18)
                        : const SizedBox(),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(track.duration ?? '',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: pal.textMuted, fontSize: 13.5)),
                  ),
                  SizedBox(
                    width: 40,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      opacity: hover ? 1 : 0,
                      child: TrackMenu(track: track),
                    ),
                  ),
                ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Abre el álbum de [t] (lo averigua si la lista no lo traía).
/// [before] se ejecuta justo antes de navegar (p. ej. cerrar la pantalla completa).
Future<void> goToAlbum(BuildContext context, Track t, {VoidCallback? before}) async {
  if (t.albumId == null) {
    try {
      t.enrich(await Api.instance.trackInfo(t.videoId));
    } catch (_) {}
  }
  if (t.albumId == null) {
    if (context.mounted) toast(context, 'Esta canción no tiene álbum');
    return;
  }
  before?.call();
  openAlbum(t.albumId!, t.album ?? '');
}

Future<void> goToArtist(BuildContext context, Track t, ArtistRef? a, {VoidCallback? before}) async {
  var id = a?.id;
  var name = a?.name ?? t.artists;
  if (id == null) {
    try {
      t.enrich(await Api.instance.trackInfo(t.videoId));
    } catch (_) {}
    final match = t.artistList.where((x) => x.id != null && (a == null || x.name == a.name));
    id = match.isNotEmpty ? match.first.id : t.artistId;
    if (match.isNotEmpty) name = match.first.name;
  }
  if (id == null) {
    if (context.mounted) toast(context, 'No se encontró la página del artista');
    return;
  }
  before?.call();
  openArtist(id, name);
}

/// Artistas de una canción, cada uno enlazado a su página.
class ArtistLinks extends StatelessWidget {
  const ArtistLinks({
    super.key,
    required this.track,
    this.style,
    this.before,
    this.color,
    this.textAlign,
    this.singleLine = true,
  });
  final Track track;
  final TextStyle? style;
  final Color? color;
  final VoidCallback? before;
  final TextAlign? textAlign;

  /// Una sola línea (recorta con "…"); si es false, se reparte en varias.
  final bool singleLine;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? const TextStyle(fontSize: 13.5)).copyWith(color: color ?? context.pal.textMuted);
    final refs = track.artistList.isNotEmpty ? track.artistList : [ArtistRef(track.artists, track.artistId)];
    final parts = <Widget>[
      for (var i = 0; i < refs.length; i++) ...[
        if (singleLine)
          Flexible(
            child: _Link(text: refs[i].name, color: base.color!, style: base,
                onTap: () => goToArtist(context, track, refs[i], before: before)),
          )
        else
          _Link(text: refs[i].name, color: base.color!, style: base,
              onTap: () => goToArtist(context, track, refs[i], before: before)),
        if (i < refs.length - 1) Text(', ', style: base),
      ],
    ];
    if (singleLine) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: textAlign == TextAlign.center ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: parts,
      );
    }
    return Wrap(
      alignment: textAlign == TextAlign.center ? WrapAlignment.center : WrapAlignment.start,
      children: parts,
    );
  }
}

/// Título de la canción enlazado a su álbum.
class TitleLink extends StatelessWidget {
  const TitleLink({super.key, required this.track, required this.style, this.before, this.maxLines = 1, this.textAlign});
  final Track track;
  final TextStyle style;
  final VoidCallback? before;
  final int maxLines;
  final TextAlign? textAlign;
  @override
  Widget build(BuildContext context) => _Link(
        text: track.title,
        color: style.color ?? context.pal.text,
        style: style,
        maxLines: maxLines,
        textAlign: textAlign,
        onTap: () => goToAlbum(context, track, before: before),
      );
}

class _Link extends StatefulWidget {
  const _Link({required this.text, required this.onTap, required this.color, this.style, this.maxLines = 1, this.textAlign});
  final String text;
  final VoidCallback onTap;
  final Color color;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;
  @override
  State<_Link> createState() => _LinkState();
}

class _LinkState extends State<_Link> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _h = true),
        onExit: (_) => setState(() => _h = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Text(widget.text,
              maxLines: widget.maxLines,
              textAlign: widget.textAlign,
              overflow: TextOverflow.ellipsis,
              style: (widget.style ?? const TextStyle(fontSize: 13.5)).copyWith(
                color: _h ? context.pal.text : widget.color,
                decoration: _h ? TextDecoration.underline : null,
                decorationColor: _h ? context.pal.text : widget.color,
              )),
        ),
      );
}

class LikeButton extends StatefulWidget {
  const LikeButton({super.key, required this.track, this.size = 20, this.debugTarget = false});
  final Track track;
  final double size;
  final bool debugTarget;
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

/// Depuración: al incrementarse, el botón "Me gusta" de la barra se pulsa solo.
final debugLikeTap = ValueNotifier<int>(0);

class _LikeButtonState extends State<LikeButton> {
  bool _burst = false;

  @override
  void initState() {
    super.initState();
    if (widget.debugTarget) debugLikeTap.addListener(_toggle);
  }

  @override
  void dispose() {
    if (widget.debugTarget) debugLikeTap.removeListener(_toggle);
    super.dispose();
  }

  void _toggle() {
    final willLike = !widget.track.liked;
    context.read<PlayerController>().toggleLikeFor(widget.track);
    if (willLike) setState(() => _burst = true);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<PlayerController>(); // refresca al cambiar el estado
    final pal = context.pal;
    final t = widget.track;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
      IconButton(
        tooltip: t.liked ? 'Quitar de Me gusta' : 'Añadir a Me gusta',
        iconSize: widget.size,
        visualDensity: VisualDensity.compact,
        onPressed: _toggle,
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (c, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.elasticOut, reverseCurve: Curves.easeIn),
            child: c,
          ),
          child: Icon(
            t.liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(t.liked),
            color: t.liked ? pal.accent : pal.textMuted,
          ),
        ),
      ),
      // Centrado sobre el botón, sin cambiar el tamaño de nada alrededor.
      if (_burst)
        Positioned(
          left: -widget.size,
          right: -widget.size,
          top: -widget.size,
          bottom: -widget.size,
          child: Center(
            child: HeartBurst(
              size: widget.size * 3.2,
              onDone: () {
                if (mounted) setState(() => _burst = false);
              },
            ),
          ),
        ),
    ]);
  }
}

class TrackMenu extends StatelessWidget {
  const TrackMenu({super.key, required this.track});
  final Track track;

  @override
  Widget build(BuildContext context) {
    final c = context.read<PlayerController>();
    PopupMenuItem<String> item(String v, IconData icon, String label) => PopupMenuItem(
          value: v,
          height: 40,
          child: Row(children: [Icon(icon, size: 18), const SizedBox(width: 12), Text(label)]),
        );
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_horiz_rounded, size: 20),
      tooltip: 'Más opciones',
      onSelected: (v) {
        switch (v) {
          case 'radio':
            c.playRadio(track);
          case 'next':
            c.addNext(track);
            toast(context, 'Se reproducirá a continuación');
          case 'queue':
            c.addToQueue(track);
            toast(context, 'Añadida a la cola');
          case 'like':
            c.toggleLikeFor(track);
          case 'album':
            openAlbum(track.albumId!, track.album ?? '');
          case 'artist':
            openArtist(track.artistId!, track.artists);
        }
      },
      itemBuilder: (_) => [
        item('next', Icons.playlist_play_rounded, 'Reproducir a continuación'),
        item('queue', Icons.queue_music_rounded, 'Añadir a la cola'),
        item('radio', Icons.radio_rounded, 'Ir a la radio de la canción'),
        item('like', track.liked ? Icons.heart_broken_rounded : Icons.favorite_border_rounded,
            track.liked ? 'Quitar de Me gusta' : 'Añadir a Me gusta'),
        if (track.albumId != null) item('album', Icons.album_rounded, 'Ir al álbum'),
        if (track.artistId != null) item('artist', Icons.person_rounded, 'Ir al artista'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Carga asíncrona
// ---------------------------------------------------------------------------

class Async<T> extends StatefulWidget {
  const Async({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;

  @override
  State<Async<T>> createState() => _AsyncState<T>();
}

class _AsyncState<T> extends State<Async<T>> {
  late Future<T> _f = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.cloud_off_rounded, size: 40, color: context.pal.textMuted),
                const SizedBox(height: 12),
                Text('${snap.error}', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () => setState(() => _f = widget.load()),
                  child: const Text('Reintentar'),
                ),
              ]),
            ),
          );
        }
        if (!snap.hasData) return const _Skeleton();
        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _f = widget.load());
            await _f;
          },
          child: widget.builder(context, snap.data as T),
        );
      },
    );
  }
}

/// Placeholder animado mientras carga.
class _Skeleton extends StatefulWidget {
  const _Skeleton();
  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return AnimatedBuilder(
      animation: _a,
      builder: (context, _) {
        final c = Color.lerp(pal.surfaceHigh, pal.surfaceHighest, _a.value)!;
        Widget box(double w, double h, [double r = 6]) => Container(
            width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(r)));
        return ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            box(260, 34),
            const SizedBox(height: 28),
            for (var row = 0; row < 3; row++) ...[
              box(180, 22),
              const SizedBox(height: 14),
              SizedBox(
                height: 220,
                child: Row(children: [
                  for (var i = 0; i < 6; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        box(160, 160, 8),
                        const SizedBox(height: 10),
                        box(120, 12),
                        const SizedBox(height: 6),
                        box(80, 10),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 18),
            ],
          ],
        );
      },
    );
  }
}
