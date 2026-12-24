import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../player.dart';
import '../settings.dart';
import '../theme.dart';
import 'anim.dart';
import 'widgets.dart';

enum RightPanelTab { playing, queue, lyrics }

/// Estado del panel derecho, compartido entre la barra y el shell.
/// Con ventana ancha el panel va fijo a la derecha (ajuste persistente);
/// con ventana estrecha se abre flotando encima del contenido.
class PanelState extends ChangeNotifier {
  RightPanelTab tab = RightPanelTab.playing;

  /// La ventana no tiene sitio para el panel fijo (lo decide el shell).
  bool narrow = false;
  bool overlayOpen = false;

  bool get visible => narrow ? overlayOpen : AppSettings.instance.showRightPanel;

  /// Cambia de pestaña sin abrir/cerrar el panel.
  void select(RightPanelTab t) {
    tab = t;
    notifyListeners();
  }

  void close() {
    if (narrow) {
      overlayOpen = false;
      notifyListeners();
    } else {
      AppSettings.instance.update((s) => s.showRightPanel = false);
    }
  }

  void show(RightPanelTab t) {
    if (visible && tab == t) {
      close();
      return;
    }
    tab = t;
    if (narrow) {
      overlayOpen = true;
    } else if (!AppSettings.instance.showRightPanel) {
      AppSettings.instance.update((s) => s.showRightPanel = true);
    }
    notifyListeners();
  }
}

// ---------------------------------------------------------------------------
// Barra inferior
// ---------------------------------------------------------------------------

class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final t = c.current;
    final pal = context.pal;
    if (t == null) return const SizedBox(height: 0);

    return SizedBox(
      height: 88,
      child: LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 900;
        return Row(children: [
          // --- canción actual ---
          SizedBox(
            width: narrow ? box.maxWidth * .32 : box.maxWidth * .28,
            child: Row(children: [
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => openFullscreenPlayer(context),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Hero(
                    tag: 'cover',
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween(begin: .92, end: 1.0).animate(a), child: c),
                      ),
                      child: Cover(t.thumbnail, key: ValueKey(t.videoId), size: 58, radius: 6),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      layoutBuilder: (cur, prev) => Stack(alignment: Alignment.centerLeft, children: [...prev, ?cur]),
                      child: TitleLink(
                        key: ValueKey(t.videoId),
                        track: t,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: pal.text),
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (c.error != null)
                      Text(c.error!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: Colors.redAccent))
                    else
                      ArtistLinks(track: t, style: const TextStyle(fontSize: 12.5)),
                  ],
                ),
              ),
              LikeButton(track: t, size: 20, debugTarget: true),
            ]),
          ),
          // --- controles ---
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _SmallBtn(
                  tooltip: 'Aleatorio',
                  icon: Icons.shuffle_rounded,
                  active: c.shuffle,
                  onTap: c.toggleShuffle,
                ),
                _SmallBtn(tooltip: 'Anterior', icon: Icons.skip_previous_rounded, size: 28, onTap: c.previous),
                const SizedBox(width: 6),
                _MainPlayButton(c: c),
                const SizedBox(width: 6),
                _SmallBtn(tooltip: 'Siguiente', icon: Icons.skip_next_rounded, size: 28, onTap: c.next),
                _SmallBtn(
                  tooltip: switch (c.repeat) {
                    LoopMode.off => 'Repetir',
                    LoopMode.all => 'Repetir una',
                    LoopMode.one => 'No repetir',
                  },
                  icon: c.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                  active: c.repeat != LoopMode.off,
                  onTap: c.cycleRepeat,
                ),
              ]),
              const SizedBox(height: 4),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: const SeekBar()),
            ]),
          ),
          // --- extras ---
          SizedBox(
            width: narrow ? box.maxWidth * .22 : box.maxWidth * .28,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (box.maxWidth > 640)
                _PanelBtn(tab: RightPanelTab.playing, icon: Icons.slideshow_rounded, tooltip: 'Vista Reproduciendo'),
              _PanelBtn(tab: RightPanelTab.lyrics, icon: Icons.lyrics_outlined, tooltip: 'Letra'),
              _PanelBtn(tab: RightPanelTab.queue, icon: Icons.queue_music_rounded, tooltip: 'Cola'),
              if (!narrow) const _Volume(),
              _SmallBtn(
                tooltip: 'Pantalla completa',
                icon: Icons.open_in_full_rounded,
                size: 18,
                onTap: () => openFullscreenPlayer(context),
              ),
              const SizedBox(width: 12),
            ]),
          ),
        ]);
      }),
    );
  }
}

