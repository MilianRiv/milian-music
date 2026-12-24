import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../library.dart';
import '../player.dart';
import '../settings.dart';
import '../theme.dart';
import 'anim.dart';
import 'nav.dart';
import 'widgets.dart';

final _api = Api.instance;

/// Color para degradados de cabecera: el de la portada o el acento.
class CoverTint extends StatelessWidget {
  const CoverTint({super.key, required this.url, required this.builder});
  final String? url;
  final Widget Function(BuildContext context, Color color) builder;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final dynamicOn = context.select<AppSettings, bool>((s) => s.dynamicHeaders);
    if (!dynamicOn || url == null) return builder(context, pal.accent);
    final cached = CoverColors.cached(url);
    if (cached != null) return builder(context, cached);
    return FutureBuilder<Color?>(
      future: CoverColors.of(url),
      builder: (context, snap) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: snap.data ?? pal.surfaceHighest),
        duration: const Duration(milliseconds: 400),
        builder: (context, c, _) => builder(context, c ?? pal.accent),
      ),
    );
  }
}

/// Degradado superior que se funde con el panel.
BoxDecoration headerGradient(Color c, AppPalette pal, {double strength = .55}) => BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [c.withValues(alpha: strength), c.withValues(alpha: strength * .35), pal.surface.withValues(alpha: 0)],
        stops: const [0, .55, 1],
      ),
    );

// ---------------------------------------------------------------------------
// Inicio
// ---------------------------------------------------------------------------

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _chip = 'Todo';

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 6) return 'Buenas noches';
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final lib = context.watch<LibraryStore>();
    final current = context.select<PlayerController, String?>((c) => c.current?.thumbnail);
    final quick = lib.playlists.take(8).toList();

    return Async<List<Section>>(
      load: _api.home,
      builder: (context, sections) {
        final filtered = switch (_chip) {
          'Mixes' => sections.where((s) => s.items.any((i) => i.type == 'playlist')).toList(),
          'Álbumes' => sections.where((s) => s.items.any((i) => i.type == 'album')).toList(),
          'Canciones' => sections.where((s) => s.items.any((i) => i.type == 'song')).toList(),
          _ => sections,
        };
        return CoverTint(
          url: current,
          builder: (context, tint) => Stack(children: [
            Positioned.fill(
              bottom: null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                height: 340,
                decoration: headerGradient(tint, pal, strength: .32),
              ),
            ),
            ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Wrap(spacing: 8, children: [
                    for (final c in const ['Todo', 'Mixes', 'Álbumes', 'Canciones'])
                      ChoiceChip(
                        label: Text(c),
                        selected: _chip == c,
                        onSelected: (_) => setState(() => _chip = c),
                      ),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
                  child: Text(_greeting(), style: Theme.of(context).textTheme.headlineMedium),
                ),
                if (quick.isNotEmpty && _chip == 'Todo')
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: LayoutBuilder(builder: (context, box) {
                      final cols = box.maxWidth > 1100 ? 4 : (box.maxWidth > 560 ? 2 : 1);
                      const gap = 10.0;
                      final w = (box.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (var i = 0; i < quick.length; i++)
                            FadeInUp(index: i, child: SizedBox(width: w, height: 56, child: QuickTile(quick[i]))),
                        ],
                      );
                    }),
                  ),
                for (final s in filtered) Shelf(s),
              ],
            ),
          ]),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Buscar / Explorar
