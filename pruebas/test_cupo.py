# test_cupo.py — cuánto queda de Claude (26 dic): se lee bien, se dice claro, no se pregunta de más y nunca gasta.
import json
import os
import stat
import sys
import tempfile
import time
import unittest
from datetime import datetime, timedelta

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import cupo     # noqa: E402

T = datetime(2027, 5, 12, 16, 20)
DICE = """You are currently using your subscription to power your Claude Code usage

Current session: %s
Current week (all models): %s
Current week (Opus): 80%% used · resets May 16 at 11pm (Europe/Madrid)

What's contributing to your limits usage?
  100%% of your usage was at >150k context
"""


def dice(ahora="47% used · resets May 12 at 7:20pm (Europe/Madrid)", semana="32% used · resets May 16 at 11pm (Europe/Madrid)"):
    return DICE % (ahora, semana)


def guardado(ahora=None, semana=None, cuando="2027-05-12 16:18"):
    d = {"cuando": cuando}
    for k, x in (("ahora", ahora), ("semana", semana)):
        if x:
            d[k] = {"usado": x[0], "vuelve": x[1]}
    return d


class Leer(unittest.TestCase):
    def test_lo_que_dice_claude_code(self):
        self.assertEqual(cupo.leer(dice(), T), {"ahora": {"usado": 47, "vuelve": "2027-05-12 19:20"}, "semana": {"usado": 32, "vuelve": "2027-05-16 23:00"}})

    def test_las_fechas(self):
        for s, sale in (("7:20pm", "2027-05-12 19:20"), ("3am", "2027-05-13 03:00"), ("12am", "2027-05-13 00:00"), ("May 13 at 12:05pm", "2027-05-13 12:05"),
                        ("Jan 2 at 1am", "2028-01-02 01:00"), ("Jan 2, 2028 at 1am", "2028-01-02 01:00"), ("May 12, 7:20pm", "2027-05-12 19:20"), ("Feb 31 at 1am", None), ("pronto", None)):
            d = cupo._fecha(s, T)
            self.assertEqual(d and d.strftime("%Y-%m-%d %H:%M"), sale, s)

    def test_lo_que_no_vale(self):
        for s in ("", None, "You are using an API key", "Current session: mucho", dice("47% used", "32% used")):
            self.assertEqual(cupo.leer(s, T), {}, s)
        self.assertEqual(cupo.leer(dice("0% used"), T)["ahora"], {"usado": 0, "vuelve": ""})      # sin empezar, no dice cuándo


class Decir(unittest.TestCase):
    def di(self, *a, t=T, **k):
        c = cupo.cuenta(guardado(*a, **k), t)
        return c["titulo"], c["detalle"]

    def test_normal(self):
        self.assertEqual(self.di((20, "2027-05-12 19:20"), (32, "2027-05-16 23:00")),
                         ("Te queda el 80 % de Claude", "Se renueva a las 19:20. De la semana, el 68 %, hasta el domingo a las 23:00."))
        self.assertEqual(self.di((20, "2027-05-13 01:05"))[1], "Se renueva mañana a la 1:05.")
        self.assertEqual(self.di((20, "2027-05-12 19:20"), (32, "2027-05-12 23:00"))[1], "Se renueva a las 19:20. De la semana, el 68 %, hasta las 23:00.")

    def test_deprisa(self):
        # Dos horas de cinco y ya un 60 %: se acaba a las 17:40
        titulo, detalle = self.di((60, "2027-05-12 19:20"))
        self.assertEqual((titulo, detalle), ("Te queda el 40 % de Claude", "A este ritmo se acaba a las 17:40, y vuelve a las 19:20."))
        self.assertIn("A este paso no llega: se acabaría el viernes", self.di((5, "2027-05-12 19:20"), (60, "2027-05-16 23:00"))[1])

    def test_acabado_y_renovado(self):
        self.assertEqual(self.di((100, "2027-05-12 19:20"), (60, "2027-05-13 23:00")), ("Claude se ha acabado por ahora", "Vuelve a las 19:20."))
        self.assertEqual(self.di((40, "2027-05-12 19:20"), (100, "2027-05-13 23:00")), ("Claude se ha acabado por esta semana", "Vuelve mañana a las 23:00."))
        self.assertEqual(self.di((100, "2027-05-12 16:19"), (30, "2027-05-13 23:00")), ("Te queda el 100 % de Claude", "De la semana, el 70 %, hasta mañana a las 23:00."))

    def test_poco(self):
        for a, s, poco in ((20, 30, False), (86, 30, True), (20, 90, True)):
            self.assertEqual(cupo.cuenta(guardado((a, "2027-05-12 16:50"), (s, "2027-05-13 02:00")), T)["poco"], poco, (a, s))

    def test_sin_datos_no_dice_nada(self):
        for d in ({}, {"cuando": "2027-05-12 16:18"}, {"ahora": 3}, {"no": True, "cuando": "x"}):
            self.assertEqual(cupo.cuenta(d, T), {"hay": False})


