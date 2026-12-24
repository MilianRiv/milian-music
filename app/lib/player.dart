import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Track;
import 'package:media_kit_video/media_kit_video.dart';

import 'api.dart';
import 'env.dart';

enum LoopMode { off, all, one }

class PlayerController extends ChangeNotifier {
  PlayerController() {
    _subs.addAll([
      player.stream.playing.listen((v) {
        playing = v;
        notifyListeners();
        if (!v) _saveSession();
      }),
      player.stream.buffering.listen((v) {
        buffering = v;
        notifyListeners();
      }),
      player.stream.position.listen((v) {
        position = v;
        positionNotifier.value = v;
      }),
      player.stream.duration.listen((v) {
        duration = v;
        notifyListeners();
      }),
      player.stream.volume.listen((v) {
        volume = v;
        onVolumeChanged?.call(v);
        notifyListeners();
      }),
      player.stream.completed.listen((done) {
        if (done) _onCompleted();
      }),
      player.stream.error.listen((e) {
        error = e;
        notifyListeners();
      }),
    ]);
    _sessionTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (playing) _saveSession();
    });
  }

  final player = Player(configuration: const PlayerConfiguration(title: 'Música'));
  final _subs = <StreamSubscription>[];
  final _rng = Random();

  /// Cola de reproducción y posición actual.
  List<Track> queue = [];
  int index = -1;
  bool playing = false;
  bool buffering = false;
  bool loading = false;
  bool shuffle = false;
  LoopMode repeat = LoopMode.off;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  double volume = 100;
  String? error;

  // ---- modo videoclip ----
  /// Se crea al usar el video por primera vez (conecta la salida de video de mpv).
  VideoController? _videoController;
  VideoController get videoController => _videoController ??= VideoController(player);
  bool videoMode = false;
  bool videoLoading = false;

  /// Mensaje cuando la canción no tiene videoclip (se muestra la portada).
  String? videoMessage;

  /// La posición cambia muchas veces por segundo; se publica aparte
  /// para no reconstruir toda la UI.
  final positionNotifier = ValueNotifier<Duration>(Duration.zero);

  /// Canción actual, para quien solo necesita saber cuándo cambia.
  final trackNotifier = ValueNotifier<Track?>(null);

  /// Si al acabarse la cola se continúa con una radio automática.
  bool Function() autoRadioEnabled = () => true;
  void Function(double volume)? onVolumeChanged;
  Timer? _sessionTimer;

  int _loadToken = 0;
  bool _fetchingRadio = false;

  Track? get current =>
      (index >= 0 && index < queue.length) ? queue[index] : null;
  bool get hasNext => index + 1 < queue.length;
  bool get hasPrev => index > 0;

  /// Reproduce [tracks] empezando por [start]. Con [radio] = true, la cola
  /// se rellena automáticamente con una mezcla basada en la canción.
  Future<void> playList(List<Track> tracks, {int start = 0, bool radio = false}) async {
    if (tracks.isEmpty) return;
    queue = List.of(tracks);
    index = start.clamp(0, queue.length - 1);
    await _load();
    if (radio && autoRadioEnabled()) unawaited(_extendWithRadio());
  }

  /// Prepara una cola en pausa, lista para pulsar reproducir (demo web).
  Future<void> cueList(List<Track> tracks) async {
    if (tracks.isEmpty || current != null) return;
    queue = List.of(tracks);
    index = 0;
    await _load(play: false);
  }

  /// Reproduce una sola canción y arma la cola como "radio" de esa canción.
  Future<void> playRadio(Track t) => playList([t], radio: true);

  void addNext(Track t) {
    if (index < 0) {
      playList([t]);
      return;
    }
    queue.insert(index + 1, t);
    notifyListeners();
    _prefetchUpcoming();
  }

  void addToQueue(Track t) {
    if (index < 0) {
      playList([t]);
      return;
    }
    queue.add(t);
    notifyListeners();
  }

  void removeAt(int i) {
    if (i == index) return;
    queue.removeAt(i);
    if (i < index) index--;
    notifyListeners();
  }

  /// Reordena la cola (índices ya ajustados, como onReorderItem).
  void move(int from, int to) {
    final cur = current;
    queue.insert(to, queue.removeAt(from));
    if (cur != null) index = queue.indexOf(cur);
    _shuffleNext = null;
    notifyListeners();
    _prefetchUpcoming();
  }

  Future<void> jumpTo(int i) async {
    if (i < 0 || i >= queue.length) return;
    index = i;
    await _load();
  }

  /// Próxima canción en modo aleatorio, elegida por adelantado para poder
  /// precargarla.
  int? _shuffleNext;

  int _pickShuffle() {
    int n;
    do {
      n = _rng.nextInt(queue.length);
    } while (n == index);
    return n;
  }

  /// Precarga el audio de lo que viene después.
  void _prefetchUpcoming() {
    if (current == null) return;
    final ids = <String>[];
    if (shuffle && queue.length > 1) {
      _shuffleNext ??= _pickShuffle();
      ids.add(queue[_shuffleNext!].videoId);
    }
    for (var i = index + 1; i < queue.length && i <= index + 2; i++) {
      ids.add(queue[i].videoId);
    }
    Api.instance.prefetch(ids);
    if (videoMode) Api.instance.prefetchVideo(ids.take(1));
  }

  Future<void> next() async {
    if (shuffle && queue.length > 1) {
      final n = (_shuffleNext != null && _shuffleNext! < queue.length && _shuffleNext != index)
          ? _shuffleNext!
          : _pickShuffle();
      _shuffleNext = null;
      index = n;
    } else if (hasNext) {
      index++;
    } else if (repeat == LoopMode.all && queue.isNotEmpty) {
      index = 0;
    } else {
      if (autoRadioEnabled()) await _extendWithRadio();
      if (!hasNext) return;
      index++;
    }
    await _load();
    if (queue.length - index < 3 && autoRadioEnabled()) unawaited(_extendWithRadio());
  }

  Future<void> previous() async {
    if (position > const Duration(seconds: 3) || !hasPrev) {
      await player.seek(Duration.zero);
      return;
    }
    index--;
    await _load();
  }

  Future<void> playPause() async {
    if (current == null) return;
    await player.playOrPause();
  }

  Future<void> seek(Duration d) => player.seek(d);
  Future<void> setVolume(double v) => player.setVolume(v);

  void toggleShuffle() {
    shuffle = !shuffle;
    _shuffleNext = null;
    notifyListeners();
    _prefetchUpcoming();
  }

  void cycleRepeat() =>
      setRepeat(LoopMode.values[(repeat.index + 1) % LoopMode.values.length]);

  void setRepeat(LoopMode m) {
    repeat = m;
    notifyListeners();
  }

  Future<void> toggleLike() async {
    final t = current;
    if (t != null) await toggleLikeFor(t);
  }

  /// Me gusta / quitar me gusta (se guarda en tu cuenta).
  Future<void> toggleLikeFor(Track t) async {
    final newStatus = t.liked ? 'INDIFFERENT' : 'LIKE';
    final old = t.likeStatus;
    _setLike(t.videoId, newStatus);
    notifyListeners();
    // Pruebas: no tocar los "Me gusta" reales de la cuenta.
    if (env('MILIAN_MUSIC_NOLIKEAPI') != null) return;
    try {
      await Api.instance.rate(t.videoId, newStatus);
    } catch (e) {
      _setLike(t.videoId, old);
      error = 'No se pudo guardar el "me gusta": $e';
      notifyListeners();
    }
  }

  /// Aplica el estado a todas las copias de la canción (cola, listas...).
  void _setLike(String videoId, String? status) {
    likeOverrides[videoId] = status;
  }

  Future<void> _load({bool play = true, Duration? startAt}) async {
    final t = current;
    if (t == null) return;
    final token = ++_loadToken;
    loading = true;
    error = null;
    position = Duration.zero;
    positionNotifier.value = Duration.zero;
    duration = Duration.zero;
    notifyListeners();
    trackNotifier.value = t;
    _saveSession();
    try {
      if (videoMode && await _openVideo(t, token, play: play, startAt: startAt)) {
        _prefetchUpcoming();
        return;
      }
      final s = await Api.instance.stream(t.videoId);
      if (token != _loadToken) return; // el usuario ya cambió de canción
      await player.open(Media(s.url, httpHeaders: s.headers, start: startAt), play: play);
      _prefetchUpcoming();
    } catch (e) {
      if (token != _loadToken) return;
      error = 'No se pudo reproducir "${t.title}": $e';
      // Saltar a la siguiente para que la música no se detenga.
      if (hasNext) {
        loading = false;
        notifyListeners();
        await Future.delayed(const Duration(seconds: 1));
        if (token == _loadToken) await next();
        return;
      }
    } finally {
      if (token == _loadToken) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _onCompleted() {
    if (repeat == LoopMode.one) {
      player.seek(Duration.zero).then((_) => player.play());
      return;
    }
    next();
  }

  Future<void> _extendWithRadio() async {
    final seed = queue.isNotEmpty ? queue.last : null;
    if (seed == null || _fetchingRadio) return;
    _fetchingRadio = true;
    try {
      final more = await Api.instance.radio(seed.videoId);
      final known = queue.map((t) => t.videoId).toSet();
      queue.addAll(more.where((t) => known.add(t.videoId)));
      notifyListeners();
      _prefetchUpcoming();
    } catch (_) {
      // sin radio: la cola simplemente termina
    } finally {
      _fetchingRadio = false;
    }
  }

  // ---------- modo videoclip ----------

  /// Abre el videoclip de [t] (video + su audio). Devuelve false si la canción
  /// no tiene videoclip, para seguir con solo audio.
  Future<bool> _openVideo(Track t, int token, {bool play = true, Duration? startAt}) async {
    videoLoading = true;
    videoMessage = null;
    notifyListeners();
    try {
      final v = await Api.instance.video(t.videoId);
      if (token != _loadToken) return true;
      if (!v.available || v.videoUrl == null) {
        videoMessage = v.reason ?? 'Sin videoclip';
        return false;
      }
      videoController; // asegura la salida de video
      await player.open(Media(v.videoUrl!, httpHeaders: v.headers, start: startAt), play: play);
      if (v.audioUrl != null) {
        // El audio va en otro stream: se añade como pista externa sincronizada.
        // Solo escritorio (mpv); en la web no hay videoclips.
        await (player.platform as dynamic).command(['audio-add', v.audioUrl!, 'select']);
      }
      return true;
    } catch (_) {
      videoMessage = 'No se pudo cargar el video';
      return false;
    } finally {
      videoLoading = false;
      notifyListeners();
    }
  }

  /// Activa/desactiva el videoclip manteniendo la posición.
  Future<void> setVideoMode(bool on) async {
    if (on == videoMode) return;
    videoMode = on;
    videoMessage = null;
    notifyListeners();
    final t = current;
    if (t == null) return;
    final pos = position;
    final wasPlaying = playing || loading;
    final token = ++_loadToken;
    // Esta operación sustituye a cualquier carga en curso: su indicador de
    // "cargando" lo cerramos aquí.
    try {
      if (on) {
        await _openVideo(t, token, play: wasPlaying, startAt: pos);
      } else {
        final s = await Api.instance.stream(t.videoId);
        if (token != _loadToken) return;
        await player.open(Media(s.url, httpHeaders: s.headers, start: pos), play: wasPlaying);
      }
    } catch (e) {
      error = 'No se pudo cambiar de modo: $e';
    } finally {
      if (token == _loadToken) {
        loading = false;
        notifyListeners();
      }
    }
  }

  // ---------- sesión: se retoma donde lo dejaste ----------

  static File get _sessionFile =>
      File('${env('HOME')}/.config/milian-music/session.json');

  void _saveSession() {
    if (current == null) return;
    try {
      _sessionFile.parent.createSync(recursive: true);
      // Guardamos una ventana de la cola alrededor de la canción actual
      final from = max(0, index - 50);
      final to = min(queue.length, index + 150);
      _sessionFile.writeAsStringSync(jsonEncode({
        'queue': queue.sublist(from, to).map((t) => t.toJson()).toList(),
        'index': index - from,
        'positionMs': position.inMilliseconds,
        'shuffle': shuffle,
        'repeat': repeat.name,
      }));
    } catch (_) {}
  }

  /// Carga la última canción en pausa, en el punto donde se quedó.
  Future<void> restoreSession() async {
    try {
      final j = jsonDecode(await _sessionFile.readAsString()) as Map<String, dynamic>;
      final q = (j['queue'] as List).map((t) => Track.fromJson(t as Map<String, dynamic>)).toList();
      if (q.isEmpty) return;
      queue = q;
      index = (j['index'] as int).clamp(0, q.length - 1);
      shuffle = j['shuffle'] as bool? ?? false;
      repeat = LoopMode.values.asNameMap()[j['repeat']] ?? LoopMode.off;
      final pos = Duration(milliseconds: j['positionMs'] as int? ?? 0);
      await _load(play: false, startAt: pos);
      position = pos;
      positionNotifier.value = pos;
    } catch (_) {
      // primera vez o sesión ilegible
    }
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _saveSession();
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }
}
