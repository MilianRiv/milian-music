"""API local para la app: envuelve ytmusicapi (tu cuenta) y yt-dlp (audio).

Escucha solo en 127.0.0.1. Ejecutar:  .venv/bin/python server.py
"""

import re
import functools
import threading
import time
from concurrent.futures import Future, ThreadPoolExecutor
from pathlib import Path
from typing import Any

import requests
import uvicorn
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry
import yt_dlp
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from ytmusicapi import YTMusic

import auth

HERE = Path(__file__).resolve().parent
BROWSER_JSON = auth.BROWSER_JSON
COOKIES_TXT = auth.COOKIES_TXT
import os as _os

HOST, PORT = "127.0.0.1", int(_os.environ.get("YTM_PORT", "8765"))

app = FastAPI(title="YT Music local")
_yt: YTMusic | None = None
_yt_en: YTMusic | None = None


def _session() -> requests.Session:
    """Sesión HTTP para ytmusicapi: límite corto y reintentos.

    Por defecto ytmusicapi espera hasta 30 s; si una conexión con YouTube se
    queda muda (pasa a veces justo al arrancar), la app se quedaba "Conectando…".
    Aquí cada intento dura como mucho ~8 s y se reintenta con conexión nueva.
    """
    s = requests.Session()
    retry = Retry(total=3, connect=2, read=2, backoff_factor=0.3,
                  status_forcelist=(500, 502, 503, 504), allowed_methods=None)
    s.mount("https://", HTTPAdapter(max_retries=retry, pool_maxsize=16))
    s.request = functools.partial(s.request, timeout=(5, 8))  # type: ignore[method-assign]
    return s


def yt() -> YTMusic:
    global _yt
    if _yt is None:
        if not BROWSER_JSON.exists():
            raise HTTPException(401, "No hay sesión conectada")
        _yt = YTMusic(str(BROWSER_JSON), language="es", requests_session=_session())
    return _yt


def yt_en() -> YTMusic:
    """Instancia en inglés: ytmusicapi no reconoce las secciones de la búsqueda
    filtrada en español ("Canciones", "Playlists" devuelven 0 resultados)."""
    global _yt_en
    yt()  # valida que haya sesión
    if _yt_en is None:
        _yt_en = YTMusic(str(BROWSER_JSON), language="en", requests_session=_session())
    return _yt_en


# ---------- normalización ----------

def thumb(item: dict, size: int = 400) -> str | None:
    thumbs = item.get("thumbnails") or item.get("thumbnail")
    if isinstance(thumbs, dict):
        thumbs = thumbs.get("thumbnails")
    if not isinstance(thumbs, list) or not thumbs:
        return None
    url = thumbs[-1].get("url", "")
    url = re.sub(r"=w\d+-h\d+", f"=w{size}-h{size}", url)
    return url


def artists_str(item: dict) -> str:
    arts = item.get("artists") or []
    if isinstance(arts, list):
        return ", ".join(a.get("name", "") for a in arts if a.get("name"))
    return str(arts)


def track(t: dict) -> dict | None:
    vid = t.get("videoId")
    if not vid:
        return None
    album = t.get("album")
    return {
        "videoId": vid,
        "title": t.get("title", ""),
        "artists": artists_str(t),
        "artistId": ((t.get("artists") or [{}])[0] or {}).get("id"),
        "artistList": [{"name": a.get("name"), "id": a.get("id")}
                       for a in (t.get("artists") or []) if isinstance(a, dict) and a.get("name")],
        "album": album.get("name") if isinstance(album, dict) else album,
        "albumId": album.get("id") if isinstance(album, dict) else None,
        "duration": t.get("duration") or t.get("length"),
        "durationSeconds": t.get("duration_seconds"),
        "thumbnail": thumb(t, 226),
        "likeStatus": t.get("likeStatus"),
        "setVideoId": t.get("setVideoId"),
    }


def tracks(items: list | None) -> list[dict]:
    return [x for x in (track(t) for t in (items or [])) if x]


