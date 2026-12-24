import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'demo/demo_backend.dart';
import 'env.dart';

/// Puerto del backend local (YTM_PORT permite un backend aislado para pruebas).
final backendPort = int.tryParse(env('YTM_PORT') ?? '') ?? 8765;
final backendBase = 'http://127.0.0.1:$backendPort';
final _debugApi = env('MILIAN_MUSIC_DEBUG') != null;

/// Modo demo (capturas): oculta nombre, foto y dueños de playlists.
final demoMode = env('MILIAN_MUSIC_DEMO') != null;

/// Mensaje para la pantalla de conexión si el backend no está instalado.
String? backendProblem;

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;

  /// Código HTTP (null si el backend no respondió).
  final int? statusCode;
  @override
  String toString() => message;
}

/// Estados de "me gusta" cambiados en esta sesión (válidos para todas las
/// copias de una canción en cualquier lista).
final likeOverrides = <String, String?>{};

class Track {
  Track({
    required this.videoId,
    required this.title,
    required this.artists,
    this.artistId,
    this.album,
    this.albumId,
    this.duration,
    this.thumbnail,
    this.likeStatus,
    this.artistList = const [],
  });

  factory Track.fromJson(Map<String, dynamic> j) => Track(
        artistList: _artistList(j['artistList']),
        videoId: j['videoId'] as String,
        title: (j['title'] ?? '') as String,
        artists: (j['artists'] ?? '') as String,
        artistId: j['artistId'] as String?,
        album: j['album'] as String?,
        albumId: j['albumId'] as String?,
        duration: j['duration'] as String?,
        thumbnail: j['thumbnail'] as String?,
        likeStatus: j['likeStatus'] as String?,
      );

  final String videoId;
  final String title;
  final String artists;
  // Mutables: se completan con /trackinfo si la lista de origen no los traía.
  String? artistId;
  String? album;
  String? albumId;

  /// Cada artista con su id (para enlazarlos por separado).
  List<ArtistRef> artistList;
  final String? duration;
  final String? thumbnail;
  String? likeStatus;

  bool get liked =>
      (likeOverrides.containsKey(videoId) ? likeOverrides[videoId] : likeStatus) == 'LIKE';

  Map<String, dynamic> toJson() => {
        'videoId': videoId,
        'title': title,
        'artists': artists,
        'artistId': artistId,
        'album': album,
        'albumId': albumId,
        'duration': duration,
        'thumbnail': thumbnail,
        'likeStatus': likeStatus,
        'artistList': [for (final a in artistList) {'name': a.name, 'id': a.id}],
      };

  /// Completa álbum/artistas con [info] de /trackinfo.
  void enrich(Map<String, dynamic> info) {
    albumId ??= info['albumId'] as String?;
    album ??= info['album'] as String?;
    artistId ??= info['artistId'] as String?;
    if (artistList.isEmpty) artistList = _artistList(info['artistList']);
  }

  /// Portada en alta resolución.
  String? get bigThumbnail => thumbnail?.replaceAll(RegExp(r'=w\d+-h\d+'), '=w800-h800');
}

class ArtistRef {
  const ArtistRef(this.name, this.id);
  final String name;
  final String? id;
}

List<ArtistRef> _artistList(dynamic l) => [
      for (final a in (l as List? ?? const []))
        if (a is Map && a['name'] != null) ArtistRef('${a['name']}', a['id'] as String?),
    ];

/// Elemento de cuadrícula: canción, playlist, álbum o artista.
class CardItem {
  CardItem({
    required this.type,
    required this.id,
    required this.title,
    required this.subtitle,
    this.thumbnail,
    this.track,
  });

  factory CardItem.fromJson(Map<String, dynamic> j) => CardItem(
        type: j['type'] as String,
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '').toString(),
        thumbnail: j['thumbnail'] as String?,
        track: j['track'] == null
            ? null
            : Track.fromJson(j['track'] as Map<String, dynamic>),
      );

  final String type;
  final String id;
  final String title;
  final String subtitle;
  final String? thumbnail;
  final Track? track;
}

class Section {
  Section(this.title, this.items);
  factory Section.fromJson(Map<String, dynamic> j) => Section(
        (j['title'] ?? '') as String,
        _cards(j['items']),
      );
  final String title;
  final List<CardItem> items;
}

class Collection {
  Collection({
    required this.id,
    required this.title,
    this.subtitle,
    this.thumbnail,
    required this.tracks,
    this.sections = const [],
    this.kind,
  });

  factory Collection.fromJson(Map<String, dynamic> j) => Collection(
        id: (j['id'] ?? '') as String,
        title: (j['title'] ?? '') as String,
        subtitle: j['subtitle']?.toString(),
        thumbnail: j['thumbnail'] as String?,
        tracks: _tracks(j['tracks']),
        sections: ((j['sections'] ?? []) as List)
            .map((s) => Section.fromJson(s as Map<String, dynamic>))
            .toList(),
        kind: j['kind'] as String?,
      );