// ---------------------------------------------------------------------------

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  Future<SearchResult>? _future;
  String _filter = '';
  String _lastQuery = '';

  static const _filters = {
    '': 'Todo',
    'songs': 'Canciones',
    'albums': 'Álbumes',
    'artists': 'Artistas',
    'playlists': 'Playlists',
  };

  @override
  void initState() {
    super.initState();
    AppNav.searchQuery.addListener(_onQuery);
    _onQuery();
  }

  @override
  void dispose() {
    AppNav.searchQuery.removeListener(_onQuery);
    super.dispose();
  }

  void _onQuery() {
    final q = AppNav.searchQuery.value.trim();
    if (q == _lastQuery && _future != null) return;
    _lastQuery = q;
    setState(() => _future = q.isEmpty ? null : _api.search(q, filter: _filter.isEmpty ? null : _filter));
  }

  void _setFilter(String f) {
    _filter = f;
    _lastQuery = '';
    _onQuery();
  }

  @override
  Widget build(BuildContext context) {
    if (_future == null) return const _Explore();
    return Column(children: [
      SizedBox(
        height: 56,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
          children: [
            for (final e in _filters.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _filter == e.key,
                  onSelected: (_) => _setFilter(e.key),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: FutureBuilder<SearchResult>(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final r = snap.data!;
            if (r.songs.isEmpty && r.items.isEmpty) {
              return Center(child: Text('Sin resultados para "${AppNav.searchQuery.value}"'));
            }
            if (r.songs.isEmpty) return CardGrid(r.items);
            final c = context.read<PlayerController>();
            if (_filter == 'songs') {
              return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                const SizedBox(height: 8),
                const TrackHeader(),
                for (var i = 0; i < r.songs.length; i++)
                  TrackTile(track: r.songs[i], index: i, onTap: () => c.playRadio(r.songs[i])),
              ]);
            }
            final byType = <String, List<CardItem>>{};
            for (final it in r.items) {
              byType.putIfAbsent(it.type, () => []).add(it);
            }
            final top = r.items.isNotEmpty ? r.items.first : null;
            return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              LayoutBuilder(builder: (context, box) {
                final side = box.maxWidth > 900;
                final songs = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Text('Canciones', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  ),
                  for (final t in r.songs.take(4))
                    TrackTile(track: t, showAlbum: false, onTap: () => c.playRadio(t)),
                ]);
                if (top == null) return songs;
                final topCard = Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Resultado principal', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    _TopResult(top),
                  ]),
                );
                if (!side) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [topCard, songs]);
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: min(460, box.maxWidth * .42), child: topCard),
                  Expanded(child: songs),
                ]);
              }),
              for (final type in const ['artist', 'album', 'playlist'])
                if (byType[type] != null)
                  Shelf(Section(
                      const {'artist': 'Artistas', 'album': 'Álbumes', 'playlist': 'Playlists'}[type]!,
                      byType[type]!)),
            ]);
          },
        ),
      ),
    ]);
  }
}

class _TopResult extends StatelessWidget {
  const _TopResult(this.item);
  final CardItem item;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = appRadius(context);
    return Hoverable(
      builder: (context, hover) => Material(
        color: hover ? pal.surfaceHighest : pal.surfaceHigh,
        borderRadius: BorderRadius.circular(r * .75),
        child: InkWell(
          borderRadius: BorderRadius.circular(r * .75),
          onTap: () => openCard(context, item),
          child: SizedBox(
            height: 232,
            child: Stack(children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  coverFor(item, 96),
                  const Spacer(),
                  Text(item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: pal.background.withValues(alpha: .6), borderRadius: BorderRadius.circular(99)),
                      child: Text(
                        const {'artist': 'Artista', 'album': 'Álbum', 'playlist': 'Playlist', 'song': 'Canción'}[item.type] ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(item.type == 'artist' ? '' : item.subtitle,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: pal.textMuted)),
                    ),
                  ]),
                ]),
              ),
              Positioned(
                right: 18,
                bottom: 18,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 150),
                  opacity: hover ? 1 : 0,
                  child: PlayCircle(size: 52, onPressed: () => playCard(context, item)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Pantalla de búsqueda vacía: categorías de colores.
class _Explore extends StatelessWidget {
  const _Explore();

  static const _colors = [
    Color(0xFFE13300), Color(0xFF1E3264), Color(0xFF8400E7), Color(0xFF27856A), Color(0xFFE8115B),
    Color(0xFF148A08), Color(0xFFBC5900), Color(0xFF503750), Color(0xFF0D73EC), Color(0xFFAF2896),
    Color(0xFF477D95), Color(0xFFDC148C), Color(0xFF8D67AB), Color(0xFF777777), Color(0xFFBA5D07),
  ];

  @override
  Widget build(BuildContext context) {
    return Async<List<Map<String, dynamic>>>(
      load: _api.moods,
      builder: (context, groups) {
        var colorIdx = 0;
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          for (final g in groups) ...[
            SectionTitle(g['title'] as String),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: LayoutBuilder(builder: (context, box) {
                final cols = max(2, (box.maxWidth / 220).floor());
                const gap = 16.0;
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (final m in (g['items'] as List).cast<Map<String, dynamic>>())
                    _MoodTile(
                      title: m['title'] as String,
                      params: m['params'] as String,
                      color: _colors[colorIdx++ % _colors.length],
                      width: w,
                    ),
                ]);
              }),
            ),
          ],
        ]);
      },
    );
  }
}

class _MoodTile extends StatelessWidget {
  const _MoodTile({required this.title, required this.params, required this.color, required this.width});
  final String title;
  final String params;
  final Color color;
  final double width;