def card(c: dict) -> dict | None:
    """Item genérico de una cuadrícula: canción, playlist, álbum o artista."""
    if c.get("videoId") and not c.get("playlistId", "").startswith("OLAK"):
        t = track(c)
        if t:
            return {"type": "song", "id": t["videoId"], "title": t["title"],
                    "subtitle": t["artists"], "thumbnail": thumb(c), "track": t}
    if c.get("browseId", "").startswith(("MPREb", "OLAK")) or c.get("type") in ("Album", "Single", "EP"):
        return {"type": "album", "id": c.get("browseId"), "title": c.get("title", ""),
                "subtitle": c.get("year") or artists_str(c) or c.get("type", "Álbum"), "thumbnail": thumb(c)}
    if c.get("browseId", "").startswith("MPSP"):  # podcast
        ch = c.get("channel")
        return {"type": "playlist", "id": c["browseId"], "title": c.get("title", ""),
                "subtitle": "Podcast • " + ((ch or {}).get("name") if isinstance(ch, dict) else (ch or "")),
                "thumbnail": thumb(c)}
    if c.get("playlistId") or c.get("browseId", "").startswith(("VL", "PL", "RD")):
        pid = c.get("playlistId") or c.get("browseId")
        return {"type": "playlist", "id": pid, "title": c.get("title", ""),
                "subtitle": c.get("description") or c.get("author") or artists_str(c) or "Playlist",
                "thumbnail": thumb(c)}
    if c.get("browseId", "").startswith("UC") or c.get("subscribers"):
        return {"type": "artist", "id": c.get("browseId"), "title": c.get("title") or c.get("artist", ""),
                "subtitle": c.get("subscribers") or "Artista", "thumbnail": thumb(c)}
    return None


def cards(items: list | None) -> list[dict]:
    out = []
    for c in items or []:
        try:
            x = card(c)
        except Exception:  # noqa: BLE001 - formatos raros de YouTube no deben tumbar la vista
            x = None
        if x and x.get("id"):
            out.append(x)
    return out


# ---------- endpoints ----------

@app.get("/status")
def status() -> dict:
    if not BROWSER_JSON.exists():
        return {"loggedIn": False}
    try:
        acc = yt().get_account_info()
        return {"loggedIn": True, "name": acc.get("accountName"),
                "photo": acc.get("accountPhotoUrl")}
    except Exception as e:  # noqa: BLE001
        return {"loggedIn": False, "error": str(e)}


def _reset_en() -> None:
    global _yt_en
    _yt_en = None


@app.get("/auth/browsers")
def auth_browsers() -> list[dict]:
    return auth.installed_browsers()


@app.post("/auth/open")
def auth_open(browser: str = "opera") -> dict:
    auth.open_login(browser)
    return {"ok": True}


@app.post("/auth/connect")
def auth_connect(browser: str = "opera", authuser: str = "0") -> dict:
    """Intenta tomar la sesión del navegador. 409 = todavía no hay sesión."""
    global _yt
    try:
        auth.connect_from_browser(browser, None, authuser)
    except auth.NoSession as e:
        raise HTTPException(409, str(e)) from e
    except Exception as e:  # noqa: BLE001 - llavero bloqueado, perfil no encontrado, etc.
        raise HTTPException(500, f"No se pudieron leer las cookies de {browser}: {e}") from e
    _yt = None
    _reset_en()
    try:
        acc = auth.account_info()
    except Exception as e:  # noqa: BLE001
        raise HTTPException(409, f"Sesión encontrada pero YouTube Music no la aceptó: {e}") from e
    return {"loggedIn": True, **acc}


class PasteBody(BaseModel):
    headers: str


@app.post("/auth/paste")
def auth_paste(body: PasteBody) -> dict:
    """Conexión manual: encabezados de una petición a music.youtube.com copiados en DevTools."""
    global _yt
    try:
        auth.connect_from_paste(body.headers)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(400, f"No se pudieron leer los encabezados: {e}") from e
    _yt = None
    _reset_en()
    try:
        return {"loggedIn": True, **auth.account_info()}
    except Exception as e:  # noqa: BLE001
        raise HTTPException(409, f"YouTube Music no aceptó esos encabezados: {e}") from e


@app.post("/auth/logout")
def auth_logout() -> dict:
    global _yt
    auth.logout()
    _yt = None
    _reset_en()
    _stream_cache.clear()
    return {"ok": True}