  final String id;
  final String title;
  final String? subtitle;
  final String? thumbnail;
  final List<Track> tracks;
  final List<Section> sections;

  /// null = playlist/álbum, 'podcast' o 'episodes'.
  final String? kind;
  bool get isPodcast => kind != null;
}

class SearchResult {
  SearchResult(this.songs, this.items);
  final List<Track> songs;
  final List<CardItem> items;
}

class VideoInfo {
  VideoInfo.fromJson(Map<String, dynamic> j)
      : available = j['available'] == true,
        reason = j['reason'] as String?,
        videoUrl = j['videoUrl'] as String?,
        audioUrl = j['audioUrl'] as String?,
        sameAsAudio = j['sameAsAudio'] == true,
        headers = {for (final e in ((j['headers'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'};
  final bool available;
  final String? reason;
  final String? videoUrl;
  final String? audioUrl;
  final bool sameAsAudio;
  final Map<String, String> headers;
}

class StreamInfo {
  StreamInfo(this.url, this.headers);
  final String url;
  final Map<String, String> headers;
}

List<Track> _tracks(dynamic l) => ((l ?? []) as List)
    .map((t) => Track.fromJson(t as Map<String, dynamic>))
    .toList();

List<CardItem> _cards(dynamic l) => ((l ?? []) as List)
    .map((c) => CardItem.fromJson(c as Map<String, dynamic>))
    .toList();

class Api {
  Api._();
  static final instance = Api._();
  http.Client _client = http.Client();

  /// Descarta las conexiones abiertas (tras reiniciar el backend, las
  /// conexiones reutilizadas al proceso viejo se quedarían colgadas).
  void resetConnections() {
    _client.close();
    _client = http.Client();
  }

  Future<dynamic> _get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query);

  Future<dynamic> _post(String path, [Map<String, String>? query]) =>
      _send('POST', path, query);

  /// Lo asigna main.dart: vuelve a arrancar el backend si dejó de responder.
  Future<void> Function()? restartBackend;
  Future<void>? _restarting;

  Future<dynamic> _send(String method, String path, Map<String, String>? query, {bool retried = false}) async {
    if (webDemo) return DemoBackend.instance.handle(method, path, query);
    final uri = Uri.parse('$backendBase$path').replace(queryParameters: query);
    final http.Response res;
    final sw = Stopwatch()..start();
    try {
      final req = method == 'POST' ? _client.post(uri) : _client.get(uri);
      res = await req.timeout(const Duration(seconds: 45));
      if (_debugApi) debugPrint('[api] $method $path ${res.statusCode} ${sw.elapsedMilliseconds}ms');
    } on TimeoutException {
      if (_debugApi) debugPrint('[api] $method $path TIMEOUT ${sw.elapsedMilliseconds}ms');
      throw ApiException('El backend tardó demasiado en responder ($path)');
    } catch (e) {
      if (_debugApi) debugPrint('[api] $method $path ERROR $e ${sw.elapsedMilliseconds}ms retried=$retried');
      // Conexión rechazada: el backend se cerró. Lo levantamos y reintentamos una vez.
      if (!retried && restartBackend != null) {
        await (_restarting ??= restartBackend!().whenComplete(() => _restarting = null));
        return _send(method, path, query, retried: true);
      }
      throw ApiException(
          'No hay conexión con el backend local ($backendBase). ¿Está corriendo server.py?');
    }
    final body = utf8.decode(res.bodyBytes);
    if (res.statusCode != 200) {
      String msg = body;
      try {
        msg = (jsonDecode(body) as Map)['detail'].toString();
      } catch (_) {}
      throw ApiException(msg, statusCode: res.statusCode);
    }
    return jsonDecode(body);
  }

  // ----- conexión de la cuenta -----

  Future<List<Map<String, dynamic>>> authBrowsers() async =>
      ((await _get('/auth/browsers')) as List).cast<Map<String, dynamic>>();

  /// Toma la sesión del navegador. Lanza ApiException con statusCode 409
  /// si ese navegador todavía no tiene la sesión de YouTube iniciada.
  Future<Map<String, dynamic>> authConnect(String browser) async =>
      (await _post('/auth/connect', {'browser': browser})) as Map<String, dynamic>;

  Future<void> authOpen(String browser) => _post('/auth/open', {'browser': browser});

  /// Conexión manual con encabezados copiados de DevTools.
  Future<Map<String, dynamic>> authPaste(String headers) async {
    final res = await _client
        .post(Uri.parse('$backendBase/auth/paste'),
            headers: {'content-type': 'application/json'}, body: jsonEncode({'headers': headers}))
        .timeout(const Duration(seconds: 45));
    final body = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode != 200) {
      throw ApiException((body is Map ? body['detail'] : body).toString(), statusCode: res.statusCode);
    }
    return body as Map<String, dynamic>;
  }

  Future<void> logout() => _post('/auth/logout');

  Future<Map<String, dynamic>> status() async =>
      (await _get('/status')) as Map<String, dynamic>;

  Future<List<Section>> home() async => ((await _get('/home')) as List)
      .map((s) => Section.fromJson(s as Map<String, dynamic>))
      .toList();

  Future<SearchResult> search(String q, {String? filter}) async {
    final j = (await _get('/search', {'q': q, 'filter': ?filter}))
        as Map<String, dynamic>;
    return SearchResult(_tracks(j['songs']), _cards(j['items']));
  }

  Future<List<CardItem>> libraryPlaylists() async =>
      _cards(await _get('/library/playlists'));
  Future<List<CardItem>> libraryAlbums() async =>
      _cards(await _get('/library/albums'));
  Future<List<CardItem>> libraryArtists() async =>
      _cards(await _get('/library/artists'));
  Future<List<Track>> history() async => _tracks(await _get('/library/history'));

  Future<Collection> playlist(String id) async =>
      Collection.fromJson(await _get('/playlist/$id') as Map<String, dynamic>);
  Future<Collection> album(String id) async =>
      Collection.fromJson(await _get('/album/$id') as Map<String, dynamic>);
  Future<Collection> artist(String id) async =>
      Collection.fromJson(await _get('/artist/$id') as Map<String, dynamic>);

  /// Categorías de "Explorar": [{title, items: [{title, params}]}].
  Future<List<Map<String, dynamic>>> moods() async =>
      ((await _get('/explore/moods')) as List).cast<Map<String, dynamic>>();

  Future<List<CardItem>> moodPlaylists(String params) async =>
      _cards(await _get('/explore/mood/$params'));

  Future<List<Track>> radio(String videoId) async =>
      _tracks(((await _get('/radio/$videoId')) as Map)['tracks']);

  Future<Map<String, dynamic>> trackInfo(String videoId) async =>
      (await _get('/trackinfo/$videoId')) as Map<String, dynamic>;

  Future<String?> lyrics(String videoId) async =>
      ((await _get('/lyrics/$videoId')) as Map)['text'] as String?;

  Future<StreamInfo> stream(String videoId) async {
    final j = (await _get('/stream/$videoId')) as Map<String, dynamic>;
    final headers = <String, String>{};
    (j['headers'] as Map? ?? {}).forEach((k, v) => headers['$k'] = '$v');
    return StreamInfo(j['url'] as String, headers);
  }

  final _prefetched = <String, DateTime>{};
  Timer? _hoverTimer;

  /// Pide al backend que resuelva ya el audio de estas canciones, para que
  /// empiecen al instante cuando se reproduzcan.
  void prefetch(Iterable<String> ids) {
    if (webDemo) return;
    final now = DateTime.now();
    final fresh = ids
        .where((id) => _prefetched[id] == null || now.difference(_prefetched[id]!) > const Duration(hours: 3))
        .take(6)
        .toList();
    if (fresh.isEmpty) return;
    for (final id in fresh) {
      _prefetched[id] = now;
    }
    final uri = Uri.parse('$backendBase/prefetch').replace(queryParameters: {'ids': fresh.join(',')});
    _client.post(uri).catchError((_) => http.Response('', 500));
  }

  /// Precarga la canción que tiene el ratón encima (tras una breve pausa).
  void hoverPrefetch(String videoId) {
    _hoverTimer?.cancel();
    _hoverTimer = Timer(const Duration(milliseconds: 220), () => prefetch([videoId]));
  }

  void cancelHoverPrefetch() => _hoverTimer?.cancel();

  Future<void> shutdown() => _post('/shutdown');
  Future<void> attach(int pid) => _post('/attach', {'pid': '$pid'});

  Future<int> apiVersion() async {
    try {
      return ((await _get('/version')) as Map)['api'] as int;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return 0; // backend antiguo
      rethrow;
    }
  }

  Future<VideoInfo> video(String videoId) async =>
      VideoInfo.fromJson((await _get('/video/$videoId')) as Map<String, dynamic>);

  final _prefetchedVideo = <String>{};

  /// Precarga el videoclip (en modo video).
  void prefetchVideo(Iterable<String> ids) {
    if (webDemo) return;
    final fresh = ids.where(_prefetchedVideo.add).take(3).toList();
    if (fresh.isEmpty) return;
    final uri = Uri.parse('$backendBase/prefetch').replace(queryParameters: {'ids': fresh.join(','), 'video': 'true'});
    _client.post(uri).catchError((_) => http.Response('', 500));
  }

  Future<void> rate(String videoId, String rating) =>
      _post('/rate/$videoId', {'rating': rating});
}