class _MainPlayButton extends StatefulWidget {
  const _MainPlayButton({required this.c});
  final PlayerController c;
  @override
  State<_MainPlayButton> createState() => _MainPlayButtonState();
}

class _MainPlayButtonState extends State<_MainPlayButton> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: widget.c.playing ? 1 : 0,
  );

  @override
  void didUpdateWidget(covariant _MainPlayButton old) {
    super.didUpdateWidget(old);
    widget.c.playing ? _a.forward() : _a.reverse();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final c = widget.c;
    final busy = c.loading || c.buffering;
    final fg = pal.surface.withValues(alpha: 1);
    return Hoverable(
      builder: (context, hover) => AnimatedScale(
        scale: hover ? 1.07 : 1,
        duration: const Duration(milliseconds: 140),
        child: Material(
          color: pal.text,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: c.playPause,
            child: SizedBox(
              width: 38,
              height: 38,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: busy
                    ? Padding(
                        key: const ValueKey('busy'),
                        padding: const EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
                      )
                    : Center(
                        key: const ValueKey('icon'),
                        child: AnimatedIcon(icon: AnimatedIcons.play_pause, progress: _a, color: fg, size: 24),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallBtn extends StatelessWidget {
  const _SmallBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.active = false,
    this.size = 20,
  });
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Stack(alignment: Alignment.bottomCenter, children: [
      IconButton(
        tooltip: tooltip,
        iconSize: size,
        onPressed: onTap,
        color: active ? pal.accent : pal.text.withValues(alpha: .75),
        hoverColor: Colors.transparent,
        icon: Icon(icon),
      ),
      if (active)
        Positioned(
          bottom: 4,
          child: Container(width: 4, height: 4, decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle)),
        ),
    ]);
  }
}

class _PanelBtn extends StatelessWidget {
  const _PanelBtn({required this.tab, required this.icon, required this.tooltip});
  final RightPanelTab tab;
  final IconData icon;
  final String tooltip;
  @override
  Widget build(BuildContext context) {
    final panel = context.watch<PanelState>();
    context.watch<AppSettings>();
    return _SmallBtn(
      tooltip: tooltip,
      icon: icon,
      size: 19,
      active: panel.visible && panel.tab == tab,
      onTap: () => panel.show(tab),
    );
  }
}

class _Volume extends StatefulWidget {
  const _Volume();
  @override
  State<_Volume> createState() => _VolumeState();
}

class _VolumeState extends State<_Volume> {
  double _beforeMute = 80;
  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final v = c.volume.clamp(0, 100).toDouble();
    return Row(mainAxisSize: MainAxisSize.min, children: [
      _SmallBtn(
        tooltip: v == 0 ? 'Activar sonido' : 'Silenciar',
        icon: v == 0
            ? Icons.volume_off_rounded
            : (v < 50 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
        size: 20,
        onTap: () {
          if (v > 0) {
            _beforeMute = v;
            c.setVolume(0);
          } else {
            c.setVolume(_beforeMute);
          }
        },
      ),
      SizedBox(width: 110, child: _HoverSlider(value: v, max: 100, onChanged: c.setVolume)),
    ]);
  }
}

/// Slider que se pinta del color de acento al pasar el ratón (estilo Spotify).
class _HoverSlider extends StatefulWidget {
  const _HoverSlider({required this.value, required this.max, this.onChanged, this.onChangeEnd});
  final double value;
  final double max;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  @override
  State<_HoverSlider> createState() => _HoverSliderState();
}

class _HoverSliderState extends State<_HoverSlider> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: _hover ? pal.accent : pal.text,
          thumbShape: RoundSliderThumbShape(enabledThumbRadius: _hover ? 6 : 0, elevation: 0),
          trackHeight: 4,
          trackShape: const RoundedRectSliderTrackShape(),
          padding: EdgeInsets.zero,
        ),
        child: SizedBox(
          height: 20,
          child: Slider(
            value: widget.value.clamp(0, widget.max),
            max: widget.max,
            onChanged: widget.onChanged,
            onChangeEnd: widget.onChangeEnd,
          ),
        ),
      ),
    );
  }
}

