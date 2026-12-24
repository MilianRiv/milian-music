import 'dart:math';

import 'demo_data.dart';

/// Backend simulado de la demo web: responde lo mismo que backend/server.py
/// pero con el catálogo ficticio de demo_data.dart. Las portadas y el audio
/// se sirven junto a la página (demo/img, demo/audio).
class DemoBackend {
  DemoBackend._() {
    for (final a in demoArtists) {
      final tracks = a['tracks'] as List<Map<String, Object>>;
      for (final t in tracks) {
        _tracks[t['id'] as String] = (t, a);
      }
    }
  }
  static final instance = DemoBackend._();

  final _tracks = <String, (Map<String, Object>, Map<String, Object>)>{};
  final _likes = <String>{...demoLiked};
  final _history = <String>['ar3-0', 'ar1-1', 'ar6-0', 'ar5-0', 'ar4-1', 'ar2-0'];

  static String img(String id) => 'demo/img/$id.jpg';

  String _dur(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Map<String, dynamic> track(String id) {
    final (t, a) = _tracks[id]!;
    return {
      'videoId': id,
      'title': t['title'],
      'artists': a['name'],
      'artistId': a['id'],
      'artistList': [
        {'name': a['name'], 'id': a['id']}
      ],
      'album': a['album'],
      'albumId': a['albumId'],
      'duration': _dur(t['secs'] as int),
      'thumbnail': img(a['albumId'] as String),
      'likeStatus': _likes.contains(id) ? 'LIKE' : 'INDIFFERENT',
    };
  }

  Map<String, dynamic> _songCard(String id) {
    final t = track(id);
    return {'type': 'song', 'id': id, 'title': t['title'], 'subtitle': t['artists'], 'thumbnail': t['thumbnail'], 'track': t};
  }

  Map<String, dynamic> _albumCard(Map<String, Object> a, {bool withArtist = false}) => {
        'type': 'album',
        'id': a['albumId'],
        'title': a['album'],
        'subtitle': withArtist ? '${a['name']} · ${a['year']}' : '${a['year']}',
        'thumbnail': img(a['albumId'] as String),
      };

  Map<String, dynamic> _artistCard(Map<String, Object> a) => {
        'type': 'artist',
        'id': a['id'],
        'title': a['name'],
        'subtitle': a['listeners'],
        'thumbnail': img(a['id'] as String),
      };

  List<Map<String, Object>> get _allLists => [...demoPlaylists, ...demoMixes, ...demoEssentials];

  Map<String, dynamic> _playlistCard(Map<String, Object> p) =>
      {'type': 'playlist', 'id': p['id'], 'title': p['title'], 'subtitle': p['desc'], 'thumbnail': img(p['id'] as String)};

  Map<String, dynamic> _playlistCardById(String id) =>
      _playlistCard(_allLists.firstWhere((p) => p['id'] == id));

  List<String> _listTracks(Map<String, Object> p) {
    if (p['tracks'] case final List<String> l) return l;
    final style = p['style'];
    final ids = <String>[];
    for (final a in demoArtists.where((a) => a['style'] == style)) {
      ids.addAll((a['tracks'] as List<Map<String, Object>>).map((t) => t['id'] as String));
    }
    // y algunas de estilos cercanos para que no sea solo un álbum
    final rest = _tracks.keys.where((k) => !ids.contains(k)).toList()..shuffle(Random(style.hashCode));
    return [...ids, ...rest.take(5)];
  }

  Map<String, Object> _artist(String id) => demoArtists.firstWhere((a) => a['id'] == id);
  Map<String, Object> _albumArtist(String id) => demoArtists.firstWhere((a) => a['albumId'] == id);

  List<String> _artistTracks(Map<String, Object> a) =>
      (a['tracks'] as List<Map<String, Object>>).map((t) => t['id'] as String).toList();

  /// Equivalente a una petición HTTP al backend real.
  Future<dynamic> handle(String method, String path, Map<String, String>? query) async {
    // Latencia mínima para que las transiciones se vean naturales.
    await Future.delayed(const Duration(milliseconds: 120));
    final seg = path.split('/').where((s) => s.isNotEmpty).toList();
    final id = seg.length > 1 ? Uri.decodeComponent(seg.last) : '';
    switch (seg.first) {
      case 'status':
        return {'loggedIn': true, 'name': 'Invitado de la demo', 'photo': null};
      case 'version':
        return {'api': 99};
      case 'home':
        return _home();
      case 'search':
        return _search(query?['q'] ?? '', query?['filter']);
      case 'library':
        return switch (id) {
          'playlists' => [
              {'type': 'playlist', 'id': 'LM', 'title': 'Música que me gusta', 'subtitle': 'Playlist automática', 'thumbnail': img('LM')},
              for (final p in demoPlaylists) _playlistCard(p),
            ],
          'albums' => [for (final a in demoArtists.take(4)) _albumCard(a, withArtist: true)],
          'artists' => [for (final a in demoArtists) _artistCard(a)],
          'history' => [for (final t in _history) track(t)],
          _ => [],
        };
      case 'playlist':
        if (id == 'LM') {
          return {
            'id': 'LM',
            'title': 'Música que me gusta',
            'subtitle': 'Invitado de la demo',
            'thumbnail': img('LM'),
            'tracks': [for (final t in _tracks.keys.where(_likes.contains)) track(t)],
          };
        }
        final p = _allLists.firstWhere((p) => p['id'] == id);
        return {
          'id': id,
          'title': p['title'],
          'subtitle': p['desc'],
          'thumbnail': img(id),
          'tracks': [for (final t in _listTracks(p)) track(t)],
        };
      case 'album':
        final a = _albumArtist(id);
        return {
          'id': id,
          'title': a['album'],
          'subtitle': '${a['name']} · ${a['year']}',
          'thumbnail': img(id),
          'tracks': [for (final t in _artistTracks(a)) track(t)],
        };
      case 'artist':
        final a = _artist(id);
        final others = demoArtists.where((x) => x != a).toList()..shuffle(Random(id.hashCode));
        return {
          'id': id,
          'title': a['name'],
          'subtitle': a['listeners'],
          'thumbnail': img(id),
          'tracks': [for (final t in _artistTracks(a)) track(t)],
          'sections': [
            {
              'title': 'Álbumes',
              'items': [_albumCard(a)]
            },
            {
              'title': 'Aparece en',
              'items': [
                for (final p in _allLists.where((p) => _listTracks(p).any((t) => t.startsWith('$id-'))).take(6))
                  _playlistCard(p)
              ]
            },
            {
              'title': 'A los fans también les gusta',
              'items': [for (final o in others.take(4)) _artistCard(o)]
            },
          ],
        };
      case 'explore':
        if (id == 'moods') {
          return [
            for (final c in demoMoods)
              {
                'title': c['title'],
                'items': [
                  for (final m in c['items'] as List<Map<String, Object>>) {'title': m['title'], 'params': m['params']}
                ]
              }
          ];
        }
        final m = demoMoods
            .expand((c) => c['items'] as List<Map<String, Object>>)
            .firstWhere((m) => m['params'] == id);
        return [for (final p in m['playlists'] as List<String>) _playlistCardById(p)];
      case 'radio':
        final seed = _tracks[id];
        final style = seed?.$2['style'];
        final ids = _tracks.keys.where((k) => k != id).toList()..shuffle(Random(id.hashCode));
        // Primero las del mismo estilo, luego el resto
        ids.sort((x, y) => (_tracks[x]!.$2['style'] == style ? 0 : 1) - (_tracks[y]!.$2['style'] == style ? 0 : 1));
        return {
          'tracks': [if (seed != null) track(id), for (final t in ids.take(24)) track(t)]
        };
      case 'trackinfo':
        final t = track(id);
        return {'album': t['album'], 'albumId': t['albumId'], 'artistId': t['artistId'], 'artistList': t['artistList']};
      case 'lyrics':
        return {'text': demoLyrics[id], 'source': demoLyrics.containsKey(id) ? 'Letra original de la demo' : null};
      case 'stream':
        if (!_history.contains(id)) _history.insert(0, id);
        return {'url': 'demo/audio/$id.mp3', 'headers': {}};
      case 'video':
        return {
          'available': false,
          'reason': 'La demo web no incluye videoclips. En la app de escritorio se reproduce el videoclip oficial.',
        };
      case 'rate':
        if (query?['rating'] == 'LIKE') {
          _likes.add(id);
        } else {
          _likes.remove(id);
        }
        return {'ok': true};
      case 'auth':
        return id == 'browsers' ? [] : {'ok': true};
      default: // attach, shutdown, prefetch...
        return {'ok': true};
    }
  }

  List<Map<String, dynamic>> _home() {
    final rng = Random(DateTime.now().day);
    final quick = _tracks.keys.toList()..shuffle(rng);
    return [
      {
        'title': 'Escuchar de nuevo',
        'items': [for (final t in _history.take(6)) _songCard(t)]
      },
      {
        'title': 'Mixes para ti',
        'items': [for (final m in demoMixes) _playlistCard(m), _playlistCardById('PLes_lofi')]
      },
      {
        'title': 'Selección rápida',
        'items': [for (final t in quick.take(8)) _songCard(t)]
      },
      {
        'title': 'Álbumes para ti',
        'items': [for (final a in demoArtists) _albumCard(a, withArtist: true)]
      },
      {
        'title': 'Artistas que te podrían gustar',
        'items': [for (final a in demoArtists) _artistCard(a)]
      },
      {
        'title': 'Lo esencial de cada género',
        'items': [for (final p in demoEssentials) _playlistCard(p)]
      },
    ];
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  Map<String, dynamic> _search(String q, String? filter) {
    final n = _norm(q.trim());
    bool hit(Object? s) => n.isEmpty || _norm('$s').contains(n);
    final songs = [
      for (final e in _tracks.entries)
        if (hit(e.value.$1['title']) || hit(e.value.$2['name']) || hit(e.value.$2['album']) || hit(e.value.$2['style']))
          track(e.key)
    ];
    final artists = [for (final a in demoArtists) if (hit(a['name']) || hit(a['style'])) _artistCard(a)];
    final albums = [for (final a in demoArtists) if (hit(a['album']) || hit(a['name'])) _albumCard(a, withArtist: true)];
    final lists = [for (final p in _allLists) if (hit(p['title']) || hit(p['desc'])) _playlistCard(p)];
    return switch (filter) {
      'songs' || 'videos' => {'songs': songs},
      'albums' => {'items': albums},
      'artists' => {'items': artists},
      'playlists' => {'items': lists},
      _ => {'songs': songs.take(8).toList(), 'items': [...artists, ...albums, ...lists]},
    };
  }
}
