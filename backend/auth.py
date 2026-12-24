"""Conexión con tu cuenta: toma la sesión de YouTube de un navegador local.

Genera (permisos 600, en esta carpeta):
    browser.json  -> credenciales para ytmusicapi
    cookies.txt   -> cookies para yt-dlp
"""

import json
import os
import shutil
import subprocess
from http.cookiejar import MozillaCookieJar
from pathlib import Path

HERE = Path(__file__).resolve().parent
BROWSER_JSON = HERE / "browser.json"
COOKIES_TXT = HERE / "cookies.txt"
SOURCE_JSON = HERE / "source.json"  # de qué navegador vino la sesión (sin secretos)

LOGIN_URL = (
    "https://accounts.google.com/ServiceLogin?service=youtube"
    "&continue=https%3A%2F%2Fmusic.youtube.com%2F"
)
USER_AGENT = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)

_HOME = Path.home()
# id de yt-dlp -> (nombre visible, carpeta de perfil, ejecutables posibles)
BROWSERS: dict[str, tuple[str, Path, list[str]]] = {
    "opera": ("Opera", _HOME / ".config/opera", ["opera"]),
    "chromium": ("Chromium", _HOME / ".config/chromium", ["chromium"]),
    "brave": ("Brave", _HOME / ".config/BraveSoftware/Brave-Browser", ["brave", "brave-browser"]),
    "chrome": ("Google Chrome", _HOME / ".config/google-chrome", ["google-chrome-stable", "google-chrome"]),
    "vivaldi": ("Vivaldi", _HOME / ".config/vivaldi", ["vivaldi-stable", "vivaldi"]),
    "edge": ("Microsoft Edge", _HOME / ".config/microsoft-edge", ["microsoft-edge-stable"]),
    "firefox": ("Firefox", _HOME / ".mozilla/firefox", ["firefox"]),
}


class NoSession(Exception):
    """El navegador no tiene una sesión de YouTube iniciada."""


def default_browser() -> str | None:
    """id del navegador predeterminado del sistema (xdg-settings), si se reconoce."""
    try:
        desktop = subprocess.run(["xdg-settings", "get", "default-web-browser"],
                                 capture_output=True, text=True, timeout=3).stdout.strip().lower()
    except Exception:  # noqa: BLE001
        return None
    for key, bid in (("brave", "brave"), ("vivaldi", "vivaldi"), ("opera", "opera"), ("edge", "edge"),
                     ("firefox", "firefox"), ("chromium", "chromium"), ("chrome", "chrome")):
        if key in desktop:
            return bid
    return None


def installed_browsers() -> list[dict]:
    default = default_browser()
    out = []
    for bid, (name, profile, exes) in BROWSERS.items():
        exe = next((e for e in exes if shutil.which(e)), None)
        if profile.exists() or exe:
            out.append({"id": bid, "name": name, "hasProfile": profile.exists(), "canOpen": bool(exe),
                        "default": bid == default})
    # el predeterminado primero
    out.sort(key=lambda b: not b["default"])
    return out


def open_login(browser: str) -> None:
    """Abre la página de inicio de sesión de Google/YouTube Music en ese navegador."""
    exes = BROWSERS.get(browser, ("", None, []))[2]
    exe = next((shutil.which(e) for e in exes if shutil.which(e)), None)
    cmd = [exe, LOGIN_URL] if exe else ["xdg-open", LOGIN_URL]
    subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def _secure_write(path: Path, text: str) -> None:
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.chmod(path, 0o600)


class _QuietLogger:
    def debug(self, msg): pass
    def info(self, msg): pass
    def warning(self, msg, only_once=False): pass
    def error(self, msg): pass


def _youtube_cookies(browser: str, profile: str | None) -> list:
    """Cookies de youtube.com del navegador.

    En Hyprland/Omarchy yt-dlp no reconoce el escritorio y cae al llavero
    "basic", así que las cookies cifradas (v11) no se pueden leer. Probamos
    explícitamente los llaveros reales hasta encontrar la sesión.
    """
    from yt_dlp.cookies import extract_cookies_from_browser

    best: list = []
    for keyring in (None, "GNOMEKEYRING", "KWALLET6", "KWALLET5"):
        try:
            jar = extract_cookies_from_browser(browser, profile, logger=_QuietLogger(), keyring=keyring)
        except Exception:  # noqa: BLE001 - ese llavero no existe aquí
            continue
        yt = [c for c in jar if c.domain.endswith("youtube.com")]
        if any(c.name in ("SAPISID", "__Secure-3PAPISID") for c in yt):
            return yt
        best = best or yt
    return best


