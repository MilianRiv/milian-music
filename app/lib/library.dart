import 'package:flutter/foundation.dart';

import 'api.dart';

enum LibraryFilter { todo, playlists, albumes, artistas }

/// Biblioteca del usuario para la barra lateral. Se carga una vez y se
/// puede refrescar.
class LibraryStore extends ChangeNotifier {
  List<CardItem> playlists = [];
  List<CardItem> albums = [];
  List<CardItem> artists = [];
  bool loading = false;
  String? error;
  LibraryFilter filter = LibraryFilter.todo;
  String query = '';

  int _loadId = 0;

  /// Carga playlists, álbumes y artistas. Cada intento tiene límite de tiempo
  /// y se reintenta (1 s, 2 s, 4 s) antes de mostrar el error.
  Future<void> load() async {
    final id = ++_loadId;
    loading = true;
    error = null;
    notifyListeners();
    Object? lastError;
    for (var attempt = 0; attempt < 4 && id == _loadId; attempt++) {
      if (attempt > 0) await Future.delayed(Duration(seconds: 1 << (attempt - 1)));
      try {
        final r = await Future.wait([
          Api.instance.libraryPlaylists(),
          Api.instance.libraryAlbums(),
          Api.instance.libraryArtists(),
        ]).timeout(const Duration(seconds: 25));
        if (id != _loadId) return;
        _apply(r[0], r[1], r[2]);
        lastError = null;
        break;
      } catch (e) {
        lastError = e;
        debugPrint('Biblioteca: intento ${attempt + 1} falló: $e');
      }
    }
    if (id != _loadId) return;
    error = lastError?.toString();
    loading = false;
    notifyListeners();
  }

  void _apply(List<CardItem> pl, List<CardItem> al, List<CardItem> ar) {
    albums = al;
    artists = ar;
    // "Me gusta" siempre arriba
    final liked = pl.where((p) => p.id == 'LM').toList();
    playlists = [
      ...liked.isEmpty
          ? [CardItem(type: 'playlist', id: 'LM', title: 'Música que me gusta', subtitle: 'Playlist')]
          : liked,
      ...pl.where((p) => p.id != 'LM'),
    ];
  }

  void setFilter(LibraryFilter f) {
    filter = filter == f ? LibraryFilter.todo : f;
    notifyListeners();
  }

  void setQuery(String q) {
    query = q;
    notifyListeners();
  }

  List<CardItem> get visible {
    final items = switch (filter) {
      LibraryFilter.todo => [...playlists, ...albums, ...artists],
      LibraryFilter.playlists => playlists,
      LibraryFilter.albumes => albums,
      LibraryFilter.artistas => artists,
    };
    if (query.isEmpty) return items;
    final q = query.toLowerCase();
    return items
        .where((i) => i.title.toLowerCase().contains(q) || i.subtitle.toLowerCase().contains(q))
        .toList();
  }
}
