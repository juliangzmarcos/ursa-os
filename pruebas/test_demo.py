# -*- coding: utf-8 -*-
"""
test_demo.py — que la demostración y el ensayo no dejen nada en el Mac, y que nunca se lleven lo de la app de verdad (25 dic 2026).

  python3 pruebas/test_demo.py
"""
import contextlib
import io
import json
import os
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import demo  # noqa: E402


class Recoger(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.casa = t.name

    def deja(self, quien):
        """Lo que macOS guarda de una app con ese nombre."""
        l = [os.path.join(self.casa, x % quien) for x in ("Caches/%s/bosque/1.jpg", "HTTPStorages/%s/a.sqlite", "Saved Application State/%s.savedState/w", "Preferences/%s.plist")]
        for r in l:
            os.makedirs(os.path.dirname(r), exist_ok=True)
            open(r, "w").close()
        return l

    def quedan(self):
        return sorted(f for _, _, fs in os.walk(self.casa) for f in fs)

    def test_una_copia_no_deja_nada(self):
        for quien in ("local.ursaos.prueba-en-ninguna-parte", "local.ursaos.prueba-del-test"):
            self.deja(quien)
            self.assertTrue(demo.recoge(quien, self.casa))
        self.assertEqual(self.quedan(), [])

    def test_lo_de_la_app_de_verdad_no_se_toca(self):
        suyos = self.deja("local.ursaos.app") + self.deja("com.apple.Notes")
        for quien in ("local.ursaos.app", "com.apple.Notes", "local.ursaos.prueba/../local.ursaos.app", "local.ursaos.", "", None, "*"):
            self.assertFalse(demo.recoge(quien, self.casa), quien)
        self.assertTrue(all(os.path.exists(r) for r in suyos))


class Ensayo(unittest.TestCase):
    """Instalarlo entero en un Mac recién estrenado, contestando a la página como lo haría el navegador."""

    tengo = False       # ¿empieza de cero, o con la carpeta que ya tenía?

    def contesta(self, url):
        with urllib.request.urlopen(url, timeout=10) as r:
            clave = re.search(r"CLAVE = '([\w-]{32})'", r.read().decode()).group(1)

        def pide(que, d=None):
            with urllib.request.urlopen(urllib.request.Request(url + "api/" + que, json.dumps(d or {}).encode(), {"X-Clave": clave}), timeout=60) as r:
                return json.load(r)
        dice = pide("requisitos")
        self.falta = [x["id"] for x in dice["lista"] if x["hace_falta"] and not x["bien"]]
        self.antes = (dice["ya"], dice["otro"], pide("carpeta", {"raiz": "~/dev"})["existe"])
        self.calendarios = [(x["nombre"], x["tipo"]) for x in pide("calendarios")["lista"]]
        d = {"nombre": "Leo", "raiz": "~/dev", "perfiles": ["estudiante"], "areas": [{"nombre": "organizador"}, {"nombre": "universidad", "carpeta": "universidad"}], "estudios": "universidad",
             "asignaturas": ["Botánica"], "calendarios": {"Clases": "clase"}, "cambiar": [], "app": True}
        if self.tengo:
            self.lista = pide("donde")["lista"]
            suya = pide("carpeta", {"raiz": self.lista[0]["ruta"]})
            d.update(raiz=suya["raiz"], areas=[a for a in suya["areas"] if a["si"]] + [{"nombre": "organizador"}], estudios="Universidad")
        self.assertTrue(pide("plan", d)["pasos"])
        self.assertTrue(pide("hacer", d)["ok"])
        self.assertTrue(pide("mundo", {"nombre": "Papel"})["ok"])

        def espera():
            while not (self.fin or {}).get("fin"):
                self.fin = pide("marcha")
                time.sleep(0.05)
        self.fin = None
        threading.Thread(target=espera, daemon=True).start()

    def test_de_principio_a_fin(self):
        visto = {}

        def mira(carpeta, puerto):
            with open(os.path.join(carpeta, "panel", "cache", "estado.json"), encoding="utf-8") as f:
                d = json.load(f)
            suya = os.path.join(carpeta, "casa", "Mis cosas" if self.tengo else "dev")
            visto.update(carpeta=carpeta, mal={k: v["error"] for k, v in d.items() if isinstance(v, dict) and v.get("error")}, nombre=d["persona"]["nombre"], casa=sorted(os.listdir(suya)), asig=[a["nombre"] for a in d["asignaturas"]])
            return 0
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(demo.ensayar(self.contesta, mira), 0)
        self.assertEqual((self.falta, self.antes), ([], (False, "", False)))                      # un Mac nuevo, al que no le falta nada
        self.assertEqual(self.calendarios, [("Personal", "personal"), ("Clases", "clase"), ("Trabajo", "personal")])
        self.assertEqual((self.fin["fin"]["bien"], self.fin["fin"]["avisos"]), (True, []))
        self.assertEqual((visto["mal"], visto["nombre"]), ({}, "Leo"))
        self.assertIn("Universidad" if self.tengo else "universidad", visto["casa"])
        self.assertEqual(visto["asig"], ["Botánica"])
        self.assertFalse(os.path.exists(visto["carpeta"]))                                        # y no queda nada


class ConLoSuyo(Ensayo):
    """Lo mismo, con una carpeta que ya tenía y que lleva un espacio en el nombre: se elige de la lista y no se pierde nada."""
    tengo = True

    def test_de_principio_a_fin(self):
        super().test_de_principio_a_fin()
        self.assertEqual([(x["nombre"], x["parece"]) for x in self.lista], [("Mis cosas", True), ("Música vieja", False)])


class SeCorta(unittest.TestCase):
    def test_cerrar_la_terminal_a_medias_recoge(self):
        with tempfile.TemporaryDirectory() as t:
            vieja = os.path.join(t, "ursaos-demo-vieja")
            os.makedirs(vieja)
            open(os.path.join(vieja, demo.SENAL), "w").close()
            os.utime(os.path.join(vieja, demo.SENAL), (0, 0))
            p = subprocess.Popen([sys.executable, "-c", "import sys, runpy, subprocess; sys.path.insert(0, %r); import demo; demo.la_app = lambda *a: ''; de = subprocess.run\n"
                                  "subprocess.run = lambda c, **k: None if 'open' in c[0] else de(c, **k)\n"
                                  "import signal; [signal.signal(s, lambda *_: sys.exit(1)) for s in (signal.SIGTERM, signal.SIGHUP)]; sys.exit(demo.ensayar())" % os.path.dirname(os.path.abspath(demo.__file__))],
                                 env=dict(os.environ, TMPDIR=t), stdout=subprocess.PIPE, text=True)
            with p.stdout:
                self.assertTrue(any("Contesta en la página" in l for l in p.stdout))
                self.assertEqual([x for x in os.listdir(t) if x == "ursaos-demo-vieja"], [])       # la de otro día, fuera
                self.assertEqual(len([x for x in os.listdir(t) if x.startswith("ursaos-demo-")]), 1)
                p.send_signal(signal.SIGHUP)
                self.assertEqual(p.wait(20), 1)
            self.assertEqual([x for x in os.listdir(t) if x.startswith("ursaos-demo-")], [])


if __name__ == "__main__":
    unittest.main()
