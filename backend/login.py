"""Conecta la app con tu cuenta de YouTube Music desde la terminal.

(También puedes hacerlo desde la propia app con el botón "Conectar".)

    python login.py                     # Opera (por defecto)
    python login.py --browser chromium  # o brave, chrome, firefox, vivaldi
    python login.py --paste             # pegar headers copiados de DevTools
"""

import argparse
import sys

import auth


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--browser", default="opera", help=" | ".join(auth.BROWSERS))
    ap.add_argument("--profile", default=None, help="perfil del navegador (opcional)")
    ap.add_argument("--authuser", default="0", help="índice de cuenta si tienes varias (0, 1, ...)")
    ap.add_argument("--paste", action="store_true", help="pegar headers manualmente")
    args = ap.parse_args()

    try:
        if args.paste:
            auth.connect_from_paste()
        else:
            auth.connect_from_browser(args.browser, args.profile, args.authuser)
    except auth.NoSession as e:
        sys.exit(f"{e} Abre {auth.LOGIN_URL} en ese navegador, inicia sesión y vuelve a intentar.")

    try:
        acc = auth.account_info()
        print(f"✔ Conectado como: {acc['name']} ({acc.get('handle') or 'sin handle'})")
    except Exception as e:  # noqa: BLE001
        sys.exit(f"⚠ Credenciales guardadas, pero la verificación falló: {e}\n"
                 "  Prueba --authuser 1 si tienes varias cuentas, o el modo --paste.")


if __name__ == "__main__":
    main()