@app.get("/home")
def home(limit: int = 6) -> list[dict]:
    sections = yt().get_home(limit=limit)
    return [{"title": s.get("title", ""), "items": cards(s.get("contents"))}
            for s in sections if s.get("contents")]


@app.get("/search")
def search(q: str, filter: str | None = None) -> dict:
    if filter:
        res = yt_en().search(q, filter=filter, limit=40)
        if filter in ("songs", "videos"):
            return {"songs": tracks(res)}
        return {"items": cards(res)}
    res = yt().search(q, limit=20)
    songs = [r for r in res if r.get("resultType") in ("song", "video")]
    other = [r for r in res if r.get("resultType") in ("album", "playlist", "artist")]
    for r in other:
        if r.get("resultType") == "artist":
            r.setdefault("title", r.get("artist"))
            r.setdefault("subscribers", "Artista")
    return {"songs": tracks(songs), "items": cards(other)}


@app.get("/library/playlists")
def library_playlists() -> list[dict]:
    items = cards(yt().get_library_playlists(limit=None))
    # Podcasts guardados (sin repetir "Nuevos episodios" / "Para más tarde")
    try:
        known = {i["id"] for i in items} | {"VLRDPN", "VLSE", "RDPN", "SE"}
        pods = [c for c in cards(yt().get_library_podcasts(limit=50)) if c["id"] not in known]
        items += pods
    except Exception:  # noqa: BLE001 - si falla, al menos las playlists
        pass
    return items


@app.get("/library/albums")
def library_albums() -> list[dict]:
    return cards(yt().get_library_albums(limit=100))


@app.get("/library/artists")
def library_artists() -> list[dict]:
    res = yt().get_library_artists(limit=100)
    for a in res:
        a.setdefault("title", a.get("artist"))
        a.setdefault("subscribers", a.get("songs") or "Artista")
    return cards(res)


@app.get("/library/history")
def history() -> list[dict]:
    return tracks(yt().get_history())


# Listas de episodios de podcast (no son playlists normales para ytmusicapi)
_EPISODE_LISTS = {"RDPN", "SE"}  # Nuevos episodios, Episodios para más tarde


def _compact_duration(d: str | None) -> str | None:
    """'1 h 7 min' / '12 min 3 s' -> '1:07:00' / '12:03'."""
    if not d or ":" in d:
        return d
    def grab(unit: str) -> int:
        m = re.search(rf"(\d+)\s*{unit}\b", d)
        return int(m.group(1)) if m else 0
    h, m, sec = grab("h"), grab("min"), grab("s")
    return f"{h}:{m:02d}:{sec:02d}" if h else f"{m}:{sec:02d}"


def episode(e: dict, podcast: str | None = None) -> dict | None:
    """Episodio de podcast con el mismo formato que una canción."""
    vid = e.get("videoId")
    if not vid:
        return None
    pod = e.get("podcast") if isinstance(e.get("podcast"), dict) else {}
    return {
        "videoId": vid,
        "title": e.get("title", ""),
        "artists": pod.get("name") or podcast or e.get("date") or "Podcast",
        "artistId": None,
        "album": e.get("date"),
        "albumId": None,
        "duration": _compact_duration(e.get("duration")),
        "durationSeconds": None,
        "thumbnail": thumb(e, 400),
        "likeStatus": None,
        "setVideoId": None,
        "isEpisode": True,
    }


def episodes(items: list | None, podcast: str | None = None) -> list[dict]:
    return [x for x in (episode(e, podcast) for e in (items or [])) if x]


def _author_name(p: dict) -> str | None:
    a = p.get("author")
    if isinstance(a, dict):
        return a.get("name")
    return a if isinstance(a, str) else None