class SeekBar extends StatefulWidget {
  const SeekBar({super.key, this.big = false});
  final bool big;
  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final pal = context.pal;
    final total = c.duration.inMilliseconds.toDouble();
    final ts = TextStyle(fontSize: widget.big ? 13 : 11.5, color: pal.textMuted, fontFeatures: const [FontFeature.tabularFigures()]);
    return ValueListenableBuilder<Duration>(
      valueListenable: c.positionNotifier,
      builder: (context, pos, _) {
        final v = (_dragging ?? pos.inMilliseconds.toDouble()).clamp(0.0, total > 0 ? total : 1.0);
        return Row(children: [
          SizedBox(width: 44, child: Text(fmt(Duration(milliseconds: v.toInt())), textAlign: TextAlign.right, style: ts)),
          const SizedBox(width: 10),
          Expanded(
            child: _HoverSlider(
              value: v,
              max: total > 0 ? total : 1.0,
              onChanged: total > 0 ? (x) => setState(() => _dragging = x) : null,
              onChangeEnd: (x) {
                c.seek(Duration(milliseconds: x.toInt()));
                setState(() => _dragging = null);
              },
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 44, child: Text(fmt(c.duration), style: ts)),
        ]);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Panel derecho
// ---------------------------------------------------------------------------

class NowPlayingPanel extends StatelessWidget {
  const NowPlayingPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final panel = context.watch<PanelState>();
    final pal = context.pal;
    final title = switch (panel.tab) {
      RightPanelTab.playing => 'Reproduciendo',
      RightPanelTab.queue => 'Cola',
      RightPanelTab.lyrics => 'Letra',
    };
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
        child: Row(children: [
          Expanded(
            child: Text(title,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          SegmentedButton<RightPanelTab>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              side: BorderSide(color: pal.divider),
              selectedBackgroundColor: pal.surfaceHighest,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            segments: const [
              ButtonSegment(value: RightPanelTab.playing, icon: Icon(Icons.album_rounded, size: 16), tooltip: 'Reproduciendo'),
              ButtonSegment(value: RightPanelTab.queue, icon: Icon(Icons.queue_music_rounded, size: 16), tooltip: 'Cola'),
              ButtonSegment(value: RightPanelTab.lyrics, icon: Icon(Icons.lyrics_outlined, size: 16), tooltip: 'Letra'),
            ],
            selected: {panel.tab},
            onSelectionChanged: (s) => panel.select(s.first),
          ),
          IconButton(
            tooltip: 'Cerrar',
            iconSize: 18,
            onPressed: context.read<PanelState>().close,
            icon: const Icon(Icons.close_rounded),
          ),
        ]),
      ),
      Expanded(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: switch (panel.tab) {
            RightPanelTab.playing => const _PlayingView(key: ValueKey('p')),
            RightPanelTab.queue => const QueueList(key: ValueKey('q')),
            RightPanelTab.lyrics => const _LyricsTab(key: ValueKey('l')),
          },
        ),
      ),
    ]);
  }
}

class _PlayingView extends StatelessWidget {
  const _PlayingView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final t = c.current;
    final pal = context.pal;
    if (t == null) return const Center(child: Text('Nada sonando'));
    final upNext = c.hasNext ? c.queue[c.index + 1] : null;
    final r = appRadius(context);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
      LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTap: () => openFullscreenPlayer(context),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(r * .75),
              boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 24, offset: Offset(0, 8))],
            ),
            child: Cover(t.bigThumbnail, size: box.maxWidth, radius: r * .75),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            TitleLink(
              track: t,
              maxLines: 2,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -.3, color: pal.text),
            ),
            const SizedBox(height: 4),
            ArtistLinks(track: t, style: const TextStyle(fontSize: 14.5), singleLine: false),
          ]),
        ),
        LikeButton(track: t, size: 24),
      ]),
      const SizedBox(height: 18),
      // tarjeta de letra
      _InfoCard(
        title: 'Letra',
        onTap: () {
          context.read<PanelState>().select(RightPanelTab.lyrics);
        },
        child: SizedBox(
          height: 120,
          child: ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.transparent],
              stops: [.55, 1],
            ).createShader(r),
            blendMode: BlendMode.dstIn,
            child: _LyricsText(videoId: t.videoId, preview: true, key: ValueKey('lp${t.videoId}')),
          ),
        ),
      ),
      if (upNext != null) ...[
        const SizedBox(height: 12),
        _InfoCard(
          title: 'Siguiente en la cola',
          action: 'Abrir cola',
          onTap: () {
            context.read<PanelState>().select(RightPanelTab.queue);
          },
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Cover(upNext.thumbnail, size: 44, radius: 4),
            title: Text(upNext.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(upNext.artists, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => c.jumpTo(c.index + 1),
          ),
        ),
      ],
      if (t.albumId != null) ...[
        const SizedBox(height: 12),
        _InfoCard(
          title: 'Del álbum',
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.album_rounded),
            title: Text(t.album ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => openAlbum(t.albumId!, t.album ?? ''),
          ),
        ),
      ],
    ]);
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.child, this.action, this.onTap});
  final String title;
  final Widget child;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Material(
      color: pal.surfaceHigh,
      borderRadius: BorderRadius.circular(appRadius(context) * .75),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (action != null)
                Text(action!, style: TextStyle(color: pal.textMuted, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 8),
            child,
          ]),
        ),
      ),
    );
  }
}

