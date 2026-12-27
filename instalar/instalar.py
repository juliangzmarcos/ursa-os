#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
instalar.py — installs UrsaOS on this Mac (24 Dec 2026).

  python3 instalar/instalar.py                       → opens the installer in the browser (the same as double-clicking install.command)

And for Claude Code, Codex or anyone who prefers the Terminal (INSTALL-WITH-AI.md):
  python3 instalar/instalar.py --look [FOLDER]       → what the Mac is missing and which folders there are, in JSON. It writes nothing
  python3 instalar/instalar.py --plan ANSWERS        → the list of what it would do, in JSON. It writes nothing
  python3 instalar/instalar.py --do ANSWERS          → does it
  python3 instalar/instalar.py --skills [PROFILE…]   → adds the skills your profiles are missing and, if you name another one, its skills. It doesn’t touch yours
  python3 instalar/instalar.py --telegram            → turns on the bot and the morning summary (first: automaticas/telegram.py token)
  python3 instalar/instalar.py --check               → is everything all right? Settings, folders, panel, app and bot, one by one. It only looks
  python3 instalar/instalar.py --update              → brings what’s new from GitHub and, if it changes, builds the app again. Your things stay untouched
  python3 instalar/instalar.py --uninstall           → stops UrsaOS and sends the app to the Trash; your folders stay untouched

