# -*- coding: utf-8 -*-
"""
Pruebas de lo que toca estudiar según el plan del examen, de /progreso y de los bancos de preguntas ya hechos (23 dic 2026).
Con un Telegram de mentira y un reloj parado.
"""
import json
import os
import sys
import unittest
from datetime import datetime
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from test_voz_y_test import A, Base, YO, una   # noqa: E402

os.environ.setdefault("URSA_CONFIG", os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import bot        # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import repasar   # noqa: E402
import preguntas  # noqa: E402

T0 = datetime(2026, 12, 26, 17, 0)


TABLA = "\n## Los pasos\n| # | Paso | Horas |\n|---|---|---|\n| **1** | Sistemas con parámetro y *pivotes* | 2 h |\n| **2** | El rango | 1 h |\n"
B = "programacion"


class Plan(Base):
    def setUp(self):
        super().setUp()
        tipo = {"que": "Eigenvalues de una matriz", "practicar": "5.1", "estado": "🟡", "peso": 0.8, "dias": 1, "valor": 0.5}
        for p in (mock.patch.object(nucleo, "ahora", lambda: T0), mock.patch.object(agenda, "plazos", lambda h: {}),
                  mock.patch.object(agenda, "examenes", lambda p, h: [{"titulo": "Final", "asignatura": A, "dias": 20}, {"titulo": "Final", "asignatura": B, "dias": 26}]),
                  mock.patch.object(repasar, "tipos", lambda txt, h: [tipo])):
            p.start()
            self.addCleanup(p.stop)

    def dice(self, texto):
        bot.atender({"message": {"from": {"id": YO}, "chat": {"id": YO, "type": "private"}, "text": texto}}, YO)
        return self.textos()[-1]

    def plan(self, toca, asig=A, examen="2027-01-15"):
        os.makedirs(os.path.join(nucleo.CUATRI, asig), exist_ok=True)
        with open(os.path.join(nucleo.CUATRI, asig, "plan-final.md"), "w", encoding="utf-8") as f:
            f.write("# Plan\n**Examen:** %s · vie\n\n## ▶️ Hoy toca\n\n%s\n%s" % (examen, toca, TABLA))
        p = repasar.del_plan(asig, T0.date())
        return p and (p["que"], p["fecha"] and p["fecha"].isoformat())

    def test_como_lo_escribe_estudiar(self):
        uno, r = "Sistemas con parámetro y pivotes (%s 1)", self.plan
        self.assertIsNone(r("Nada hasta el lunes. Lo primero será el **paso 1**."))
        self.assertIsNone(r("**Nada: ya está todo.** Lo de abajo es para la víspera."))
        self.assertIsNone(r("**Paso 1**", examen="2026-12-21"))                                  # ese examen ya pasó
        self.assertEqual(r("Toca el **paso 1**."), (uno % "paso", None))
        self.assertEqual(r("Lo primero son los **bloques 1 y 2**."), (uno % "bloque", None))
        self.assertEqual(r("Toca el **paso 9**."), ("paso 9", None))
        self.assertEqual(r("**Bloque 7: diagonalizar.** Con el 5.3."), ("Bloque 7: diagonalizar", None))
        # Con el día delante, detrás y en medio
        self.assertEqual(r("**Sáb 26 dic: pasos 1 y 2** · 3 h en total · **Pendiente de antes:** nada."), (uno % "paso", "2026-12-26"))
        self.assertEqual(r("**Bloque 1** · jue 24 dic, 17:00 · *enlaces* · 1 h · **Pendiente de antes:** nada"), (uno % "bloque", "2026-12-24"))
        self.assertEqual(r("**Vie 25 dic · bloque 1 · 1 h 15:** el `while` desde cero."), (uno % "bloque", "2026-12-25"))
        self.assertEqual(r("**Dom 3 ene: paso 2**"), ("El rango (paso 2)", "2027-01-03"))

    def test_el_plan_manda_y_va_primero_lo_que_antes_toca(self):
        self.assertIn("Eigenvalues de una matriz", self.dice("/estudiar"))                      # sin plan, el tipo que más falta hace
        self.plan("**Dom 27 dic: paso 2**")
        r = self.dice("/estudiar")
        self.assertIn("Hoy tu plan no pide nada", r)
        self.assertIn("mañana, según tu plan", r)
        self.plan("**Bloque 1** · sáb 26 dic, 16:30", B, "2027-01-21")
        r = self.dice("/estudiar")
        self.assertIn("pivotes (bloque 1)", r)
        self.assertIn("hoy, según tu plan", r)
        self.plan("**Bloque 1** · vie 25 dic", B, "2027-01-21")
        self.assertIn("se quedó pendiente el vie 25", self.dice("/estudiar"))

    def test_el_resumen_tambien_lo_sigue(self):
        import resumen
        self.plan("**Sáb 26 dic: paso 2**")
        with mock.patch.object(agenda, "calendario", lambda a, b: [{"tipo": "estudio"}]):
            self.assertIn("El rango (paso 2)", resumen.parte_estudio(T0.date())[1])

    def test_que_es_un_rato_de_estudio(self):
        def tipo(titulo, cal="Universidad"):
            with mock.patch.object(nucleo, "ejecutar", lambda *a, **k: json.dumps([{"titulo": titulo, "calendario": cal, "inicio": "2026-12-26T11:00"}])):
                return agenda.calendario(T0.date(), T0.date())[0]["tipo"]
        for x in ("📚 Álgebra, paso 1: sistemas", "📚 Química, bloque 1", "Simulacro de Álgebra", "Repaso de Cálculo", "Álgebra, pasos 4 y 5"):
            self.assertEqual(tipo(x), "estudio", x)
        for x in ("📝 EXAMEN FINAL de Química (bloque 1)", "Tutoría con la profe"):
            self.assertEqual(tipo(x), "uni", x)
        self.assertEqual(tipo("Paso 2 del coche", "Personal"), "personal")

    def test_se_estudia_en_claude(self):
        for x in ("/estudiar", "vamos a estudiar", "Voy a estudiar!"):
            self.assertIn("abre <b>universidad</b>", self.dice(x), x)
        self.assertIn("claude:", self.dice("voy a estudiar mañana, ¿qué me pongo?"))
        self.toca("e:voy")                                                 # el aviso de enero: dice qué toca y dónde
        self.assertIn("abre <b>universidad</b>", self.textos()[-1])

    def test_el_bloque_ya_no_esta(self):
        self.assertEqual(self.dice("/bloque"), bot.AYUDA)
        self.assertNotIn("/bloque", bot.AYUDA)
        self.assertNotIn("bloque", [x for x, _ in bot.MENU])
        n = len(self.textos())
        self.toca("b:x")                                                   # un botón que quedó en el chat: no hace nada ni falla
        self.assertEqual(len(self.textos()), n)

    def test_progreso(self):
        with mock.patch.object(preguntas, "asignaturas", lambda h: [(A, "Álgebra Lineal")]), mock.patch.object(repasar, "tipos", lambda txt, h: []):
            self.assertIn("Aún no hay nada", self.dice("/progreso"))
            self.banco(una(1, caja=2, veces=2), una(2))
            self.assertIn("1 pregunta sabida", self.dice("¿cómo voy?"))


class Banco(Base):
    def escribe(self, sol="B", texto="uno *a*"):
        c = os.path.join(nucleo.CUATRI, A, "examenes", "banco-de-preguntas")
        os.makedirs(os.path.join(c, "soluciones"), exist_ok=True)
        with open(os.path.join(c, "unit-1.md"), "w", encoding="utf-8") as f:
            f.write("# U\n\n---\n\n**1.** What is **this** `p*q`?\n\n- **A)** cero\n- **B)** uno *a*\n- **C)** dos A\\*\n\n---\n\n**2.** Another good question?\n\n- **A)** x\n- **B)** y\n- **C)** z\n")
        with open(os.path.join(c, "soluciones", "unit-1.md"), "w", encoding="utf-8") as f:
            f.write("# S\n\n**Clave:** 1 B · 2 A\n\n---\n\n**1. %s** — %s  \nPorque **sí**, y punto.  \n📎 [u1](../../../apuntes/unit-1-x.md) § 2.3 · slides p. 3\n\n**2. A** — x  \nPor la razón dos.  \n📎 [u1](../../../apuntes/unit-1-x.md) § 4\n" % (sol, texto))

    def lee(self):
        with mock.patch.dict(nucleo.ASIGNATURAS, {A: "Álgebra"}, clear=True):
            return preguntas.traer_bancos()

    def test_entra_y_conserva_lo_contestado(self):
        self.escribe()
        self.assertEqual((self.lee(), self.lee()), (2, 0))
        p = preguntas.leer()["preguntas"][0]
        self.assertEqual((p["enunciado"], p["opciones"], p["bien"], p["porque"], p["donde"], p["fichero"]),
                         ("What is this p*q?", ["cero", "uno a", "dos A*"], 1, "Porque sí, y punto.", "§ 2.3", "unit-1-x.md"))
        d = preguntas.leer()
        d["preguntas"][0].update(veces=3, fallos=1)
        d["bancos"] = {}
        preguntas.guardar(d)
        self.lee()
        self.assertEqual([x["veces"] for x in preguntas.leer()["preguntas"]], [3, 0])

    def test_solo_lo_de_los_bloques_hechos(self):
        def plan(uno="", dos=""):
            with open(os.path.join(nucleo.CUATRI, A, "plan-final.md"), "w", encoding="utf-8") as f:
                f.write("**Examen:** 2027-01-12 · mar\n\n## Calendario\n| Día | Hora | Bloque | Tiempo | ✓ |\n|---|---|---|---|---|\n"
                        "| Jue 24 dic | 16:30 | **1** · *Enlaces* | 1 h 30 | %s |\n| Dom 27 dic | — | **2** · Otro | 1 h | %s |\n| | | **Total** | **2 h 30** | |\n\n## Los bloques\n\n"
                        "### Bloque 1 — A · 1 h\n- **Preguntas:** `unit-2`, la 23 y la 24 · `unit-1`, impares.\n\n"
                        "### Bloque 2 — B · 1 h\n- **Preguntas:** `unit-2`, impares hasta la 5; además la 10 del `lab-4`.\n" % (uno, dos))
            return preguntas.permitidas(A, T0.date())
        self.escribe()
        self.lee()
        self.assertIsNone(preguntas.permitidas(A, T0.date()))               # sin plan, todas
        self.assertEqual(preguntas.quedan(A, T0.date()), (2, 0))
        self.assertEqual(plan(), set())
        self.assertIsNone(preguntas.empezar(A, T0.date()))
        self.assertIn("lo que ya hayas estudiado", bot.test(A, T0)[0])
        ok = plan("✓")
        self.assertTrue({("unit-2", 23), ("unit-2", 24), ("unit-1", 1)} <= ok)
        self.assertFalse(ok & {("unit-1", 2), ("unit-2", 1), ("lab-4", 10)})
        self.assertEqual(preguntas.quedan(A, T0.date()), (1, 0))            # la impar; la par, para la segunda vuelta
        self.assertEqual({x for x in plan("✓ 25 dic", "✅") if x[0] != "unit-1"},
                         {("unit-2", 23), ("unit-2", 24), ("unit-2", 1), ("unit-2", 3), ("unit-2", 5), ("lab-4", 10)})

    def test_si_la_solucion_no_cuadra_no_entra(self):
        for k in ({"sol": "A"}, {"texto": "otra cosa"}, {"sol": "D"}):
            self.escribe(**k)
            buenas, mal = preguntas.leer_banco(A)
            self.assertEqual((len(buenas), mal), (1, ["unit-1.md 1"]), k)


if __name__ == "__main__":
    unittest.main()