@app.get("/playlist/{pid}")
def playlist(pid: str) -> dict:
    if pid.startswith("VL"):
        pid = pid[2:]
    if pid.startswith("MPSP"):  # un podcast de tu biblioteca
        pod = yt().get_podcast(pid, limit=100)
        name = _author_name(pod) or pod.get("title")
        return {"id": pid, "title": pod.get("title"), "subtitle": name, "kind": "podcast",
                "thumbnail": thumb(pod, 544), "tracks": episodes(pod.get("episodes"), pod.get("title"))}
    if pid not in _EPISODE_LISTS:
        try:
            p = yt().get_playlist(pid, limit=None if pid == "LM" else 500)
            return {"id": pid, "title": p.get("title"),
                    "subtitle": _author_name(p) or p.get("description"),
                    "thumbnail": thumb(p, 544), "tracks": tracks(p.get("tracks"))}
        except KeyError:
            pass  # formato de episodios: lo intentamos abajo
    e = yt().get_episodes_playlist(f"VL{pid}")
    eps = episodes(e.get("episodes"))
    return {"id": pid, "title": e.get("title"), "subtitle": "Episodios de tus podcasts", "kind": "episodes",
            "thumbnail": thumb(e, 544) or (eps[0]["thumbnail"] if eps else None), "tracks": eps}


@app.get("/album/{bid}")
def album(bid: str) -> dict:
    if bid.startswith("OLAK"):
        bid = yt().get_album_browse_id(bid) or bid
    a = yt().get_album(bid)
    cover = thumb(a, 544)
    ts = tracks(a.get("tracks"))
    for t in ts:
        t["thumbnail"] = t["thumbnail"] or cover
        t["album"] = t["album"] or a.get("title")
    return {"id": bid, "title": a.get("title"),
            "subtitle": f"{artists_str(a)} · {a.get('year', '')}", "thumbnail": cover, "tracks": ts}


@app.get("/artist/{cid}")
def artist(cid: str) -> dict:
    a = yt().get_artist(cid)
    songs = a.get("songs") or {}
    ts = tracks(songs.get("results"))
    sections = []
    for key, label in (("albums", "Álbumes"), ("singles", "Sencillos"), ("playlists", "Playlists"),
                       ("related", "Artistas similares")):
        sec = a.get(key) or {}
        items = cards(sec.get("results"))
        if items:
            sections.append({"title": label, "items": items})
    return {"id": cid, "title": a.get("name"), "subtitle": a.get("subscribers"),
            "thumbnail": thumb(a, 800), "tracks": ts, "sections": sections}


@app.get("/radio/{video_id}")
def radio(video_id: str, playlistId: str | None = None) -> dict:
    w = yt().get_watch_playlist(videoId=video_id, playlistId=playlistId, limit=40, radio=playlistId is None)
    return {"tracks": tracks(w.get("tracks")), "lyrics": w.get("lyrics")}


_info_cache: dict[str, dict] = {}


@app.get("/trackinfo/{video_id}")
def trackinfo(video_id: str) -> dict:
    """Álbum y artistas de una canción (cuando la lista de origen no los trae)."""
    if video_id in _info_cache:
        return _info_cache[video_id]
    w = yt().get_watch_playlist(videoId=video_id, limit=1)
    t = track((w.get("tracks") or [{}])[0]) or {}
    data = {"albumId": t.get("albumId"), "album": t.get("album"),
            "artistId": t.get("artistId"), "artistList": t.get("artistList") or []}
    _info_cache[video_id] = data
    return data


@app.get("/lyrics/{video_id}")
def lyrics(video_id: str) -> dict:
    w = yt().get_watch_playlist(videoId=video_id, limit=1)
    bid = w.get("lyrics")
    if not bid:
        return {"text": None}
    lyr = yt().get_lyrics(bid) or {}
    return {"text": lyr.get("lyrics"), "source": lyr.get("source")}


_moods_cache: tuple[float, list] | None = None


@app.get("/explore/moods")
def explore_moods() -> list[dict]:
    global _moods_cache
    if _moods_cache and _moods_cache[0] > time.time():
        return _moods_cache[1]
    cats = yt().get_mood_categories()
    data = [{"title": k, "items": v} for k, v in cats.items()]
    _moods_cache = (time.time() + 6 * 3600, data)
    return data


@app.get("/explore/mood/{params}")
def explore_mood(params: str) -> list[dict]:
    return cards(yt().get_mood_playlists(params))


@app.post("/rate/{video_id}")
def rate(video_id: str, rating: str = "LIKE") -> dict:
    if rating not in ("LIKE", "DISLIKE", "INDIFFERENT"):
        raise HTTPException(400, "rating inválido")
    yt().rate_song(video_id, rating)
    return {"ok": True}