ANSWERS is a JSON file like instalar/answers.example.json. The browser’s server only listens on this Mac (127.0.0.1), with a new key every time, and it
turns itself off when it’s done or after half an hour without use.
"""
import sys

if sys.platform != "darwin":      # antes de nada: lo demás ya usa cosas del Mac
    sys.exit("UrsaOS only works on a Mac, for now. You can see what it looks like in docs/index.html, with your browser.")

import json
import os
import re
import secrets
import subprocess
import threading
import time
import urllib.request
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import quote

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import mirar   # noqa: E402
import poner   # noqa: E402
import perfiles   # noqa: E402

CLAVE = secrets.token_urlsafe(24)
SIN_USAR = 1800
ENSAYO = ('<p id="ensayo"><b>This is a rehearsal.</b> It’s what anyone who downloads UrsaOS will see. You’re in a made-up home: your real folders don’t show up, '
          'and nothing is left behind when you finish.</p>')
_marcha = {"pasos": [], "va": None, "texto": "", "fin": None}
_cerrojo = threading.Lock()
_ultimo = [time.time()]


def carpeta(p):
    """Lo que hay en esa carpeta y qué oso le pega a cada una."""
    raiz, mal = mirar.raiz_valida(p.get("raiz"))
    if mal:
        return {"mal": mal}
    existe = os.path.isdir(raiz)
    lista = mirar.carpetas(raiz) if existe else []
    return {"raiz": raiz, "existe": existe, "vacia": not lista, "areas": mirar.proponer(lista)}


def donde(p):
    """Las carpetas que se pueden elegir, para no tener que escribir ninguna ruta."""
    d, mal = mirar.donde(p.get("dentro"))
    return {"mal": mal} if mal else d


def con_claude(p):
    raiz, mal = mirar.raiz_valida(p.get("raiz"))
    if mal or not os.path.isdir(raiz):
        return {"mal": mal or "That folder doesn’t exist."}
    areas, mal = mirar.con_claude(mirar.carpetas(raiz))
    return {"mal": mal} if mal else {"areas": areas}


def ciudad(p):
    """Open-Meteo, gratis y sin cuenta: del nombre de una ciudad, su centro."""
    n = " ".join(str(p.get("nombre") or "").split())[:60]
    if len(n) < 2:
        return {"lista": []}
    try:
        with urllib.request.urlopen("https://geocoding-api.open-meteo.com/v1/search?count=5&language=en&name=" + quote(n), timeout=8) as r:
            d = json.load(r)
    except (OSError, ValueError):
        return {"mal": "There’s no connection. You can skip it and add it later."}
    return {"lista": [{"ciudad": x["name"], "donde": ", ".join(y for y in (x.get("admin1"), x.get("country")) if y), "lat": x["latitude"], "lon": x["longitude"], "zona": x.get("timezone") or "auto"}
                      for x in d.get("results") or [] if "latitude" in x and "longitude" in x]}


def calendarios(p):
    lista, mal = mirar.calendarios()
    return {"mal": mal} if mal else {"lista": [{"nombre": c, "tipo": mirar.tipo_de_calendario(c)} for c in lista]}


def plan(p):
    try:
        pasos, _ = poner.plan(p)
    except poner.No as e:
        return {"mal": str(e)}
    return {"pasos": pasos}


def hacer(p):
    with _cerrojo:
        if _marcha["va"] is not None and _marcha["fin"] is None:
            return {"mal": "It’s already installing."}
        try:
            pasos, _ = poner.plan(p)
        except poner.No as e:
            return {"mal": str(e)}
        _marcha.update(pasos=pasos, va=0, texto="", fin=None)

    def di(i, texto):
        if i is not None:
            _marcha["va"] = i
        _marcha["texto"] = texto

    def trabaja():
        try:
            fin = poner.hacer(p, di)
        except Exception as e:      # que se vea en la página, no solo en la Terminal
            fin = {"bien": False, "avisos": ["%s: %s" % (type(e).__name__, e)], "hecho": 0}
        _marcha["fin"] = fin
        print("✓ UrsaOS is installed. You can close this window now." if fin["bien"] else "✗ It stopped halfway: the page says why.", flush=True)
    threading.Thread(target=trabaja, daemon=True).start()
    return {"ok": True}


def marcha(p):
    return dict(_marcha, pasos=len(_marcha["pasos"]))


def requisitos(p):
    return {"lista": mirar.requisitos(), "casa": mirar.CASA, "ya": os.path.exists(poner.config.FICHERO), "otro": poner.otro(), "salas": poner.config.SALAS,
            "perfiles": [{"id": i, "nombre": x["nombre"], "emoji": x["emoji"], "frase": x["frase"], "areas": x.get("areas", []), "skills": [[k["titulo"], k["para"]] for k in perfiles.skills(i)], "empezar": x["empezar"]}
                         for i, x in perfiles.todos().items() if not x.get("siempre")],
            "sin_perfil": [c for x in perfiles.todos().values() if x.get("siempre") for c in x.get("areas", [])], "areas": perfiles.areas(), "mundos": [{"nombre": m, "foto": foto_de(m)} for m in poner.MUNDOS]}


def herramientas(p):
    """Abre la ventana de Apple para instalar sus herramientas de programar. Lo mismo que «xcode-select --install»."""
    subprocess.run(["/usr/bin/xcode-select", "--install"], capture_output=True)
    return {"ok": True}


def mundo(p):
    return {"ok": poner.elegir_mundo(p.get("nombre"))}


def foto_de(m):
    return "/mundos/%s.jpg" % poner.config.sin_tildes(m)


PIDEN = {"/api/requisitos": requisitos, "/api/herramientas": herramientas, "/api/mundo": mundo,
         "/api/carpeta": carpeta, "/api/donde": donde, "/api/claude": con_claude, "/api/ciudad": ciudad, "/api/calendarios": calendarios, "/api/plan": plan, "/api/hacer": hacer, "/api/marcha": marcha}


class Pide(BaseHTTPRequestHandler):
    def _manda(self, cuerpo, tipo, codigo=200):
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(cuerpo)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'")
        self.end_headers()
        self.wfile.write(cuerpo)

    def _vale(self):
        """Solo desde este Mac y con la dirección de verdad (una web que apunte su nombre a 127.0.0.1 no entra)."""
        return self.headers.get("Host", "") in ("127.0.0.1:%d" % self.server.server_port, "localhost:%d" % self.server.server_port)

    def do_GET(self):
        _ultimo[0] = time.time()
        que = self.path.split("?")[0]
        if self._vale() and que in {foto_de(m) for m in poner.MUNDOS}:
            with open(os.path.join(poner.URSA, "app", "muestras", os.path.basename(que)), "rb") as f:
                return self._manda(f.read(), "image/jpeg")
        if not self._vale() or que != "/":
            return self._manda(b"no", "text/plain", 404)
        with open(os.path.join(AQUI, "web.html"), encoding="utf-8") as f:
            self._manda(f.read().replace("__CLAVE__", CLAVE).replace("<!-- ensayo -->", ENSAYO if os.environ.get("URSA_INSTALAR_ENSAYO") else "").encode("utf-8"), "text/html; charset=utf-8")

    def do_POST(self):
        _ultimo[0] = time.time()
        n = self.headers.get("Content-Length", "0")
        if not self._vale() or not secrets.compare_digest(self.headers.get("X-Clave", ""), CLAVE) or self.path not in PIDEN or not n.isdigit() or int(n) > 200000:
            return self._manda(b'{"mal": "not allowed"}', "application/json", 403)
        try:
            p = json.loads(self.rfile.read(int(n)) or b"{}")
            sale = PIDEN[self.path](p if isinstance(p, dict) else {})
        except Exception as e:
            sale = {"mal": "%s: %s" % (type(e).__name__, e)}
        self._manda(json.dumps(sale, ensure_ascii=False).encode("utf-8"), "application/json")
        if self.path == "/api/marcha" and _marcha["fin"]:
            _marcha["visto"] = True

    def log_message(self, *a):
        pass


def panel(abrir=True):
    srv = ThreadingHTTPServer(("127.0.0.1", int(os.environ.get("URSA_INSTALAR_PUERTO", "0"))), Pide)
    srv.daemon_threads = True
    url = "http://127.0.0.1:%d/" % srv.server_port
    print("The UrsaOS installer is open in your browser:\n  %s\n(Ctrl+C to close it without installing anything)" % url, flush=True)
    if abrir:
        webbrowser.open(url)

    def apaga():
        while time.time() - _ultimo[0] < (120 if _marcha.get("visto") else SIN_USAR) or (_marcha["va"] is not None and _marcha["fin"] is None):
            time.sleep(5)
        srv.shutdown()
    threading.Thread(target=apaga, daemon=True).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        print("\nClosed.")


def _respuestas(ruta):
    with (sys.stdin if ruta == "-" else open(ruta, encoding="utf-8")) as f:
        return json.load(f)


def telegram():
    """El bot necesita su propio bot de Telegram: la clave la guarda telegram.py en el Llavero, nunca en un fichero."""
    r = subprocess.run([sys.executable, os.path.join(poner.URSA, "automaticas", "telegram.py"), "comprobar"], capture_output=True, text=True)
    if r.returncode:
        print("First, the bot’s key (docs/telegram.md). %s" % (r.stdout + r.stderr).strip()[:200])
        return 1
    if not poner.motor.dentro():
        print("First, get UrsaOS running with install.command.")
        return 1
    for q in ("bot", "resumen"):
        poner.motor.poner(q, True)
    print("✓ The bot and the morning summary are on. You can turn them off in the app, in Settings → What it does on its own.")
    return 0


def comprobar():
    """[(bien, qué, detalle)]. Solo mira."""
    c, out = poner.config, []

    def pon(bien, que, detalle=""):
        out.append((bool(bien), que, "" if bien else detalle))
    pon(os.path.exists(c.FICHERO), "Settings (ursaos.json)", "missing: install it with install.command")
    pon(not c.AVISOS, "The settings make sense", " · ".join(c.AVISOS))
    faltan = [a["carpeta"] for a in c.AREAS if not os.path.isdir(os.path.join(c.RAIZ, a["carpeta"]))]
    pon(not faltan, "Your areas’ folders", "these don’t exist: " + ", ".join(faltan))
    pon(os.path.isabs(c.claude()), "Claude Code", "I can’t find it. In the Terminal: curl -fsSL https://claude.ai/install.sh | bash")
    if os.path.isabs(c.claude()):
        pon(mirar.con_cuenta(c.claude()), "Your account, in Claude Code", "you haven’t logged in. In the Terminal: claude auth login")
    if c.C["perfiles"]:
        import ampliar
        faltan = [x["nombre"] for g in poner.skills(ampliar._ahora()) for x in g["lista"] if not os.path.isdir(x["carpeta"])]
        pon(not faltan, "Your profiles’ skills", "missing: %s. Add them with: python3 instalar/instalar.py --skills" % ", ".join(faltan))
    otro, m = poner.otro(), poner.motor.lista()
    if not m["dentro"] and not os.path.isdir(poner.APP):
        pon(True, "Without the app: just the folders and the skills")
        return out
    pon(m["dentro"] and not otro, "UrsaOS is installed", "it belongs to another UrsaOS, in " + otro if otro else "run the installer again")
    if m["dentro"]:
        pon(m["vivo"], "It’s running", "open the app" if os.path.isdir(poner.APP) else "the app is missing: run the installer again")
        for x in m["piezas"]:
            if x["fallo"]:
                pon(False, "%s works" % x["nombre"], x["fallo"])
    pon(poner.espera_panel(3), "The panel answers", "see panel/cache/servidor.log")
    try:
        with open(os.path.join(poner.URSA, "panel", "cache", "estado.json"), encoding="utf-8") as f:
            d = json.load(f)
        hace = time.time() - time.mktime(time.strptime(d["generado"][:19], "%Y-%m-%d %H:%M:%S"))
        malos = sorted(k for k, v in d.items() if isinstance(v, dict) and v.get("error"))
        pon(hace < 3600, "The data is up to date", "it’s %d min old" % (hace / 60))
        pon(not malos, "Everything reads without errors", " · ".join("%s: %s" % (k, str(d[k]["error"])[:100]) for k in malos))
    except (OSError, ValueError, KeyError):
        pon(False, "The panel’s data", "there isn’t any yet: give it a minute")
    if os.path.isdir(poner.APP):
        pon(poner.version_de_la_app() == poner.version_del_codigo(), "The app is up to date", "there’s newer code: app/construir.sh --instalar")
    return out


EN_INGLES = {"--no-open": "--sin-abrir", "--look": "--mirar", "--do": "--hacer", "--check": "--comprobar", "--update": "--actualizar", "--uninstall": "--quitar"}


def main(a):
    a = [EN_INGLES.get(x, x) for x in a]
    if not a or a == ["--sin-abrir"]:
        panel(abrir=not a)
        return 0
    if a[0] == "--mirar":
        d = {"requisitos": mirar.requisitos()}
        if len(a) > 1:
            d["carpeta"] = carpeta({"raiz": a[1]})
        print(json.dumps(d, ensure_ascii=False, indent=1))
        return 0 if all(r["bien"] or not r["hace_falta"] for r in d["requisitos"]) else 1
    if a[0] in ("--plan", "--hacer") and len(a) == 2:
        try:
            r = _respuestas(a[1])
            if a[0] == "--plan":
                print(json.dumps(poner.plan(r)[0], ensure_ascii=False, indent=1))
                return 0
            antes = [None]

            def di(i, texto):
                if i is not None and i != antes[0]:
                    antes[0] = i
                    print("· " + texto, flush=True)
            fin = poner.hacer(r, di)
        except (OSError, ValueError, poner.No) as e:
            print("✗ %s" % e)
            return 2
        for x in fin["avisos"]:
            print("⚠️ " + x)
        print("✓ UrsaOS is installed." if fin["bien"] else "✗ It stopped halfway: fix what it says above and run it again; what’s already done isn’t repeated.")
        return 0 if fin["bien"] else 1
    if a == ["--comprobar"]:
        l = comprobar()
        for bien, que, detalle in l:
            print("%s %s%s" % ("✅" if bien else "⚠️ ", que, ": " + detalle if detalle else ""))
        return 0 if all(b for b, _, _ in l) else 1
    if a == ["--actualizar"]:
        return 0 if poner.actualizar() else 1
    if a[0] == "--skills":
        import ampliar
        try:
            puestas = ampliar.mas_skills(a[1:])
        except poner.No as e:
            print("✗ %s" % e)
            return 2
        for n, donde in puestas:
            print("✓ %s, in %s" % (n, poner.corta(donde)))
        print("New skills: %d." % len(puestas) if puestas else "You already have them all.")
        return 0
    if a == ["--telegram"]:
        return telegram()
    if a == ["--quitar"]:
        if sys.stdin.isatty() and not re.match(r"y(?:es)?$", input("UrsaOS will stop and the app goes to the Trash. Your folders stay as they are. Are you sure? (y/n) ").strip().lower()):
            print("OK, everything stays as it is.")
            return 0
        fuera = poner.quitar()
        print("Removed: %s." % ", ".join(fuera) if fuera else "Nothing had been installed from this folder.")
        return 0
    print(__doc__)
    return 0 if a[0] in ("-h", "--help", "--ayuda") else 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
