# -*- coding: utf-8 -*-
"""
Pruebas de los simulacros preparados (25 dic 2026): cuál es, cuánto dura, y que nunca se confunde el enunciado con las soluciones. Con planes de mentira.
"""
import os
import shutil
import sys
import tempfile
import unittest
from datetime import date
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import camino       # noqa: E402
import config       # noqa: E402
import nucleo   # noqa: E402
import simulacros   # noqa: E402

HOY = date(2026, 12, 25)
TABLA = """# Plan
**Examen:** 2027-01-15

| Día | Hora | Bloque | Tiempo | ✓ |
|---|---|---|---|---|
| **Sáb 9 ene** | — | **1** · repaso | 1 h | |
| **Dom 10** | 17:00 | **Simulacro** y su corrección | 3 h 30 | |
| **Vie 15 ene** | **16:00** | 📝 **Examen** | | |

"""


class Simulacros(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        for p in (mock.patch.object(nucleo, "CUATRI", self.dir), mock.patch.object(camino, "ESTADO", os.path.join(self.dir, "estado")), mock.patch.object(config, "RAIZ", self.dir)):
            p.start()
            self.addCleanup(p.stop)

    def pon(self, ruta, texto=""):
        r = os.path.join(self.dir, "algebra-lineal", ruta)
        os.makedirs(os.path.dirname(r), exist_ok=True)
        with open(r, "w", encoding="utf-8") as f:
            f.write(texto)

    def uno(self, apartado):
        self.pon("plan-final.md", TABLA + apartado)
        c = camino.todo([{"asignatura": "algebra-lineal", "dias": 21, "fecha": "2027-01-15", "cuando": ""}], HOY)
        return (c["simulacros"] or [None])[0]

    def test_el_del_plan(self):
        d = "examenes/2026-12-21-simulacro-final/"
        for f in ("enunciado.pdf", "soluciones.pdf", "fuente/x.tex"):
            self.pon(d + f)
        self.pon(d + "LEEME.md", "| `enunciado.pdf` | 5 ejercicios, 10 puntos |\n\n3. **Reparto del tiempo:** P1 20 min · P2 35 · repasar 15. Lo que no salga, se\n   deja para luego.\n")
        s = self.uno("## Simulacro y chuleta\n\n- **Simulacro, dom 10 ene, 2 h 30 y 1 h de corrección:** [preparado](%sLEEME.md).\n\n## La víspera\n\n2 h\n" % d)
        self.assertEqual((s["min"], s["sobre"], s["fecha"], s["hora"], s["hecho"], s["apuntes"]), (150, 10, "2027-01-10", "17:00", False, False))
        self.assertEqual(s["ritmo"], [["P1", 20], ["P2", 35], ["repasar", 15]])
        self.assertTrue(s["enunciado"].endswith("simulacro-final/enunciado.pdf") and not os.path.isabs(s["enunciado"]))
        self.assertTrue(s["soluciones"].endswith("simulacro-final/soluciones.pdf"))

    def test_un_final_de_otro_ano(self):
        self.pon("examenes/finales/2024-enero/enero-a.pdf")
        self.pon("examenes/finales/2024-enero/codigo/x.py")
        s = self.uno("## Simulacro\n\n- **Es el final de [enero](examenes/finales/2024-enero/)**, entero: 2 h 15, a mano y con los apuntes impresos.\n")
        self.assertEqual((s["min"], s["apuntes"], s["soluciones"], s["ritmo"]), (135, True, "", []))
        self.assertTrue(s["enunciado"].endswith("enero-a.pdf"))

    def test_sin_enlace_vale_la_carpeta(self):
        self.pon("examenes/2026-12-01-simulacro-final/enunciado.md")
        self.pon("examenes/2026-12-20-simulacro-final/enunciado.pdf")
        self.pon("examenes/2026-12-22-simulacro-test-1/enunciado.pdf")
        s = self.uno("")
        self.assertIn("2026-12-20", s["enunciado"])
        self.assertEqual(s["min"], 120)

    def test_nunca_las_soluciones_por_el_enunciado(self):
        self.pon("examenes/2026-12-20-simulacro-final/soluciones.pdf")
        self.assertIsNone(self.uno(""))
        self.pon("examenes/2026-12-20-simulacro-final/examen-resuelto.pdf")
        self.assertIsNone(self.uno(""))
        self.pon("examenes/2026-12-20-simulacro-final/a.pdf")
        self.pon("examenes/2026-12-20-simulacro-final/b.pdf")
        self.assertIsNone(self.uno(""))      # dos sin nombre claro: no se elige

    def test_no_sale_de_su_carpeta(self):
        os.makedirs(os.path.join(self.dir, "otra", "x"))
        open(os.path.join(self.dir, "otra", "x", "enunciado.pdf"), "w").close()
        self.assertIsNone(self.uno("## Simulacro\n\n[x](examenes/../../otra/x/)\n"))

    def test_sin_nada(self):
        self.assertIsNone(self.uno("## Simulacro\n\n- 3 h, sin preparar.\n"))

    def test_marcarlo(self):
        self.pon("examenes/2026-12-20-simulacro-final/enunciado.pdf")
        self.uno("")
        self.assertTrue(camino.marcar("algebra-lineal", "algebra-lineal-2027-01-10", True, HOY)[0])
        c = camino.todo([{"asignatura": "algebra-lineal", "dias": 21, "fecha": "2027-01-15", "cuando": ""}], HOY)
        self.assertTrue(c["simulacros"][0]["hecho"])
        d = {"camino": c}
        camino.poner(d, "algebra-lineal-2027-01-10", False)
        self.assertFalse(d["camino"]["simulacros"][0]["hecho"])

    def test_duraciones(self):
        for t, m in (("3 h y 1 h 30 de corrección", 180), ("1 h y 30 min", 60), ("entero: 2 h 30, a boli", 150), ("90 min", 90), ("sáb 9 ene", 0), ("", 0)):
            self.assertEqual(simulacros.duracion(t), m, t)


if __name__ == "__main__":
    unittest.main()