  @override
  Widget build(BuildContext context) {
    final r = appRadius(context) * .75;
    return Hoverable(
      builder: (context, hover) => AnimatedScale(
        scale: hover ? 1.03 : 1,
        duration: const Duration(milliseconds: 160),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(r),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => AppNav.push(_MoodPage(title: title, params: params, color: color)),
            child: SizedBox(
              width: width,
              height: width * .5,
              child: Stack(children: [
                Positioned(
                  right: -14,
                  bottom: -10,
                  child: Transform.rotate(
                    angle: .45,
                    child: Icon(Icons.music_note_rounded, size: width * .38, color: Colors.white24),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(title,
                      style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodPage extends StatelessWidget {
  const _MoodPage({required this.title, required this.params, required this.color});
  final String title;
  final String params;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Async<List<CardItem>>(
      load: () => _api.moodPlaylists(params),
      builder: (context, items) => CardGrid(
        items,
        header: Container(
          height: 200,
          decoration: headerGradient(color, pal, strength: .9),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Text(title, style: Theme.of(context).textTheme.displaySmall),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Biblioteca (página completa)
// ---------------------------------------------------------------------------

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lib = context.watch<LibraryStore>();
    return DefaultTabController(
      length: 2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
          child: Text('Tu biblioteca', style: Theme.of(context).textTheme.headlineMedium),
        ),
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          padding: EdgeInsets.symmetric(horizontal: 12),
          tabs: [Tab(text: 'Colección'), Tab(text: 'Historial')],
        ),
        Expanded(
          child: TabBarView(children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: Row(children: [
                  for (final f in const [
                    (LibraryFilter.playlists, 'Playlists'),
                    (LibraryFilter.albumes, 'Álbumes'),
                    (LibraryFilter.artistas, 'Artistas'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.$2),
                        selected: lib.filter == f.$1,
                        onSelected: (_) => lib.setFilter(f.$1),
                      ),
                    ),
                ]),
              ),
              Expanded(
                child: lib.loading && lib.playlists.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : CardGrid(lib.visible),
              ),
            ]),
            Async<List<Track>>(
              load: _api.history,
              builder: (context, ts) => ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 12),
                itemCount: ts.length,
                itemBuilder: (context, i) => TrackTile(
                  track: ts[i],
                  index: i,
                  onTap: () => context.read<PlayerController>().playList(ts, start: i),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Playlist / álbum
// ---------------------------------------------------------------------------

class CollectionPage extends StatelessWidget {
  const CollectionPage._(this.id, this.title, this.isAlbum);
  factory CollectionPage.playlist(String id, String title) => CollectionPage._(id, title, false);
  factory CollectionPage.album(String id, String title) => CollectionPage._(id, title, true);

  final String id;
  final String title;
  final bool isAlbum;

  @override
  Widget build(BuildContext context) {
    return Async<Collection>(
      load: () => isAlbum ? _api.album(id) : _api.playlist(id),
      builder: (context, col) {
        final c = context.read<PlayerController>();
        final pal = context.pal;
        final total = col.tracks.fold<int>(0, (a, t) => a + _secs(t.duration));
        final playingThis = context.select<PlayerController, bool>(
            (p) => p.playing && col.tracks.any((t) => t.videoId == p.current?.videoId));
        return CoverTint(
          url: col.thumbnail,
          builder: (context, tint) => CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Container(
                decoration: headerGradient(tint, pal, strength: .75),
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
                child: LayoutBuilder(builder: (context, box) {
                  final small = box.maxWidth < 620;
                  final size = small ? 150.0 : 220.0;
                  return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40, offset: Offset(0, 12))],
                      ),
                      child: id == 'LM' ? LikedCover(size: size) : Cover(col.thumbnail, size: size, radius: 8),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(isAlbum ? 'Álbum' : (col.isPodcast ? 'Podcast' : 'Playlist'),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        Text(col.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: small ? 32 : (col.title.length > 24 ? 44 : 64),
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.5,
                              height: 1.05,
                            )),
                        const SizedBox(height: 12),
                        Text(
                          [
                            if ((col.subtitle ?? '').isNotEmpty && !(demoMode && !isAlbum)) col.subtitle!,
                            '${col.tracks.length} ${col.isPodcast ? 'episodios' : 'canciones'}',
                            if (total > 0) _human(total),
                          ].join(' • '),
                          maxLines: 2,
                          style: TextStyle(color: pal.text.withValues(alpha: .85), fontSize: 14),
                        ),
                      ]),
                    ),
                  ]);
                }),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
                child: Row(children: [
                  PlayCircle(
                    size: 56,
                    playing: playingThis,
                    onPressed: playingThis ? c.playPause : () => c.playList(col.tracks),
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    tooltip: 'Reproducir en orden aleatorio',
                    iconSize: 30,
                    color: pal.textMuted,
                    onPressed: () => c.playList(List.of(col.tracks)..shuffle()),
                    icon: const Icon(Icons.shuffle_rounded),
                  ),
                  IconButton(
                    tooltip: 'Añadir todo a la cola',
                    iconSize: 28,
                    color: pal.textMuted,
                    onPressed: () {
                      for (final t in col.tracks) {
                        c.addToQueue(t);
                      }
                      toast(context, '${col.tracks.length} canciones añadidas a la cola');
                    },
                    icon: const Icon(Icons.playlist_add_rounded),
                  ),
                ]),
              ),
            ),
            SliverToBoxAdapter(child: TrackHeader(albumLabel: col.isPodcast ? 'Publicado' : 'Álbum')),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            SliverList.builder(
              itemCount: col.tracks.length,
              itemBuilder: (context, i) => FadeInUp(
                index: i,
                offset: 8,
                child: TrackTile(
                  track: col.tracks[i],
                  index: i,
                  showCover: !isAlbum,
                  showAlbum: !isAlbum,
                  onTap: () => c.playList(col.tracks, start: i),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ]),
        );
      },
    );
  }

  /// Segundos de "3:45", "1:02:03" o (episodios) "1 h 7 min" / "45 min".
  static int _secs(String? d) {
    if (d == null) return 0;
    if (d.contains(':')) {
      final parts = d.split(':').map((p) => int.tryParse(p.trim()) ?? 0).toList();
      return parts.fold(0, (a, p) => a * 60 + p);
    }
    int grab(String unit) => int.tryParse(RegExp('(\\d+)\\s*$unit').firstMatch(d)?.group(1) ?? '') ?? 0;
    return grab('h') * 3600 + grab('min') * 60 + grab('s(?![a-z])');
  }

  static String _human(int s) {
    final h = s ~/ 3600, m = (s % 3600) ~/ 60;
    return h > 0 ? '$h h $m min' : '$m min';
  }
}

// ---------------------------------------------------------------------------
// Artista
// ---------------------------------------------------------------------------

class ArtistPage extends StatefulWidget {
  const ArtistPage({super.key, required this.id, required this.title});
  final String id;
  final String title;
  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  bool _more = false;

  @override
  Widget build(BuildContext context) {
    return Async<Collection>(
      load: () => _api.artist(widget.id),
      builder: (context, a) {
        final c = context.read<PlayerController>();
        final pal = context.pal;
        final shown = a.tracks.take(_more ? 10 : 5).toList();
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          SizedBox(
            height: 340,
            child: Stack(fit: StackFit.expand, children: [
              if (a.thumbnail != null)
                CachedNetworkImage(imageUrl: a.thumbnail!, fit: BoxFit.cover, alignment: const Alignment(0, -.4)),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black.withValues(alpha: .25), pal.surface],
                    stops: const [.3, .7, 1],
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: 20,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.verified_rounded, color: pal.accent, size: 22),
                    const SizedBox(width: 6),
                    const Text('Artista', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white)),
                  ]),
                  Text(a.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 72, fontWeight: FontWeight.w900, letterSpacing: -2, color: Colors.white,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 24)])),
                  if ((a.subtitle ?? '').isNotEmpty)
                    Text('${a.subtitle} suscriptores', style: const TextStyle(color: Colors.white70)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
            child: Row(children: [
              PlayCircle(size: 56, onPressed: a.tracks.isEmpty ? null : () => c.playList(a.tracks, radio: true)),
              const SizedBox(width: 20),
              IconButton(
                tooltip: 'Aleatorio',
                iconSize: 30,
                color: pal.textMuted,
                onPressed: () => c.playList(List.of(a.tracks)..shuffle(), radio: true),
                icon: const Icon(Icons.shuffle_rounded),
              ),
            ]),
          ),
          if (a.tracks.isNotEmpty) const SectionTitle('Populares'),
          for (var i = 0; i < shown.length; i++)
            TrackTile(
              track: shown[i],
              index: i,
              showAlbum: false,
              onTap: () => c.playList(a.tracks, start: i, radio: true),
            ),
          if (a.tracks.length > 5)
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 8, 24, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _more = !_more),
                  child: Text(_more ? 'Mostrar menos' : 'Ver más',
                      style: TextStyle(color: pal.textMuted, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          for (final s in a.sections) Shelf(s),
        ]);
      },
    );
  }
}
