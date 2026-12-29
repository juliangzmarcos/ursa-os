# -*- coding: utf-8 -*-
"""
Pruebas del camino a los finales y de la oficina (24 dic 2026). Con planes y sesiones de mentira.
"""
import os
import shutil
import sys
import tempfile
import unittest
from datetime import date, datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import cambios    # noqa: E402
import camino     # noqa: E402
import nucleo   # noqa: E402
import sesiones   # noqa: E402

HOY = date(2026, 12, 24)
PLAN = """# Plan
**Examen:** 2027-01-21

| Día | Hora | Bloque | Tiempo | ✓ |
|---|---|---|---|---|
| **Vie 25 dic** | 11:30 | **1** · el `while` | 1 h 15 | |
| **Mar 5 ene** (fiesta) | — | **3** · una *función* | 2 h 30 | |
| **Sáb 16** | — | **4** · *función* con lista · **5** · `__str__` | 3 h | |
| **Mié 20** | — | **10** · ficheros (1 h 30) · **víspera** (1 h 30) | 3 h | |
| **Jue 21 ene** | **16:00** | 📝 **Examen** | | |
| | | **Total** | **9 h 45** | |

| # | Bloque | Tipo | Tiempo |
|---|---|---|---|
| **1** | El `while` desde cero | base | 1 h 15 |
| **4** | La *función* que recibe una lista | A | 2 h |
| **5** | `__str__`, de un objeto | B | 1 h |
| **10** | Leer un fichero | E | 1 h 30 |
"""