class Preguntar(unittest.TestCase):
    """Con un Claude Code de mentira, que apunta cómo lo llaman."""
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.d, antes = d.name, (cupo.FICHERO, os.environ.get("URSA_CLAUDE"))
        cupo.FICHERO, cupo._ultimo[0] = os.path.join(d.name, "estado", "cupo.json"), None
        os.environ["URSA_CLAUDE"] = os.path.join(d.name, "claude")
        self.pon({"num_turns": 0, "is_error": False, "result": dice()})

        def deja():
            cupo.FICHERO, cupo._ultimo[0] = antes[0], None
            os.environ.pop("URSA_CLAUDE", None) if antes[1] is None else os.environ.__setitem__("URSA_CLAUDE", antes[1])
        self.addCleanup(deja)

    def pon(self, sale):
        with open(os.path.join(self.d, "sale.json"), "w", encoding="utf-8") as f:
            f.write(sale if isinstance(sale, str) else json.dumps(sale))
        with open(os.environ["URSA_CLAUDE"], "w", encoding="utf-8") as f:
            f.write('#!/bin/sh\necho "$@" >> "%s/llamadas"\ncat "%s/sale.json"\n' % (self.d, self.d))
        os.chmod(os.environ["URSA_CLAUDE"], stat.S_IRWXU)

    def llamadas(self):
        try:
            with open(os.path.join(self.d, "llamadas"), encoding="utf-8") as f:
                return f.read().splitlines()
        except OSError:
            return []

    def test_pregunta_una_vez_y_sin_herramientas(self):
        c = cupo.mira(T, esperar=True)
        self.assertEqual((c["hay"], c["titulo"], c["mirando"]), (True, "Te queda el 53 % de Claude", False))
        cupo.mira(T + timedelta(minutes=9), esperar=True)
        self.assertEqual(len(self.llamadas()), 1)
        self.assertTrue(self.llamadas()[0].startswith("-p /usage --tools  --strict-mcp-config --setting-sources  --no-session-persistence --permission-mode manual"))
        cupo._ultimo[0] = None
        cupo.mira(T + timedelta(minutes=11), esperar=True)
        self.assertEqual(len(self.llamadas()), 2)

    def test_no_hace_esperar(self):
        with open(os.environ["URSA_CLAUDE"], "a", encoding="utf-8") as f:
            f.write("sleep 0.4\n")
        antes = time.monotonic()
        c = cupo.mira(T)
        self.assertLess(time.monotonic() - antes, 0.2)
        self.assertEqual((c["hay"], c["mirando"]), (False, True))
        self.assertTrue(cupo.mira(T)["mirando"])                    # otra vez mientras tanto: no lanza dos
        for _ in range(60):
            if not cupo.mira(T)["mirando"]:
                break
            time.sleep(0.05)
        self.assertEqual((cupo.mira(T)["hay"], len(self.llamadas())), (True, 1))

    def test_si_falla_se_queda_lo_de_antes(self):
        cupo.mira(T, esperar=True)
        for mal in ("no es json", {"is_error": True, "result": "x"}, {"num_turns": 0, "result": None}, [], "3"):
            self.pon(mal)
            cupo._ultimo[0] = None
            c = cupo.mira(T + timedelta(minutes=30), esperar=True)
            self.assertEqual((c["hay"], c["cuando"]), (True, "2027-05-12 16:20"), mal)
        n = len(self.llamadas())
        cupo.mira(T + timedelta(minutes=31), esperar=True)          # recién fallado: espera
        self.assertEqual(len(self.llamadas()), n)

    def test_si_un_claude_viejo_se_lo_pasa_al_modelo_no_se_repite(self):
        self.pon({"num_turns": 1, "is_error": False, "result": "No sé qué es /usage"})
        self.assertFalse(cupo.mira(T, esperar=True)["hay"])
        cupo._ultimo[0] = None
        cupo.mira(T + timedelta(days=3), esperar=True)
        self.assertEqual(len(self.llamadas()), 1)

    def test_sin_claude(self):
        os.remove(os.environ["URSA_CLAUDE"])
        self.assertEqual(cupo.mira(T, esperar=True), {"hay": False, "mirando": False})
        self.assertIn("no me dice", cupo.frase(T))

    def test_la_frase(self):
        self.assertEqual(cupo.frase(T), "Te queda el 53 % de Claude. A este ritmo se acaba a las 18:35, y vuelve a las 19:20. De la semana, el 68 %, hasta el domingo a las 23:00.")


if __name__ == "__main__":
    unittest.main()
