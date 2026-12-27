# -*- coding: utf-8 -*-
"""
Pruebas de lo que la app pide al abrir una ventana (24 dic 2026): el mes, las barajas, la actividad y arrastrar en la semana.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
os.environ["URSA_NO_LANZAR"] = "1"

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import adelanto   # noqa: E402
import agenda   # noqa: E402
import cuatri   # noqa: E402
import estudios   # noqa: E402
import hojas   # noqa: E402
import ingles   # noqa: E402
import nucleo   # noqa: E402
import rutas   # noqa: E402
import ventanas   # noqa: E402

AHORA = datetime(2026, 12, 24, 10, 0)


def ev(ini, fin, titulo, **k):
    return dict({"inicio": ini, "fin": fin, "titulo": titulo, "titulo_corto": titulo, "calendario": "Universidad", "todoElDia": False, "repite": False,
                 "lugar": "", "notas": "", "tipo": "estudio"}, **k)


PASO = ev("2026-12-26 11:00", "2026-12-26 13:30", "📚 Álgebra, paso 1: sistemas (2 h 30)")


class Base(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        ventanas._guardado.clear()
        self.pon(mock.patch.object(nucleo, "ahora", return_value=AHORA))

    def pon(self, p):
        x = p.start()
        self.addCleanup(p.stop)
        return x


class Mes(Base):
    def test_semanas_enteras(self):
        cal = self.pon(mock.patch.object(agenda, "calendario", return_value=[dict(PASO, notas="larga")]))
        r = ventanas.mes("2027-01", [{"fecha": "2027-01-12"}, {"fecha": "2027-02-08"}])
        self.assertEqual((r["desde"], r["hasta"]), ("2026-12-28", "2027-01-31"))
        self.assertEqual([x.isoformat() for x in cal.call_args[0]], ["2026-12-28", "2027-01-31"])
        self.assertEqual([p["fecha"] for p in r["plazos"]], ["2027-01-12"])
        self.assertEqual(r["eventos"][0]["notas"], "")

    def test_lo_raro_no_pasa(self):
        for x in ("", "2027-13", "2027-1", "../etc", "2031-01"):
            self.assertIn("error", ventanas.mes(x, []), x)

    def test_si_el_calendario_falla_se_dice(self):
        self.pon(mock.patch.object(agenda, "calendario", return_value={"error": "sin permiso"}))
        self.assertEqual(ventanas.mes("2027-01", []), {"error": "sin permiso"})


class Adelanto(Base):
    """Lo que viaja hecho al iPhone (adelanto.py) tiene que ser lo mismo que se le contestaría si lo pidiera."""
    TODOS = [ev("2026-12-19 00:00", "2026-12-22 23:59", "Viaje", todoElDia=True), ev("2026-12-20 23:00", "2026-12-21 00:00", "Hasta las doce del domingo"),
             ev("2026-12-27 22:00", "2026-12-28 02:00", "De domingo a lunes"), PASO, ev("2026-12-28 00:00", "2026-12-28 00:00", "Un recordatorio a las cero"),
             ev("2027-01-12 09:00", "2027-01-12 11:00", "EXAMEN FINAL de Álgebra"), ev("2027-01-31 23:00", "2027-02-01 01:00", "Fin de mes"),
             ev("2026-11-30 09:00", "2026-11-30 10:00", "La primera que se ve en diciembre")]

    def setUp(self):
        super().setUp()
        self.leido = self.pon(mock.patch.object(agenda, "calendario", side_effect=lambda a, b: [
            e for e in self.TODOS if e["inicio"][:10] <= b.isoformat() and (e["inicio"][:10] >= a.isoformat() or e["fin"] > a.isoformat() + " 00:00")]))
        self.pon(mock.patch.object(nucleo, "ASIGNATURAS", {"algebra": "Álgebra", "calculo": "Cálculo"}))
        self.pon(mock.patch.object(ventanas, "baraja", side_effect=lambda a, de="": {"asig": a, "lista": [{"q": "x"}] if (a, de) != ("calculo", "hojas") else []}))
        self.pon(mock.patch.object(ingles, "baraja", return_value={"asig": "ingles", "lista": []}))
        self.pon(mock.patch.object(hojas, "de", side_effect=lambda a: {"asig": a, "lista": [{"tema": "Rectas"}] if a == "algebra" else [], "a_mano": []}))
        self.plazos = [{"fecha": "2026-12-29", "que": "a"}, {"fecha": "2027-01-12", "que": "b"}]

    def test_es_lo_mismo_que_pedirlo(self):
        r = adelanto.todo(AHORA, self.plazos)["rutas"]
        self.assertEqual(self.leido.call_count, 1)                      # una lectura para todo, no nueve
        sem = [k.split("=")[1] for k in r if k.startswith("/api/semana")]
        self.assertEqual((sem[0], sem[-1], len(sem)), ("2026-12-14", "2027-01-25", 7))
        for lunes in sem:
            self.assertEqual(r["/api/semana?lunes=" + lunes], ventanas.semana(lunes, self.plazos), lunes)
        for m in ("2026-12", "2027-01"):
            self.assertEqual(r["/api/mes?mes=" + m], ventanas.mes(m, self.plazos), m)
        self.assertEqual([e["titulo"] for e in r["/api/semana?lunes=2026-12-28"]["eventos"]], ["De domingo a lunes", "Un recordatorio a las cero"])

    def test_solo_las_barajas_y_las_hojas_con_algo(self):
        r = adelanto.todo(AHORA, [])["rutas"]
        self.assertEqual({k: v for k, v in r.items() if k.startswith("/api/hojas")}, {"/api/hojas?asig=algebra": hojas.de("algebra")})
        self.assertEqual([k for k in r if "baraja" in k], ["/api/baraja?asig=algebra", "/api/baraja?asig=algebra&de=hojas", "/api/baraja?asig=calculo"])

    def test_tu_cuatri_si_hay_asignaturas(self):
        with mock.patch.object(cuatri, "todo", side_effect=lambda a: {"de": a}) as t:
            self.assertEqual(adelanto.todo(AHORA, [], ["algebra"])["rutas"]["/api/cuatri"], {"de": ["algebra"]})
            self.assertNotIn("/api/cuatri", adelanto.todo(AHORA, [], [])["rutas"])
            self.assertEqual(t.call_count, 1)

    def test_los_tests_de_cada_asignatura(self):
        def test(q):
            return {"lista": [{"asig": "algebra"}, {"asig": "calculo"}]} if q["que"] == "lista" else {"tandas": [q["asig"]]}
        r = adelanto.todo(AHORA, [], [], test)["rutas"]
        self.assertEqual({k: v for k, v in r.items() if "test" in k}, {
            "/api/test?que=lista": test({"que": "lista"}), "/api/test?que=tandas&asig=algebra": {"tandas": ["algebra"]}, "/api/test?que=tandas&asig=calculo": {"tandas": ["calculo"]}})

    def test_sin_calendario_que_lo_pida(self):
        self.leido.side_effect = lambda a, b: {"error": "sin permiso"}
        self.assertEqual({k.split("?")[0] for k in adelanto.todo(AHORA, [])["rutas"]}, {"/api/baraja", "/api/hojas"})

    def test_en_enero_el_mes_que_viene_es_febrero(self):
        r = adelanto.todo(datetime(2027, 1, 31, 23, 0), [])["rutas"]
        self.assertEqual([k for k in r if "mes" in k], ["/api/mes?mes=2027-01", "/api/mes?mes=2027-02"])


class Barajas(Base):
    def test_preguntas_primero_y_sin_repetir(self):
        self.pon(mock.patch.object(nucleo, "ASIGNATURAS", {"a": "A"}))
        self.pon(mock.patch.object(estudios, "tarjetas_propias", return_value=[{"q": "¿Qué es?", "a": "Eso"}]))
        self.pon(mock.patch.object(estudios, "vocabulario", return_value=[{"en": "to round", "es": "redondear"}, {"en": "To Round", "es": "otra vez"}]))
        self.assertEqual([(x["q"], x["tipo"]) for x in ventanas.baraja("a")["lista"]], [("¿Qué es?", "pregunta"), ("to round", "vocabulario")])

    def test_una_que_no_existe(self):
        self.assertIn("error", ventanas.baraja("../../personal/mente"))


class Actividad(Base):
    def repo(self, nombre, leeme):
        r = os.path.join(self.d, nombre)
        os.makedirs(r)
        with open(r + "/README.md", "w", encoding="utf-8") as f:
            f.write(leeme)
        e = dict(os.environ, GIT_AUTHOR_DATE="2026-12-20T10:00", GIT_COMMITTER_DATE="2026-12-20T10:00", GIT_CONFIG_GLOBAL="/dev/null")
        for c in (["init", "-q"], ["add", "."], ["-c", "user.name=x", "-c", "user.email=x@x", "commit", "-qm", "uno"]):
            subprocess.run(["git", "-C", r] + c, env=e, check=True, capture_output=True)
        return {"ruta": nombre}

    def test_cuenta_por_dia_y_respeta_lo_privado(self):
        self.pon(mock.patch.object(nucleo, "DEV", self.d))
        rs = [self.repo("uno", "# Uno\n\n- lista\n\nUn **lector** de tarjetas para el metro. Y más cosas.\n"), self.repo("salud", "# Salud\n\nEsto no tiene que salir en ninguna parte.\n")]
        r = ventanas.actividad(rs, lambda x: x == "salud")
        self.assertEqual(r["dias"], {"2026-12-20": 2})
        self.assertEqual(r["repos"]["uno"], {"dias": {"2026-12-20": 1}, "total": 1, "que": "Un lector de tarjetas para el metro."})
        self.assertEqual(r["repos"]["salud"]["que"], "")
        with mock.patch.object(nucleo, "ejecutar", side_effect=AssertionError("otra vez no")):
            self.assertEqual(ventanas.actividad(rs)["dias"], {"2026-12-20": 2})


class ConElRaton(Base):
    def setUp(self):
        super().setUp()
        self.pon(mock.patch.object(rutas.cambios, "FICHERO", os.path.join(self.d, "cambios.json")))
        self.cal = self.pon(mock.patch.object(agenda, "calendario", return_value=[PASO]))

    def mueve(self, **k):
        return rutas.proponer(dict({"que": "mover", "inicio": "2026-12-26 11:00", "titulo": PASO["titulo"], "fecha": "2026-12-27", "hora": "10:15"}, **k))

    def test_arrastrar_solo_propone(self):
        r = self.mueve()
        self.assertTrue(r["ok"], r)
        self.assertEqual((r["cambio"]["estado"], r["cambio"]["a"], r["cambio"]["b"]), ("propuesto", "2026-12-27 10:15", "2026-12-27 12:45"))

    def test_si_ya_no_esta_no_adivina(self):
        self.assertFalse(self.mueve(titulo="Otra cosa")["ok"])
        self.cal.return_value = [PASO, dict(PASO)]
        self.assertFalse(self.mueve()["ok"])
        self.cal.return_value = {"error": "x"}
        self.assertFalse(self.mueve()["ok"])

    def test_lo_que_no_se_mueve(self):
        for k in ({"calendario": "Clases"}, {"repite": True}, {"titulo": "EXAMEN de Álgebra", "titulo_corto": "EXAMEN de Álgebra"}):
            x = dict(PASO, **k)
            self.cal.return_value = [x]
            self.assertFalse(self.mueve(titulo=x["titulo"])["ok"], k)

    def test_crear_en_un_hueco(self):
        r = rutas.proponer({"que": "crear", "titulo": "Cine", "fecha": "2026-12-26", "hora": "12:00", "minutos": 60, "calendario": "Personal"})
        self.assertTrue(r["ok"], r)
        self.assertIn("Álgebra, paso 1", r["cambio"]["aviso"])

    def test_lo_raro(self):
        for p in ({}, {"que": "hecho", "tarea": "T1"}, {"que": "mover", "inicio": "ayer"}, {"que": "crear", "titulo": "x", "fecha": "2026-12-26", "hora": "12:00"}):
            self.assertFalse(rutas.proponer(p)["ok"], p)


if __name__ == "__main__":
    unittest.main()