class Camino(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        os.makedirs(os.path.join(self.dir, "programacion"))
        self.ruta = os.path.join(self.dir, "programacion", "plan-final.md")
        self.escribe(PLAN)
        for p in (mock.patch.object(nucleo, "CUATRI", self.dir), mock.patch.object(camino, "ESTADO", os.path.join(self.dir, "estado"))):
            p.start()
            self.addCleanup(p.stop)

    def escribe(self, s):
        with open(self.ruta, "w", encoding="utf-8") as f:
            f.write(s)

    def plan(self):
        with open(self.ruta, encoding="utf-8") as f:
            return f.read()

    def todo(self, evs=()):
        return camino.todo([{"asignatura": "programacion", "dias": 28, "fecha": "2027-01-21", "cuando": "jue 21 ene"}], HOY, evs)

    def test_lee_el_plan(self):
        c = self.todo()
        self.assertEqual([(b["fecha"], b["n"], b["que"], b["min"]) for b in c["bloques"]], [
            ("2026-12-25", 1, "El while desde cero", 75), ("2027-01-05", 3, "Una función", 150), ("2027-01-16", 4, "La función que recibe una lista", 120),
            ("2027-01-16", 5, "__str__, de un objeto", 60), ("2027-01-20", 10, "Leer un fichero", 90), ("2027-01-20", 0, "Víspera", 90)])
        a = c["asignaturas"][0]
        self.assertEqual((a["total"], a["hechos"], a["min"], c["hasta"]), (6, 0, 585, "2027-01-21"))      # las 9 h 45 que pone en el plan

    def test_el_calendario_manda_en_el_dia(self):
        ev = {"titulo": "📚 Programación, bloque 1: el while (1 h 15)", "tipo": "estudio", "asignatura": "programacion", "inicio": "2026-12-26 18:00", "fin": "2026-12-26 19:00", "todoElDia": False}
        libre = {"titulo": "🎄 Sin estudiar (día libre)", "tipo": "personal", "asignatura": None, "inicio": "2026-12-31 00:00", "fin": "2026-12-31 23:59", "todoElDia": True}
        c = self.todo([ev, libre])
        self.assertEqual([(b["fecha"], b["hora"], b["min"]) for b in c["bloques"] if b["n"] == 1], [("2026-12-26", "18:00", 60)])
        self.assertEqual(c["libres"], ["2026-12-31"])

    def test_marcar_solo_toca_esa_casilla(self):
        self.assertEqual(camino.marcar("programacion", "programacion-1", True, HOY), (True, "¡Bloque hecho! 💪"))
        self.assertEqual(self.plan(), PLAN.replace("1 h 15 | |\n| **Mar 5", "1 h 15 | ✓ (app, 24 dic) |\n| **Mar 5"))
        self.assertEqual(self.todo()["asignaturas"][0]["hechos"], 1)
        with open(os.path.join(self.dir, "estado", "planes", "programacion-2026-12-24.md"), encoding="utf-8") as f:
            self.assertEqual(f.read(), PLAN)                       # universidad no está en git: queda copia
        self.assertTrue(camino.marcar("programacion", "programacion-1", False, HOY)[0])
        self.assertEqual(self.plan(), PLAN)

    def test_se_ve_al_momento(self):
        c = self.todo()
        camino.poner({"camino": c}, "programacion-1", True)
        camino.poner({"camino": c}, "programacion-1", True)
        self.assertEqual((c["bloques"][0]["hecho"], c["asignaturas"][0]["hechos"], c["asignaturas"][0]["min_hechos"]), (True, 1, 75))
        camino.poner(None, "programacion-1", True)
        camino.poner({"camino": {"error": "x"}}, "programacion-1", True)

    def test_dos_bloques_el_mismo_dia(self):
        camino.marcar("programacion", "programacion-5", True, HOY)
        self.assertIn("| 3 h | ✓ 5 (app, 24 dic) |", self.plan())
        self.assertEqual({b["n"] for b in self.todo()["bloques"] if b["hecho"]}, {5})
        camino.marcar("programacion", "programacion-4", True, HOY)
        self.assertIn("| 3 h | ✓ (app, 24 dic) |", self.plan())
        self.assertEqual({b["n"] for b in self.todo()["bloques"] if b["hecho"]}, {4, 5})

    def test_lo_que_va_sin_numero(self):
        vispera = next(b["id"] for b in self.todo()["bloques"] if b["que"] == "Víspera")
        camino.marcar("programacion", "programacion-10", True, HOY)
        self.assertEqual([b["n"] for b in self.todo()["bloques"] if b["hecho"]], [10])
        camino.marcar("programacion", "programacion-10", False, HOY)
        self.assertEqual(self.plan(), PLAN)
        camino.marcar("programacion", vispera, True, HOY)
        self.assertIn("| 3 h | ✓ el resto (app, 24 dic) |", self.plan())
        self.assertEqual([b["id"] for b in self.todo()["bloques"] if b["hecho"]], [vispera])

    def test_lo_que_escribe_claude_vale(self):
        self.escribe(PLAN.replace("1 h 15 | |\n| **Mar 5", "1 h 15 | ✓ 10:14–11:30, solo |\n| **Mar 5").replace("2 h 30 | |", "2 h 30 | ◐ a medias |"))
        self.assertEqual({b["n"] for b in self.todo()["bloques"] if b["hecho"]}, {1})

    def test_lo_raro_no_toca_nada(self):
        for a, b in (("programacion", "programacion-99"), ("programacion", "algebra-lineal-1"), ("../x", "../x-1")):
            self.assertFalse(camino.marcar(a, b, True, HOY)[0])
        self.assertEqual(self.plan(), PLAN)
        self.assertEqual(camino.todo([{"asignatura": "calculo", "dias": 3}], HOY)["bloques"], [])

    def test_hablando(self):
        with mock.patch.object(cambios, "FICHERO", os.path.join(self.dir, "cambios.json")), mock.patch.object(nucleo, "ahora", lambda: datetime(2026, 12, 25, 13, 0)):
            c = cambios.proponer({"que": "hecho", "tarea": "B1"}, {"B1": {"titulo": "Programación: El while", "fichero": "camino", "asig": "programacion", "id": "programacion-1"}}, nucleo.ahora())
            self.assertEqual(self.plan(), PLAN)
            self.assertEqual(cambios.hacer(c["id"], nucleo.ahora()), (True, "¡Bloque hecho! 💪"))
            self.assertIn("✓ (app, 25 dic)", self.plan())
            cambios.deshacer(c["id"])
            self.assertEqual(self.plan(), PLAN)


class Oficina(unittest.TestCase):
    def test_cada_mesa(self):
        t = datetime(2026, 12, 24, 1, 0)
        ms = lambda h: int(datetime(2026, 12, 24, 0, h).timestamp() * 1000)
        dev = sesiones.DEV
        f = lambda n, cwd, **k: dict({"sessionId": "local_%08d-0000-0000-0000-000000000000" % n, "cwd": os.path.join(dev, cwd), "lastActivityAt": ms(n), "title": "Título %d" % n}, **k)
        lista = [f(1, "universidad"), f(2, "universidad", turnOpenAt=ms(2)), f(3, "personal/salud"), f(4, "personal/mente", turnOpenAt=ms(4)), f(5, "proyectos/otro"),
                 f(6, "personal/coche"), f(7, "personal/deporte", isArchived=True), f(8, "organizador", turnOpenAt=int(datetime(2026, 12, 23, 9, 0).timestamp() * 1000))]
        espera = {"esperan": [{"id": lista[5]["sessionId"], "pide": "Los milímetros"}], "cerrables": []}
        with mock.patch.object(sesiones, "fichas", lambda: lista), mock.patch.object(sesiones, "bandeja", lambda a: espera):
            o = sesiones.oficina(t)
        m = {x["nombre"]: x for x in o["mesas"]}
        self.assertEqual({k: v["estado"] for k, v in m.items() if v["estado"] != "vacia"}, {
            "universidad": "trabaja", "salud": "libre", "mente": "privada", "otros proyectos": "libre", "coche": "espera", "organizador": "libre"})      # un turno de hace 16 h se cortó
        self.assertEqual((m["universidad"]["id"], m["universidad"]["sesiones"]), (lista[1]["sessionId"], 2))
        self.assertEqual((m["coche"]["pide"], m["salud"]["titulo"], m["mente"]["id"], m["mente"]["cuando"]), ("Los milímetros", "", "", ""))      # lo privado, ni el título
        # El tablón: lo de hoy que ya no trabaja ni pide. De mente, nada; de salud, sin el título; y lo archivado no se puede abrir
        self.assertEqual([(x["area"], x["titulo"], bool(x["id"])) for x in o["hoy"]], [
            ("deporte", "Título 7", False), ("otro", "Título 5", True), ("salud", "Salud", True), ("universidad", "Título 1", True)])
        self.assertEqual((m["universidad"]["sala"], m["otros proyectos"]["sala"]), ("biblioteca", "taller"))

    def test_trabaja_una_y_pregunta_otra(self):
        """29 dic: en la misma habitación, la que trabajaba tapaba la pregunta de la otra (lo encontró una revisión de fuera)."""
        t = datetime(2026, 12, 24, 12, 0)
        ms = lambda m: int(datetime(2026, 12, 24, 11, m).timestamp() * 1000)
        f = lambda n, cwd, **k: dict({"sessionId": "local_%08d-0000-0000-0000-000000000000" % n, "cwd": os.path.join(sesiones.DEV, cwd), "lastActivityAt": ms(n), "title": "Título %d" % n}, **k)
        pide = lambda n, cwd, q: f(n, cwd, lastAssistantUuid="u", lastTurnEdgeAt=ms(n), postTurnSummary={"summarizes_uuid": "u", "needs_action": q})
        lista = [f(9, "universidad", turnOpenAt=ms(9)), pide(1, "universidad", "¿Sigue en pie el examen?"), pide(2, "universidad", "¿Y el lunes?"), pide(3, "personal/salud", "Algo suyo"),
                 pide(4, "personal/mente", "Algo privado")]
        with mock.patch.object(sesiones, "fichas", lambda: lista):
            m = {x["nombre"]: x for x in sesiones.oficina(t)["mesas"]}
            self.assertEqual(len(sesiones.bandeja(t)["esperan"]), 3)
        uni = m["universidad"]
        self.assertEqual((uni["estado"], uni["trabajan"], uni["id"], uni["titulo"]), ("trabaja", 1, lista[0]["sessionId"], "Título 9"))
        self.assertEqual([(q["id"], q["titulo"], q["pide"]) for q in uni["preguntas"]], [
            (lista[2]["sessionId"], "Título 2", "¿Y el lunes?"), (lista[1]["sessionId"], "Título 1", "¿Sigue en pie el examen?")])
        self.assertEqual([(q["titulo"], q["pide"]) for q in m["salud"]["preguntas"]], [("", "")])      # de lo discreto, que te espera y nada más
        self.assertEqual((m["mente"]["estado"], m["mente"]["preguntas"], m["organizador"]["preguntas"]), ("privada", [], []))

    def test_la_habitacion_de_cada_carpeta(self):
        for nombre, palabras, sala in (("coche", "", "garaje"), ("escuela-de-música", "", "biblioteca"), ("mi-moto", "", "garaje"), ("cosas", "gimnasio|pesas", "gimnasio"), ("cosas", "", "oficina")):
            self.assertEqual(sesiones.sala_de(nombre, palabras), sala, nombre)


if __name__ == "__main__":
    unittest.main()