# ---------- audio ----------
# Resolver el audio con yt-dlp tarda ~2-3 s, así que:
#  * se usa el cliente "web_music" (el más rápido y da Opus 256 kbps con Premium),
#  * cada hilo reutiliza su instancia de YoutubeDL (evita reinicializar),
#  * la app pide precargar las siguientes canciones (/prefetch) y las que
#    tienen el ratón encima, de modo que al pulsar ya están resueltas.

API_VERSION = int(_os.environ.get("YTM_FAKE_API", "12"))
STREAM_TTL = 4 * 3600  # las URLs de googlevideo duran ~6 h

_stream_cache: dict[str, tuple[float, dict]] = {}
_inflight: dict[str, Future] = {}
_stream_lock = threading.Lock()
_pool = ThreadPoolExecutor(max_workers=3, thread_name_prefix="ytdlp")
_tls = threading.local()


def _base_opts() -> dict[str, Any]:
    opts: dict[str, Any] = {
        "format": "bestaudio[ext=webm]/bestaudio/best",
        "quiet": True,
        "no_warnings": True,
        "noplaylist": True,
        "skip_download": True,
    }
    if COOKIES_TXT.exists():
        opts["cookiefile"] = str(COOKIES_TXT)
    return opts


def _ydl(fast: bool) -> yt_dlp.YoutubeDL:
    key = "fast" if fast else "full"
    inst = getattr(_tls, key, None)
    if inst is None:
        opts = _base_opts()
        if fast:
            opts["extractor_args"] = {"youtube": {"player_client": ["web_music"]}}
        inst = yt_dlp.YoutubeDL(opts)
        setattr(_tls, key, inst)
    return inst


def _resolve(video_id: str) -> dict:
    url = f"https://music.youtube.com/watch?v={video_id}"
    try:
        info = _ydl(fast=True).extract_info(url, download=False)
    except Exception:  # noqa: BLE001 - algunos videos necesitan los clientes por defecto
        info = _ydl(fast=False).extract_info(url, download=False)
    data = {"url": info["url"], "duration": info.get("duration"),
            "headers": info.get("http_headers") or {}}
    with _stream_lock:
        _stream_cache[video_id] = (time.time() + STREAM_TTL, data)
    return data


def _get_stream(video_id: str) -> Future:
    """Future con el audio de la canción (cacheado o en curso)."""
    with _stream_lock:
        hit = _stream_cache.get(video_id)
        if hit and hit[0] > time.time():
            f: Future = Future()
            f.set_result(hit[1])
            return f
        fut = _inflight.get(video_id)
        if fut is None:
            fut = _pool.submit(_resolve, video_id)
            _inflight[video_id] = fut
            fut.add_done_callback(lambda _f, v=video_id: _inflight.pop(v, None))
        return fut


# ---------- video (modo videoclip en pantalla completa) ----------

_video_cache: dict[str, tuple[float, dict]] = {}
_video_inflight: dict[str, Future] = {}
_VIDEO_TYPES_WITH_VIDEO = ("MUSIC_VIDEO_TYPE_OMV", "MUSIC_VIDEO_TYPE_UGC", "MUSIC_VIDEO_TYPE_OFFICIAL_SOURCE_MUSIC")


def _video_ydl(fast: bool) -> yt_dlp.YoutubeDL:
    key = "vfast" if fast else "vfull"
    inst = getattr(_tls, key, None)
    if inst is None:
        opts = _base_opts()
        # video sin audio hasta 1080p (H.264 primero: decodifica por hardware) + mejor audio
        opts["format"] = (
            "bestvideo[height<=1080][vcodec^=avc1]+bestaudio/"
            "bestvideo[height<=1080]+bestaudio/best[height<=1080]"
        )
        if fast:
            opts["extractor_args"] = {"youtube": {"player_client": ["web_music"]}}
        inst = yt_dlp.YoutubeDL(opts)
        setattr(_tls, key, inst)
    return inst