class QueueList extends StatelessWidget {
  const QueueList({super.key, this.dense = false});
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final pal = context.pal;
    if (c.current == null) return const Center(child: Text('La cola está vacía'));
    final rest = c.queue.length - c.index - 1;
    return CustomScrollView(slivers: [
      const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Text('Sonando ahora', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
      SliverToBoxAdapter(child: _QueueRow(track: c.current!, index: c.index, current: true)),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Text(rest > 0 ? 'A continuación · $rest' : 'No hay más canciones',
              style: TextStyle(fontWeight: FontWeight.w700, color: rest > 0 ? pal.text : pal.textMuted)),
        ),
      ),
      SliverReorderableList(
        itemCount: rest,
        onReorderItem: (from, to) => c.move(c.index + 1 + from, c.index + 1 + to),
        itemBuilder: (context, i) {
          final qi = c.index + 1 + i;
          return ReorderableDelayedDragStartListener(
            key: ValueKey('${c.queue[qi].videoId}-$qi'),
            index: i,
            child: _QueueRow(track: c.queue[qi], index: qi),
          );
        },
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 16)),
    ]);
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({required this.track, required this.index, this.current = false});
  final Track track;
  final int index;
  final bool current;
  @override
  Widget build(BuildContext context) {
    final c = context.read<PlayerController>();
    final pal = context.pal;
    return Hoverable(
      builder: (context, hover) => Material(
        color: hover ? pal.hover : Colors.transparent,
        child: InkWell(
          onTap: current ? null : () => c.jumpTo(index),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(children: [
              Cover(track.thumbnail, size: 44, radius: 4),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: current ? pal.accent : pal.text, fontWeight: FontWeight.w500)),
                  Text(track.artists,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: pal.textMuted, fontSize: 12.5)),
                ]),
              ),
              if (!current && hover)
                IconButton(
                  tooltip: 'Quitar de la cola',
                  iconSize: 18,
                  onPressed: () => c.removeAt(index),
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
              if (current) NowPlayingBars(size: 20, playing: context.select<PlayerController, bool>((c) => c.playing)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _LyricsTab extends StatelessWidget {
  const _LyricsTab({super.key});
  @override
  Widget build(BuildContext context) {
    final id = context.select<PlayerController, String?>((c) => c.current?.videoId);
    if (id == null) return const SizedBox();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: _LyricsText(videoId: id, key: ValueKey('lt$id')),
    );
  }
}

final _lyricsCache = <String, Future<String?>>{};

class _LyricsText extends StatelessWidget {
  const _LyricsText({super.key, required this.videoId, this.preview = false, this.big = false});
  final String videoId;
  final bool preview;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return FutureBuilder<String?>(
      future: _lyricsCache.putIfAbsent(videoId, () => Api.instance.lyrics(videoId)),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
        }
        final text = snap.data;
        if (snap.hasError || text == null) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Text('No hay letra disponible para esta canción.', style: TextStyle(color: pal.textMuted)),
          );
        }
        return Text(
          preview ? text.split('\n').take(6).join('\n') : text,
          style: TextStyle(
            fontSize: big ? 26 : (preview ? 16 : 18),
            height: 1.55,
            fontWeight: big || !preview ? FontWeight.w700 : FontWeight.w600,
            color: big ? Colors.white : pal.text,
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Pantalla completa
// ---------------------------------------------------------------------------

void openFullscreenPlayer(BuildContext context) {
  if (context.read<PlayerController>().current == null) return;
  Navigator.of(context, rootNavigator: true).push(PageRouteBuilder(
    opaque: false,
    pageBuilder: (_, _, _) => const FullscreenPlayer(),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 1.04, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
    transitionDuration: const Duration(milliseconds: 280),
  ));
}

enum _FsSide { none, queue, lyrics }

/// Reproductor a pantalla completa. Arriba a la derecha, un grupo de iconos
/// pequeños activa la cola, la letra y el videoclip sin tapar la vista.
class FullscreenPlayer extends StatefulWidget {
  const FullscreenPlayer({super.key});
  @override
  State<FullscreenPlayer> createState() => _FullscreenPlayerState();
}

class _FullscreenPlayerState extends State<FullscreenPlayer> {
  // Depuración: MILIAN_MUSIC_FS=queue|lyrics abre ese panel al entrar.
  _FsSide _side = _FsSide.values.asNameMap()[Platform.environment['MILIAN_MUSIC_FS']] ?? _FsSide.none;
  bool _chrome = true;
  Timer? _idle;
  late final PlayerController _c = context.read<PlayerController>();
  bool _wasVideo = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onPlayer);
  }

  /// Cuando el video aparece, arranca la cuenta atrás para ocultar controles.
  void _onPlayer() {
    final v = _videoVisible;
    if (v && !_wasVideo) _poke();
    if (!v && !_chrome && mounted) setState(() => _chrome = true);
    _wasVideo = v;
  }

  @override
  void dispose() {
    _c.removeListener(_onPlayer);
    _idle?.cancel();
    // El video solo se ve aquí: al salir se vuelve a solo audio (misma posición).
    if (_c.videoMode) _c.setVideoMode(false);
    super.dispose();
  }

  bool get _videoVisible => _c.videoMode && _c.videoMessage == null && !_c.videoLoading;

  /// Con el video a la vista, los controles se ocultan tras 3 s sin mover el ratón.
  void _poke() {
    if (!_chrome) setState(() => _chrome = true);
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 3), () {
      if (mounted && _videoVisible && _side == _FsSide.none) setState(() => _chrome = false);
    });
  }

  void _toggleSide(_FsSide s) {
    setState(() => _side = _side == s ? _FsSide.none : s);
    _poke();
  }

  void _toggleVideo() {
    _c.setVideoMode(!_c.videoMode);
    _poke();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final t = c.current;
    final pal = context.pal;
    if (t == null) return const SizedBox();
    final onDark = pal.copyWith(
      text: Colors.white,
      textMuted: Colors.white70,
      surfaceHigh: Colors.white.withValues(alpha: .08),
      surfaceHighest: Colors.white.withValues(alpha: .14),
    );
    final showChrome = _chrome || !_videoVisible;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
        const SingleActivator(LogicalKeyboardKey.keyQ): () => _toggleSide(_FsSide.queue),
        const SingleActivator(LogicalKeyboardKey.keyL): () => _toggleSide(_FsSide.lyrics),
        const SingleActivator(LogicalKeyboardKey.keyV): _toggleVideo,
      },
      child: Focus(
        autofocus: true,
        child: MouseRegion(
          cursor: showChrome ? MouseCursor.defer : SystemMouseCursors.none,
          onHover: (_) => _poke(),
          child: Theme(
            data: Theme.of(context).copyWith(extensions: [onDark]),
            child: Material(
              color: Colors.black,
              child: Stack(fit: StackFit.expand, children: [
                // Fondo: portada difuminada (o negro con el video)
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 500),
                  opacity: _videoVisible ? .35 : 1,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 800),
                    child: ImageFiltered(
                      key: ValueKey(t.videoId),
                      imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70, tileMode: TileMode.decal),
                      child: t.thumbnail == null
                          ? Container(color: pal.surface)
                          : CachedNetworkImage(
                              imageUrl: t.bigThumbnail!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                            ),
                    ),
                  ),
                ),
                Container(color: Colors.black.withValues(alpha: .45)),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(32, 20, 32, 24),
                    child: Column(children: [
                      // --- barra superior ---
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: showChrome ? 1 : 0,
                        child: IgnorePointer(
                          ignoring: !showChrome,
                          child: Row(children: [
                            IconButton(
                              tooltip: 'Cerrar (Esc)',
                              color: Colors.white,
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Center(
                                child: t.album == null
                                    ? const Text('Reproduciendo',
                                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600, letterSpacing: .4))
                                    : Tooltip(
                                        message: 'Ir al álbum',
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(6),
                                          onTap: () => goToAlbum(context, t, before: () => Navigator.of(context).maybePop()),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            child: Text(t.album!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    color: Colors.white70, fontWeight: FontWeight.w600, letterSpacing: .4)),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _ViewToggles(
                              side: _side,
                              video: c.videoMode,
                              videoBusy: c.videoLoading,
                              onQueue: () => _toggleSide(_FsSide.queue),
                              onLyrics: () => _toggleSide(_FsSide.lyrics),
                              onVideo: _toggleVideo,
                            ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // --- contenido ---
                      Expanded(
                        child: Row(children: [
                          Expanded(child: _FsMedia(sideOpen: _side != _FsSide.none, chrome: showChrome)),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            child: _side == _FsSide.none
                                ? const SizedBox(width: 0)
                                : Padding(
                                    padding: const EdgeInsets.only(left: 28),
                                    child: SizedBox(width: 400, child: _FsSidePanel(side: _side, videoId: t.videoId)),
                                  ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      // --- controles ---
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 250),
                        opacity: showChrome ? 1 : 0,
                        child: IgnorePointer(
                          ignoring: !showChrome,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 820),
                            child: Column(children: [
                              const SeekBar(big: true),
                              const SizedBox(height: 8),
                              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                LikeButton(track: t, size: 26),
                                const SizedBox(width: 18),
                                _SmallBtn(tooltip: 'Aleatorio', icon: Icons.shuffle_rounded, size: 26,
                                    active: c.shuffle, onTap: c.toggleShuffle),
                                _SmallBtn(tooltip: 'Anterior', icon: Icons.skip_previous_rounded, size: 40, onTap: c.previous),
                                const SizedBox(width: 12),
                                Transform.scale(scale: 1.6, child: _MainPlayButton(c: c)),
                                const SizedBox(width: 12),
                                _SmallBtn(tooltip: 'Siguiente', icon: Icons.skip_next_rounded, size: 40, onTap: c.next),
                                _SmallBtn(
                                  tooltip: 'Repetir',
                                  icon: c.repeat == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                                  size: 26,
                                  active: c.repeat != LoopMode.off,
                                  onTap: c.cycleRepeat,
                                ),
                                const SizedBox(width: 18),
                                const _Volume(),
                              ]),
                            ]),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grupo compacto de iconos: Cola · Letra · Video.
class _ViewToggles extends StatelessWidget {
  const _ViewToggles({
    required this.side,
    required this.video,
    required this.videoBusy,
    required this.onQueue,
    required this.onLyrics,
    required this.onVideo,
  });
  final _FsSide side;
  final bool video;
  final bool videoBusy;
  final VoidCallback onQueue;
  final VoidCallback onLyrics;
  final VoidCallback onVideo;

  @override
  Widget build(BuildContext context) {
    final accent = context.pal.accent;
    Widget btn(IconData icon, String tip, bool on, VoidCallback tap, {bool busy = false}) => Tooltip(
          message: tip,
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 34,
              height: 30,
              decoration: BoxDecoration(
                color: on ? accent.withValues(alpha: .9) : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
              child: busy
                  ? const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(icon, size: 17, color: on ? context.pal.onAccent : Colors.white.withValues(alpha: .85)),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        btn(Icons.queue_music_rounded, 'Cola (Q)', side == _FsSide.queue, onQueue),
        btn(Icons.lyrics_outlined, 'Letra (L)', side == _FsSide.lyrics, onLyrics),
        btn(Icons.smart_display_outlined, 'Videoclip (V)', video, onVideo, busy: videoBusy),
      ]),
    );
  }
}

/// Zona principal: el videoclip o la portada con título.
class _FsMedia extends StatelessWidget {
  const _FsMedia({required this.sideOpen, required this.chrome});
  final bool sideOpen;
  final bool chrome;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PlayerController>();
    final t = c.current!;
    final showVideo = c.videoMode && c.videoMessage == null && !c.videoLoading;

    final title = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleLink(
          track: t,
          maxLines: 2,
          textAlign: TextAlign.center,
          before: () => Navigator.of(context).maybePop(),
          style: TextStyle(
              color: Colors.white, fontSize: sideOpen ? 26 : 34, fontWeight: FontWeight.w900, letterSpacing: -.8),
        ),
        const SizedBox(height: 6),
        ArtistLinks(
          track: t,
          singleLine: false,
          textAlign: TextAlign.center,
          color: Colors.white70,
          style: const TextStyle(fontSize: 17),
          before: () => Navigator.of(context).maybePop(),
        ),
      ],
    );

    if (showVideo) {
      return Column(children: [
        Expanded(
          child: Hero(
            tag: 'cover',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Video(
                controller: c.videoController,
                controls: NoVideoControls,
                fill: Colors.transparent,
                pauseUponEnteringBackgroundMode: false,
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          child: chrome
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: TitleLink(
                        track: t,
                        before: () => Navigator.of(context).maybePop(),
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Text('  ·  ', style: TextStyle(color: Colors.white70, fontSize: 16)),
                    Flexible(
                      child: ArtistLinks(
                        track: t,
                        color: Colors.white70,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        before: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ]),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]);
    }

    return LayoutBuilder(builder: (context, box) {
      final coverSize = (sideOpen ? box.maxWidth * .62 : box.maxWidth * .6).clamp(160.0, box.maxHeight - 170);
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(alignment: Alignment.center, children: [
            Hero(
              tag: 'cover',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 60, offset: Offset(0, 20))],
                ),
                child: Cover(t.bigThumbnail, size: coverSize, radius: 12),
              ),
            ),
            if (c.videoLoading)
              Container(
                width: coverSize,
                height: coverSize,
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                child: const Center(child: MusicLoader(size: 90, label: 'Cargando videoclip…')),
              ),
          ]),
          const SizedBox(height: 22),
          title,
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: c.videoMode && c.videoMessage != null
                ? Container(
                    key: const ValueKey('msg'),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.videocam_off_outlined, size: 16, color: Colors.white70),
                      const SizedBox(width: 8),
                      Text(c.videoMessage!, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    ]),
                  )
                : AnimatedOpacity(
                    key: const ValueKey('wave'),
                    duration: const Duration(milliseconds: 300),
                    opacity: c.playing ? 1 : .25,
                    child: WaveLoader(width: 240, color: Colors.white, animate: c.playing),
                  ),
          ),
        ]),
      );
    });
  }
}

