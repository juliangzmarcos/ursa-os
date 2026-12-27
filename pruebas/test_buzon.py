# test_buzon.py — las ideas y los fallos (24 dic): se guardan enteros, no rompen la lista y a GitHub no va nada suyo.
import os
import sys
import tempfile
import unittest
from datetime import datetime
from urllib.parse import parse_qs, urlparse

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
os.environ.setdefault("URSA_CONFIG", os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import buzon    # noqa: E402
import config   # noqa: E402

T = datetime(2026, 12, 24, 19, 40)


class Buzon(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        antes, repo = buzon.FICHERO, config.C["repositorio"]
        self.addCleanup(lambda: (setattr(buzon, "FICHERO", antes), config.C.__setitem__("repositorio", repo)))
        buzon.FICHERO, config.C["repositorio"] = os.path.join(d.name, "estado", "buzon.md"), ""

    def test_guarda_y_lee(self):
        self.assertEqual(buzon.pendientes(), [])
        self.assertEqual(buzon.guardar("idea", "  Que el resumen salga antes  ", "1.3", T), (True, "Guardado en el buzón", ""))
        buzon.guardar("fallo", "Se cierra\n- [ ] al abrir\n\n\ntarde\x00", "", T)
        self.assertEqual(buzon.pendientes(), ["2026-12-24 19:40 · 💡 idea · Que el resumen salga antes (app 1.3)", "2026-12-24 19:40 · 🐞 fallo · Se cierra"])
        with open(buzon.FICHERO, encoding="utf-8") as f:
            t = f.read()
        self.assertEqual((t.count("# Buzón"), t.count("\n- [ ] "), "\x00" in t, "tarde" in t), (1, 2, False, True))

    def test_lo_que_no_vale(self):
        for tipo, texto in (("idea", " a "), ("idea", None), ("../x", "hola que tal")):
            self.assertFalse(buzon.guardar(tipo, texto)[0])
        self.assertFalse(os.path.exists(buzon.FICHERO))
        self.assertTrue(buzon.guardar("idea", "x" * 9000)[0])
        self.assertLess(os.path.getsize(buzon.FICHERO), 3300)

    def test_el_enlace_no_lleva_nada_suyo(self):
        config.C["repositorio"] = "https://github.com/ada/ursa-os/"
        _, _, u = buzon.guardar("fallo", "Error en /Users/ada.lovelace/dev/x.py: & falla\notra línea", "1.3")
        p = urlparse(u)
        q = parse_qs(p.query)
        self.assertEqual((p.scheme, p.netloc, p.path), ("https", "github.com", "/ada/ursa-os/issues/new"))
        self.assertEqual((q["title"], q["labels"]), (["Fallo: Error en ~/dev/x.py: & falla"], ["bug"]))
        self.assertNotIn("lovelace", u)


if __name__ == "__main__":
    unittest.main()
