import 'dart:io';

import 'package:anni_mpris_service/anni_mpris_service.dart';

import 'player.dart';

/// Expone el reproductor por D-Bus (MPRIS) para que funcionen las teclas
/// multimedia, playerctl y los widgets del escritorio.
class Mpris extends MPRISService {
  Mpris(this.c)
      : super(
          'milianmusic',
          identity: 'Música',
          desktopEntry: 'dev.milianriv.ytmusic_app',
          canSeek: true,
          canRaise: true,
          canGoNext: true,
          canGoPrevious: true,
          emitSeekedSignal: true,
          supportShuffle: true,
          supportLoopStatus: true,
        ) {
    c.addListener(_sync);
    c.positionNotifier.addListener(() => updatePosition(c.positionNotifier.value));
  }

  final PlayerController c;
  String? _lastId;
  Duration _lastDuration = Duration.zero;
  bool? _lastPlaying;

  void _sync() {
    final t = c.current;
    if (t != null && (t.videoId != _lastId || c.duration != _lastDuration)) {
      _lastId = t.videoId;
      _lastDuration = c.duration;
      metadata = Metadata(
        trackId: '/dev/milianriv/track/${t.videoId.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')}',
        trackTitle: t.title,
        trackArtist: [t.artists],
        albumName: t.album,
        artUrl: t.bigThumbnail,
        trackLength: c.duration == Duration.zero ? null : c.duration,
      );
    }
    if (c.playing != _lastPlaying) {
      _lastPlaying = c.playing;
      playbackStatus = t == null
          ? PlaybackStatus.stopped
          : (c.playing ? PlaybackStatus.playing : PlaybackStatus.paused);
    }
  }

  /// Trae la ventana al frente (lo usa el widget de medios de la barra).
  @override
  Future<void> onRaise() async {
    // Hyprland (Omarchy). En otros escritorios simplemente no hace nada.
    try {
      await Process.run('hyprctl', [
        'dispatch',
        'hl.dsp.focus({ window = "class:dev.milianriv.ytmusic_app" })',
      ]);
    } catch (_) {}
  }

  @override
  Future<void> onPlayPause() => c.playPause();
  @override
  Future<void> onPlay() => c.player.play();
  @override
  Future<void> onPause() => c.player.pause();
  @override
  Future<void> onNext() => c.next();
  @override
  Future<void> onPrevious() => c.previous();
  @override
  Future<void> onSeek(int offset) =>
      c.seek(c.position + Duration(microseconds: offset));
  @override
  Future<void> onSetPosition(String trackId, int position) =>
      c.seek(Duration(microseconds: position));
  @override
  Future<void> onShuffle(bool shuffle) async {
    if (shuffle != c.shuffle) c.toggleShuffle();
    this.shuffle = c.shuffle;
  }

  @override
  Future<void> onLoopStatus(LoopStatus loopStatus) async {
    c.setRepeat(switch (loopStatus) {
      LoopStatus.none => LoopMode.off,
      LoopStatus.playlist => LoopMode.all,
      LoopStatus.track => LoopMode.one,
    });
    this.loopStatus = loopStatus;
  }
}