def _resolve_video(video_id: str) -> dict:
    # ¿La canción es en sí un video, o tiene un videoclip oficial asociado?
    w = yt().get_watch_playlist(videoId=video_id, limit=1)
    t = (w.get("tracks") or [{}])[0]
    vtype = t.get("videoType")
    target = None
    if vtype in _VIDEO_TYPES_WITH_VIDEO:
        target = video_id
    elif (t.get("counterpart") or {}).get("videoId"):
        target = t["counterpart"]["videoId"]
    if not target:
        data = {"available": False, "reason": "Esta canción no tiene videoclip"}
    else:
        url = f"https://www.youtube.com/watch?v={target}"
        try:
            info = _video_ydl(fast=True).extract_info(url, download=False)
        except Exception:  # noqa: BLE001
            info = _video_ydl(fast=False).extract_info(url, download=False)
        fmts = info.get("requested_formats") or [info]
        video = next((f for f in fmts if f.get("vcodec") not in (None, "none")), fmts[0])
        audio = next((f for f in fmts if f.get("vcodec") in (None, "none")), None)
        data = {
            "available": True,
            "videoId": target,
            "sameAsAudio": target == video_id,
            "videoUrl": video["url"],
            "audioUrl": audio["url"] if audio else None,
            "height": video.get("height"),
            "headers": info.get("http_headers") or {},
        }
    with _stream_lock:
        _video_cache[video_id] = (time.time() + STREAM_TTL, data)
    return data


def _get_video(video_id: str) -> Future:
    with _stream_lock:
        hit = _video_cache.get(video_id)
        if hit and hit[0] > time.time():
            f: Future = Future()
            f.set_result(hit[1])
            return f
        fut = _video_inflight.get(video_id)
        if fut is None:
            fut = _pool.submit(_resolve_video, video_id)
            _video_inflight[video_id] = fut
            fut.add_done_callback(lambda _f, v=video_id: _video_inflight.pop(v, None))
        return fut


@app.get("/video/{video_id}")
def video(video_id: str) -> dict:
    try:
        return _get_video(video_id).result(timeout=60)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(502, f"No se pudo obtener el video: {e}") from e


@app.get("/version")
def version() -> dict:
    return {"api": API_VERSION}


@app.get("/stream/{video_id}")
def stream(video_id: str) -> dict:
    try:
        return _get_stream(video_id).result(timeout=60)
    except Exception as e:  # noqa: BLE001
        raise HTTPException(502, f"No se pudo obtener el audio: {e}") from e


@app.post("/prefetch")
def prefetch(ids: str, video: bool = False) -> dict:
    """Resuelve en segundo plano el audio (o el video) de varias canciones."""
    wanted = [i for i in ids.split(",") if i][:6]
    for v in wanted:
        _get_video(v) if video else _get_stream(v)
    return {"queued": len(wanted)}


@app.post("/shutdown")
def shutdown() -> dict:
    import os
    import signal

    # Salida inmediata (sin esperar conexiones abiertas) para que la app
    # nueva no quede hablando con un proceso a medio cerrar.
    threading.Timer(0.2, lambda: os._exit(0)).start()
    return {"ok": True}


# Apps que están usando este backend. Se apaga solo cuando todas terminan,
# así abrir y cerrar la app rápido no deja a la nueva sin backend.
_clients: set[int] = set()
_clients_lock = threading.Lock()


@app.post("/attach")
def attach(pid: int) -> dict:
    with _clients_lock:
        _clients.add(pid)
    return {"ok": True, "clients": len(_clients)}


def _watch_clients() -> None:
    import os
    import signal

    empty_ticks = 0
    while True:
        time.sleep(3)
        with _clients_lock:
            for pid in list(_clients):
                try:
                    os.kill(pid, 0)
                except ProcessLookupError:
                    _clients.discard(pid)
            empty = not _clients
        # Dos comprobaciones seguidas sin clientes (~6 s) antes de apagarse:
        # da tiempo a que una app que se está abriendo se registre.
        empty_ticks = empty_ticks + 1 if empty else 0
        if empty_ticks >= 2:
            os._exit(0)


if __name__ == "__main__":
    import argparse

    ap = argparse.ArgumentParser()
    ap.add_argument("--parent-pid", type=int, default=None)
    args = ap.parse_args()
    if args.parent_pid:
        _clients.add(args.parent_pid)
        threading.Thread(target=_watch_clients, daemon=True).start()
    auth.refresh_from_source()
    uvicorn.run(app, host=HOST, port=PORT, log_level="warning")