/// Panel lateral translúcido con la cola o la letra.
class _FsSidePanel extends StatelessWidget {
  const _FsSidePanel({required this.side, required this.videoId});
  final _FsSide side;
  final String videoId;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: .32),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: .1)),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: side == _FsSide.queue
                ? const Padding(key: ValueKey('q'), padding: EdgeInsets.only(top: 8), child: QueueList())
                : ShaderMask(
                    key: const ValueKey('l'),
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
                      stops: [0, .06, .92, 1],
                    ).createShader(r),
                    blendMode: BlendMode.dstIn,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
                      child: _LyricsText(videoId: videoId, big: true, key: ValueKey('fl$videoId')),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Fondo difuminado con la portada actual (interfaz Inmersiva).
class ImmersiveBackground extends StatelessWidget {
  const ImmersiveBackground({super.key});
  @override
  Widget build(BuildContext context) {
    final url = context.select<PlayerController, String?>((c) => c.current?.bigThumbnail);
    final pal = context.pal;
    return Stack(fit: StackFit.expand, children: [
      Container(color: pal.background.withValues(alpha: 1)),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 900),
        child: url == null
            ? const SizedBox()
            : ImageFiltered(
                key: ValueKey(url),
                imageFilter: ImageFilter.blur(sigmaX: 90, sigmaY: 90, tileMode: TileMode.decal),
                child: CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
              ),
      ),
      Container(color: pal.background.withValues(alpha: .55)),
    ]);
  }
}

/// Atajo para abrir el detalle de lo que suena desde cualquier lado.
void openCurrentAlbum(BuildContext context) {
  final t = context.read<PlayerController>().current;
  if (t?.albumId != null) openAlbum(t!.albumId!, t.album ?? '');
}
