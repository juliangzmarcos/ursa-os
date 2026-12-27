#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
servidor.py — quien contesta a la app: el panel, en http://127.0.0.1:8765. Lo arranca automaticas/motor.py.

🔒 Seguridad (aquí hay datos personales, y hay botones que abren Claude):
  · Escucha SOLO en 127.0.0.1: desde otra máquina (la wifi de la uni) no se puede ni ver.
  · Comprueba la cabecera Host: una web ajena no puede colarse con un truco de DNS.
  · Todo pide una clave que se inventa al arrancar, y solo se la da a un programa de la misma persona. A un navegador, no.
  · Los botones no mandan comandos: mandan el NOMBRE de una acción de una lista cerrada (acciones.py).
  · No cambia nada por su cuenta: solo lo que se pide en la app, y el calendario, siempre con un «Sí» (cambios.py).

Aquí solo está la puerta: quién puede preguntar y por dónde se entra. Qué se contesta a cada cosa, en rutas.py; los datos, que se rehacen
solos cada pocos minutos, en al_dia.py.
"""
import json
import os
import secrets
import subprocess
import sys
import threading
import time
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

import al_dia
import config
import entrada
import nucleo
import rutas

HOST = "127.0.0.1"
PUERTO = int(os.environ.get("URSA_PUERTO", "8765"))
TOKEN = secrets.token_urlsafe(24)
URSA = nucleo.URSA


def de_esta_persona(puerto):
    """¿Quien llama desde ese puerto es un programa de esta misma persona? En un Mac con varias sesiones abiertas, 127.0.0.1 es el mismo para
    todas, y otra podría pedir la clave (25 dic). lsof, sin permisos, solo ve los programas de quien lo lanza. Si no contesta, no."""
    try:
        r = subprocess.run(["/usr/sbin/lsof", "-nP", "-a", "-u", str(os.getuid()), "-iTCP@127.0.0.1:%d" % puerto, "-Fn"], capture_output=True, text=True, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        return False
    return any(l.startswith("n127.0.0.1:%d->" % puerto) for l in r.stdout.splitlines())


# ---------------------------------------------------------------------------- HTTP

class Panel(BaseHTTPRequestHandler):
    server_version = "UrsaOS"

    def log_message(self, formato, *args):  # sin ruido en la Terminal
        pass

    def _host_ok(self):
        return self.headers.get("Host", "") in ("127.0.0.1:%d" % PUERTO, "localhost:%d" % PUERTO)

    def _de_una_web(self):
        """Lo que pide una página lleva estas cabeceras, y no se las puede quitar. La app no las manda."""
        return bool(self.headers.get("Origin") or self.headers.get("Sec-Fetch-Site"))

    def _api_ok(self):
        return self._host_ok() and not self._de_una_web() and secrets.compare_digest(self.headers.get("X-Ursa-Token", "").encode(), TOKEN.encode())

    def _json(self, obj, codigo=200):
        if self.headers.get("X-Ursa-Cartero"):      # va para el iPhone, por iCloud
            obj = rutas.sin_mente(obj)
        cuerpo = json.dumps(obj, ensure_ascii=False).encode("utf-8")
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def _no(self, codigo=403):
        self._json({"error": "not allowed"}, codigo)

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/clave" and self._host_ok() and not self._de_una_web() and de_esta_persona(self.client_address[1]):
            return self._json({"clave": TOKEN})
        if not self._api_ok():
            return self._no()
        fn = rutas.LEER.get(u.path)
        return self._json(fn({k: v[0] for k, v in parse_qs(u.query).items()})) if fn else self._no(404)

    def do_POST(self):
        u = urlparse(self.path)
        if not self._api_ok():
            return self._no()
        if u.path == "/api/entrada":   # la carpetita: el cuerpo es el archivo tal cual y el nombre va en la dirección
            try:
                largo = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                largo = 0
            q = parse_qs(u.query)
            ok, info = entrada.guardar_en_entrada((q.get("nombre") or [""])[0], largo, self.rfile.read, (q.get("clase") or [None])[0])
            return self._json({"ok": ok, "info": info}, 200 if ok else 400)
        try:
            largo = min(int(self.headers.get("Content-Length", "0")), 20000)
            p = json.loads(self.rfile.read(largo) or b"{}")
            if not isinstance(p, dict):
                raise ValueError
        except ValueError:
            return self._json({"error": "odd request"}, 400)
        fn = rutas.HACER.get(u.path)
        if not fn:
            return self._no(404)
        # Lo que llega del iPhone abre Claude por detrás y con control remoto
        r = fn(dict(p, _lejos=bool(self.headers.get("X-Ursa-Cartero"))))
        return self._json(r, 200 if r["ok"] else 400)


class Servidor(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, *a, **k):
        self.en_curso, self._cuenta, self.reiniciar = 0, threading.Lock(), False
        super().__init__(*a, **k)

    def process_request_thread(self, request, client_address):
        with self._cuenta:
            self.en_curso += 1
        try:
            super().process_request_thread(request, client_address)
        finally:
            with self._cuenta:
                self.en_curso -= 1

    def quieto(self, tope):
        """Espera a que no quede nadie a medias (una pregunta a Claude tarda), como mucho `tope` segundos."""
        fin = time.time() + tope
        while self.en_curso and time.time() < fin:
            time.sleep(0.2)

    def handle_error(self, request, client_address):
        # Quien pregunta y se va a medias (al cerrar la app) no es un fallo: antes llenaba cache/servidor.log de trazas (20 dic)
        if isinstance(sys.exc_info()[1], (ConnectionResetError, BrokenPipeError, TimeoutError)):
            return
        super().handle_error(request, client_address)


# ---------------------------------------------------------------------------- código nuevo
# El panel carga su código al arrancar, así que un arreglo no valía hasta reiniciarlo a mano. Desde el 24 dic
# lo hace solo, como el bot: sale con 75 y el motor, que lo mantiene en marcha, lo arranca con lo nuevo.

def ficheros_cargados():
    """El código de UrsaOS que tiene cargado este proceso (servidor, datos, hecho, preguntas…)."""
    fs = [getattr(m, "__file__", None) for m in list(sys.modules.values())]
    return sorted({os.path.abspath(f) for f in fs if f and f.endswith(".py") and os.path.abspath(f).startswith(URSA + os.sep)} | {config.FICHERO})


def horas(ficheros):
    h = {}
    for f in ficheros:
        try:
            s = os.stat(f)
            h[f] = (s.st_mtime_ns, s.st_size)
        except OSError:
            h[f] = None
    return h


def arranca_bien():
    """¿El código que hay ahora en el disco carga entero? Con uno roto es mejor seguir con el viejo. → (sí o no, el fallo)."""
    try:
        r = subprocess.run([sys.executable, "-c", "import servidor"], cwd=os.path.dirname(os.path.abspath(__file__)),
                           stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as ex:
        return False, str(ex)[:150]
    return r.returncode == 0, (r.stderr.strip().splitlines() or [""])[-1][:150]


def vigilar_codigo(srv, cada=5):
    fs = ficheros_cargados()
    mia = vista = horas(fs)
    while True:
        time.sleep(cada)
        h = horas(fs)
        if h == mia or h != vista:      # igual, o aún cambiando: tiene que estar quieto dos miradas seguidas
            vista = h
            continue
        bien, fallo = arranca_bien()
        if not bien:
            print("%s there’s new code but it doesn’t start, I’m staying with the old one: %s" % (datetime.now().strftime("%Y-%m-%d %H:%M:%S"), fallo), flush=True)
            mia = h                     # se vuelve a mirar cuando cambie otra vez
            continue
        srv.quieto(150)
        print("%s there’s new code: starting again" % datetime.now().strftime("%Y-%m-%d %H:%M:%S"), flush=True)
        srv.reiniciar = True
        srv.shutdown()
        return


def main():
    # Primero el puerto y después los datos (20 dic): antes calculaba todo (hasta ~2 min) sin contestar. Quien pregunte entretanto espera al
    # primer cálculo.
    try:
        srv = Servidor((HOST, PUERTO), Panel)
    except OSError:
        print("Port %d is already in use: was the panel already open?" % PUERTO)
        return
    threading.Thread(target=al_dia.datos_de_fondo, daemon=True).start()
    if os.environ.get("URSA_MOTOR"):      # abierto a mano no hay quien lo vuelva a arrancar
        threading.Thread(target=vigilar_codigo, args=(srv,), daemon=True).start()
    print("UrsaOS · the panel, at http://127.0.0.1:%d  (Ctrl+C to stop it)" % PUERTO)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    if srv.reiniciar:
        srv.quieto(10)          # quien entrara justo al cerrar
        srv.server_close()
        sys.exit(75)            # «otra vez»: lo entiende el motor (motor.py)


if __name__ == "__main__":
    main()
