# -*- coding: utf-8 -*-
"""
Pruebas de «Tu cuatri» (24 dic 2026). Con transcripciones de mentira, en una carpeta temporal.
"""
import json
import os
import shutil
import sys
import tempfile
import unittest
from datetime import date, datetime, timezone
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
os.environ["URSA_NO_LANZAR"] = "1"

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import cuatri     # noqa: E402
import sesiones   # noqa: E402

HOY = date(2026, 12, 24)
UNI, MENTE, URSA = "/dev/universidad", "/dev/personal/mente", "/dev/proyectos/ursa-os"


class Cuatri(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        os.makedirs(self.d + "/p/x")
        for m, k, v in ((sesiones, "PROYECTOS", self.d + "/p"), (sesiones, "DEV", "/dev"), (cuatri, "CACHE", self.d + "/cuatri.json"), (sesiones, "INDICE", self.d + "/indice.json")):
            p = mock.patch.object(m, k, v)
            p.start()
            self.addCleanup(p.stop)
        self.n = 0
        # Septiembre, fuera del índice de 8 días; el 22 y hoy, dentro
        self.escribe([("2026-09-08T08:00", UNI), ("2026-09-08T08:15", UNI), ("2026-09-08T08:30", UNI), ("2026-09-09T09:00", UNI), ("2026-09-09T20:00", MENTE),
                      ("2026-12-22T10:50", UNI), ("2026-12-22T11:05", UNI), ("2026-12-22T11:10", URSA), ("2026-12-24T09:00", UNI), ("2026-08-01T09:00", UNI)])
        self.asig = [{"carpeta": "a", "nombre": "A", "clases": 2, "con_apuntes": 1, "vocabulario": 30, "clases_detalle": [{"fecha": "2026-09-09"}, {"fecha": "2026-09-08"}]},
                     {"carpeta": "b", "nombre": "B", "clases": 3, "con_apuntes": 3, "vocabulario": 12, "clases_detalle": []}]

    def escribe(self, mensajes):
        with open(self.d + "/p/x/s.jsonl", "a", encoding="utf-8") as f:
            for hora, donde in mensajes:       # la hora, la de quien pasa la prueba
                self.n += 1
                t = datetime.strptime(hora, "%Y-%m-%dT%H:%M").astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M")
                f.write(json.dumps({"type": "user", "uuid": "u%d" % self.n, "timestamp": t + ":00.000Z", "cwd": donde, "origin": {"kind": "human"},
                                    "message": {"content": "x"}}) + "\n")

    def todo(self, hoy=HOY):
        with mock.patch.object(cuatri, "proyectos", lambda desde: []), mock.patch.object(sesiones, "actualizar", lambda h=None: self.indice(hoy)):
            return cuatri.todo(self.asig, hoy)

    def indice(self, hoy, real=sesiones.actualizar):
        return real(hoy)

    def test_cuenta_desde_la_primera_clase(self):
        c = self.todo()
        self.assertEqual((c["desde"], c["hasta"]), ("2026-09-08", "2026-12-24"))
        self.assertEqual(c["dias"], {"2026-09-08": 30, "2026-09-09": 5, "2026-12-22": 15, "2026-12-24": 5})
        self.assertEqual((c["min"], c["racha"], c["mejor"]), (55, 2, {"dia": "2026-09-08", "min": 30}))
        self.assertEqual((c["clases"], c["apuntes"], c["palabras"]), (5, 4, 42))

    def test_las_horas_se_parten_bien(self):
        h = self.todo()["horas"]
        self.assertEqual((sum(h), h[8], h[10], h[11], h[9]), (55, 30, 10, 5, 10))

    def test_mente_no_se_cuenta(self):
        self.assertNotIn("mente", json.dumps(self.todo()))
        with open(self.d + "/cuatri.json", encoding="utf-8") as f:
            self.assertEqual(json.load(f)["dias"]["2026-09-09"][:2], [5, 5])       # ni en el total del día

    def test_la_segunda_vez_no_lo_lee_todo(self):
        a = self.todo()
        with mock.patch.object(cuatri, "_de_todo", side_effect=AssertionError("no tenía que leerlo todo")):
            self.assertEqual(self.todo()["dias"], a["dias"])
            self.escribe([("2026-12-24T09:15", UNI), ("2026-12-25T12:00", UNI)])
            b = self.todo(date(2026, 12, 25))
        self.assertEqual((b["dias"]["2026-12-24"], b["dias"]["2026-12-25"], b["dias"]["2026-09-08"]), (15, 5, 30))

    def test_tras_dos_semanas_sin_abrirlo_vuelve_a_leer(self):
        self.todo()
        self.escribe([("2026-12-26T09:00", UNI)])
        self.assertEqual(self.todo(date(2027, 1, 10))["dias"]["2026-12-26"], 5)

    def test_sin_clases_o_con_la_cache_rota(self):
        with mock.patch.object(self, "asig", []):
            self.assertEqual(self.todo(), {})
        with open(self.d + "/cuatri.json", "w") as f:
            f.write("[]")
        self.assertEqual(self.todo()["min"], 55)

    def test_racha(self):
        self.assertEqual([cuatri.racha(x) for x in ([], ["2026-12-30"], ["2026-12-31", "2026-12-30", "2027-01-01", "2027-01-05"])], [0, 1, 3])


if __name__ == "__main__":
    unittest.main()
