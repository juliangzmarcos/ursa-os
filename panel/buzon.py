# -*- coding: utf-8 -*-
"""
buzon.py — ideas, fallos y recomendaciones sobre UrsaOS (24 dic 2026). Entran por la app (Ayuda → Mandar una idea o un fallo) o por el bot
(/idea, /fallo) y se guardan en estado/buzon.md, que lee quien trabaje en UrsaOS (también Claude, al abrir su carpeta).

Nada sale solo del Mac. Si en ursaos.json hay un `repositorio`, además se prepara el enlace a una sugerencia de GitHub ya escrita: se abre en el
navegador y la manda la persona si quiere, después de leerla. En ese enlace va lo que ha escrito y las versiones; ni su nombre, ni rutas, ni datos.

  python3 panel/buzon.py              → lo que hay sin mirar
"""
import os
import platform
import re
import sys
import threading
from datetime import datetime
from urllib.parse import urlencode

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import config   # noqa: E402

FICHERO = os.path.join(os.environ.get("URSA_ESTADO", os.path.join(config.URSA, "estado")), "buzon.md")
TIPOS = {"idea": ("💡", "Idea", "enhancement"), "fallo": ("🐞", "Bug", "bug"), "recomendacion": ("💬", "Suggestion", "feedback")}
LARGO = 3000
CABECERA = "# UrsaOS suggestion box\n\nIdeas, bugs and suggestions, newest at the bottom. When one has been looked at, `[x]` and what was done.\n\n"
_cerrojo = threading.Lock()


def limpio(texto):
    """Sin caracteres raros ni líneas en blanco de más."""
    s = "".join(c for c in str(texto or "") if c == "\n" or c.isprintable())
    return re.sub(r"\n\s*\n+", "\n", s).strip()[:LARGO]


def guardar(tipo, texto, version="", t=None):
    """(¿ha ido?, qué decir, enlace a GitHub o "")."""
    texto = limpio(texto)
    if tipo not in TIPOS:
        return False, "I don’t know what “%s” is" % str(tipo)[:20], ""
    if len(texto) < 4:
        return False, "tell me in a few more words", ""
    emoji, nombre, _ = TIPOS[tipo]
    linea = "- [ ] %s · %s %s · %s%s\n" % ((t or datetime.now()).strftime("%Y-%m-%d %H:%M"), emoji, nombre.lower(), texto.replace("\n", "\n      "), " (app %s)" % limpio(version)[:12] if version else "")
    try:
        with _cerrojo:
            os.makedirs(os.path.dirname(FICHERO), exist_ok=True)
            nuevo = not os.path.exists(FICHERO)
            with open(FICHERO, "a", encoding="utf-8") as f:
                f.write((CABECERA if nuevo else "") + linea)
    except OSError as e:
        return False, "I couldn’t save it (%s)" % e.strerror, ""
    return True, "Saved in the mailbox", enlace(tipo, texto, version)


def enlace(tipo, texto, version=""):
    """La sugerencia de GitHub, escrita y sin mandar. "" si no hay repositorio."""
    repo = re.sub(r"^https://|/$", "", config.C["repositorio"])
    if not repo:
        return ""
    _, nombre, etiqueta = TIPOS[tipo]
    texto = sin_rutas(texto)
    titulo = texto.split("\n")[0]
    cuerpo = "%s\n\n---\nUrsaOS %s · macOS %s" % (texto[:1500], limpio(version)[:12] or "?", platform.mac_ver()[0] or "?")
    return "https://%s/issues/new?%s" % (repo, urlencode({"title": "%s: %s" % (nombre, titulo[:70] + ("…" if len(titulo) > 70 else "")), "labels": etiqueta, "body": cuerpo}))


def sin_rutas(texto):
    """Un error pegado suele llevar /Users/nombre/…: eso no sale."""
    return re.sub(r"/(Users|home)/[^/\s\"'»]+", "~", texto)


def pendientes():
    try:
        with open(FICHERO, encoding="utf-8") as f:
            return [x[6:].strip() for x in f if x.startswith("- [ ] ")]
    except OSError:
        return []


if __name__ == "__main__":
    p = pendientes()
    print("\n".join("· " + x for x in p) if p else "The suggestion box is empty.")