def connect_from_browser(browser: str, profile: str | None = None, authuser: str = "0") -> None:
    """Lee las cookies de YouTube del navegador y guarda las credenciales.

    Lanza NoSession si no hay sesión iniciada en ese navegador.
    """
    yt = _youtube_cookies(browser, profile)
    by_name: dict[str, str] = {}
    for c in sorted(yt, key=lambda c: c.domain != ".youtube.com"):
        by_name.setdefault(c.name, c.value)
    if "__Secure-3PAPISID" not in by_name and "SAPISID" not in by_name:
        raise NoSession(f"No hay una sesión de YouTube iniciada en {BROWSERS.get(browser, (browser,))[0]}.")
    by_name.setdefault("__Secure-3PAPISID", by_name.get("SAPISID", ""))

    headers = {
        "accept": "*/*",
        "accept-language": "es-ES,es;q=0.9,en;q=0.8",
        "content-type": "application/json",
        "cookie": "; ".join(f"{k}={v}" for k, v in by_name.items()),
        "origin": "https://music.youtube.com",
        "user-agent": USER_AGENT,
        "x-goog-authuser": authuser,
        "x-origin": "https://music.youtube.com",
        # ytmusicapi recalcula este valor en cada petición; solo debe existir
        "authorization": "SAPISIDHASH 0_0",
    }
    _secure_write(BROWSER_JSON, json.dumps(headers, indent=2))

    mjar = MozillaCookieJar()
    for c in yt:
        mjar.set_cookie(c)
    mjar.save(str(COOKIES_TXT), ignore_discard=True, ignore_expires=True)
    os.chmod(COOKIES_TXT, 0o600)
    _secure_write(SOURCE_JSON, json.dumps({"browser": browser, "profile": profile, "authuser": authuser}))


def refresh_from_source() -> bool:
    """Vuelve a leer las cookies del navegador usado la última vez.

    Así la copia local se mantiene al día mientras sigas con la sesión
    abierta en el navegador. Devuelve True si se refrescó.
    """
    if not SOURCE_JSON.exists():
        return False
    src = json.loads(SOURCE_JSON.read_text())
    try:
        connect_from_browser(src["browser"], src.get("profile"), src.get("authuser", "0"))
        return True
    except Exception:  # noqa: BLE001 - si falla seguimos con las credenciales que había
        return False


def connect_from_paste(headers_raw: str | None = None) -> None:
    """Credenciales a partir de los encabezados de una petición copiada en DevTools.
    Sin [headers_raw] los pide por la terminal."""
    import ytmusicapi

    ytmusicapi.setup(filepath=str(BROWSER_JSON), headers_raw=headers_raw)
    os.chmod(BROWSER_JSON, 0o600)
    headers = json.loads(BROWSER_JSON.read_text())
    lines = ["# Netscape HTTP Cookie File"]
    for part in headers.get("cookie", "").split(";"):
        if "=" in part:
            k, v = part.strip().split("=", 1)
            lines.append(f".youtube.com\tTRUE\t/\tTRUE\t2147483647\t{k}\t{v}")
    _secure_write(COOKIES_TXT, "\n".join(lines) + "\n")
    SOURCE_JSON.unlink(missing_ok=True)  # no hay navegador del que refrescar


def account_info() -> dict:
    """Comprueba las credenciales guardadas contra YouTube Music."""
    from ytmusicapi import YTMusic

    acc = YTMusic(str(BROWSER_JSON)).get_account_info()
    return {"name": acc.get("accountName"), "handle": acc.get("channelHandle"),
            "photo": acc.get("accountPhotoUrl")}


def logout() -> None:
    for p in (BROWSER_JSON, COOKIES_TXT, SOURCE_JSON):
        p.unlink(missing_ok=True)
