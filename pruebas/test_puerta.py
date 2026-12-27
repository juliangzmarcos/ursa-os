# test_puerta.py — quién entra al panel (25 dic): la clave, solo para los programas de esta persona, y sin ella, nada.
import base64
import http.client
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "panel"), os.path.join(RAIZ, "automaticas")]
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import rutas   # noqa: E402
import servidor   # noqa: E402


class Puerta(unittest.TestCase):
    def setUp(self):
        self.srv = servidor.Servidor(("127.0.0.1", 0), servidor.Panel)
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.addCleanup(self.srv.server_close)
        self.addCleanup(self.srv.shutdown)
        p = mock.patch.object(servidor, "PUERTO", self.srv.server_port)
        p.start()
        self.addCleanup(p.stop)

    def pide(self, ruta, host="", **cabeceras):
        c = http.client.HTTPConnection("127.0.0.1", self.srv.server_port, timeout=10)
        self.addCleanup(c.close)
        c.request("GET", ruta, headers=dict({"Host": host or "127.0.0.1:%d" % self.srv.server_port}, **{k.replace("_", "-"): v for k, v in cabeceras.items()}))
        r = c.getresponse()
        return r.status, r.read().decode("utf-8")

    def test_la_clave_para_un_programa_mio(self):
        codigo, cuerpo = self.pide("/clave")
        self.assertEqual((codigo, json.loads(cuerpo)), (200, {"clave": servidor.TOKEN}))

    def test_la_clave_para_nadie_mas(self):
        self.assertEqual(self.pide("/clave", host="una-web.example")[0], 403, "ni con otro nombre")
        self.assertEqual(self.pide("/clave", Sec_Fetch_Site="none")[0], 403, "ni desde un navegador")
        self.assertEqual(self.pide("/clave", Origin="http://127.0.0.1:%d" % self.srv.server_port)[0], 403, "ni desde una página de este Mac")
        with mock.patch.object(servidor.subprocess, "run", lambda *a, **k: subprocess.CompletedProcess(a, 1, "", "")):
            self.assertEqual(self.pide("/clave")[0], 403, "ni desde la sesión de otra persona")
        with mock.patch.object(servidor.subprocess, "run", mock.Mock(side_effect=OSError)):
            self.assertEqual(self.pide("/clave")[0], 403, "y si no se puede saber, tampoco")

    def test_sin_clave_no_hay_nada(self):
        for ruta in ("/", "/index.html", "/api/app", "/api/inventada"):
            self.assertEqual(self.pide(ruta)[0], 403, ruta)
        self.assertEqual(self.pide("/api/app", X_Ursa_Token="otra")[0], 403)
        self.assertEqual(self.pide("/api/app", X_Ursa_Token="ñ")[0], 403)

    def test_con_la_clave_y_desde_una_pagina_tampoco(self):
        de_la_app = {"X_Ursa_Token": servidor.TOKEN}
        with mock.patch.dict(rutas.LEER, {"/api/cupo": lambda q: {"q": q}}):
            self.assertEqual(self.pide("/api/cupo?a=1", **de_la_app), (200, '{"q": {"a": "1"}}'))
            for mas in ({"Origin": "http://127.0.0.1:%d" % self.srv.server_port}, {"Origin": "https://una-web.example"}, {"Sec_Fetch_Site": "same-origin"}, {"host": "una-web.example"}):
                self.assertEqual(self.pide("/api/cupo", **de_la_app, **mas)[0], 403, mas)
        self.assertEqual((self.pide("/", **de_la_app)[0], self.pide("/api/inventada", **de_la_app)[0]), (404, 404))

    def test_las_fotos_del_carrete_y_nada_mas(self):
        """Para los widgets y el iPhone: la pequeña, por su nombre. Con otro nombre no se sale de la carpeta."""
        with tempfile.TemporaryDirectory() as d, mock.patch.object(rutas.cambios, "ESTADO", d):
            os.makedirs(os.path.join(d, "carrete"))
            for n in ("0123456789abcdef-chica.jpg", "0123456789abcdef.jpg"):
                with open(os.path.join(d, "carrete", n), "wb") as f:
                    f.write(n.encode())
            pide = lambda i: json.loads(self.pide("/api/carrete?id=" + i, X_Ursa_Token=servidor.TOKEN)[1])      # noqa: E731
            r = pide("0123456789abcdef")
            self.assertEqual((r["ok"], base64.b64decode(r["jpg"])), (True, b"0123456789abcdef-chica.jpg"))
            for i in ("", "fedcba9876543210", "..%2F..%2Fursaos", "0123456789abcdef%2F..", "0123456789ABCDEF", "0123456789abcdef%00"):
                self.assertEqual(pide(i), {"ok": False}, i)

    def test_el_cupo_contesta_al_momento(self):
        with mock.patch.object(rutas.cupo, "mira", lambda t: {"hay": False, "mirando": True}):
            self.assertEqual(json.loads(self.pide("/api/cupo", X_Ursa_Token=servidor.TOKEN)[1]), {"hay": False, "mirando": True})
        self.assertEqual(self.pide("/api/cupo")[0], 403)


if __name__ == "__main__":
    unittest.main()
