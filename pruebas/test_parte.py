# -*- coding: utf-8 -*-
"""
Pruebas del parte (lo que has hecho hoy, ayer o esta semana), de los días con algo hecho y de la revisión del domingo (25 dic 2026).
Con proyectos de git de mentira: aquí importa a qué día cae cada cambio, de quién es y que lo privado no salga.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import date, datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import config   # noqa: E402
import nucleo   # noqa: E402
import orden   # noqa: E402
import parte   # noqa: E402
import sesiones   # noqa: E402
import ventanas   # noqa: E402
import vida   # noqa: E402

T = datetime(2026, 12, 25, 12, 0)               # viernes
ELLA, OTRO = "ada@example.org", "leo@example.org"
DISCRETA = next(a for a in config.AREAS if a["privacidad"] == "discreta")
PRIVADA = next(a for a in config.AREAS if a["privacidad"] == "privada")


class Base(unittest.TestCase):
    def setUp(self):
        self.d = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.d)
        self.estado = os.path.join(self.d, "estado")
        os.makedirs(self.estado)
        self.pon(mock.patch.object(nucleo, "DEV", self.d))
        self.pon(mock.patch.object(sesiones, "DEV", self.d))
        self.pon(mock.patch.object(nucleo, "ESTADO", self.estado))
        self.pon(mock.patch.object(parte, "ESTUDIO", os.path.join(self.estado, "estudio-app.json")))
        self.pon(mock.patch.dict(nucleo.RUTAS, {k: os.path.join(self.estado, k + ".md") for k in ("recordatorios", "historial")},
                                 hechos=os.path.join(self.estado, "hechos.json")))
        self.idx = {"dias": {}}
        self.pon(mock.patch.object(sesiones, "actualizar", return_value=self.idx))

    def pon(self, p):
        p.start()
        self.addCleanup(p.stop)

    def escribe(self, nombre, texto):
        with open(os.path.join(self.estado, nombre), "w", encoding="utf-8") as f:
            f.write(texto if isinstance(texto, str) else json.dumps(texto))

    def repo(self, ruta, *cambios):
        """Un proyecto con esos cambios: (cuándo, mensaje, de quién)."""
        r = os.path.join(self.d, ruta)
        en = lambda *a, **k: subprocess.run(["git", "-C", r] + list(a), check=True, capture_output=True, **k)
        os.makedirs(r)
        en("init", "-q", "-b", "main")
        en("config", "user.email", ELLA)
        en("config", "user.name", "Ada")
        for cuando, que, *quien in cambios:
            en("commit", "-q", "--allow-empty", "--no-gpg-sign", "-m", que, "--author=X <%s>" % (quien or [ELLA])[0],
               env=dict(os.environ, GIT_AUTHOR_DATE=cuando, GIT_COMMITTER_DATE=cuando))
        return {"nombre": os.path.basename(ruta), "ruta": ruta}

    def mensajes(self, dia, area, *minutos):
        d = self.idx["dias"].setdefault(dia, {"mensajes": {}, "tokens": {}})["mensajes"]
        for m in minutos:
            d["%s-%s-%d" % (dia, area, m)] = [m, area]


class Parte(Base):
    def test_cada_cambio_en_su_dia(self):
        r = self.repo("proyectos/telescopio", ("2026-12-20T18:00:00", "la semana pasada"), ("2026-12-21T09:00:00", "el lunes"), ("2026-12-24T18:00:00", "la tarde de ayer"),
                      ("2026-12-25T01:30:00", "de madrugada"), ("2026-12-25T10:00:00", "esta mañana"))
        que = lambda c: [x for p in parte.de(c, T, [r])["proyectos"] for x in p["que"]]
        self.assertEqual(que("hoy"), ["esta mañana"])
        self.assertEqual(que("ayer"), ["de madrugada", "la tarde de ayer"], "su día acaba a las 5")
        self.assertEqual(que("semana"), ["esta mañana", "de madrugada", "la tarde de ayer", "el lunes"])

    def test_de_madrugada_hoy_sigue_siendo_ayer(self):
        self.assertEqual(parte.dias("hoy", datetime(2026, 12, 25, 1, 0)), (date(2026, 12, 24),) * 2)
        self.assertEqual(parte.dias("semana", datetime(2026, 12, 21, 2, 0)), (date(2026, 12, 14), date(2026, 12, 20)), "la madrugada del lunes es del domingo")

    def test_lo_de_otros_no_es_suyo(self):
        r = self.repo("proyectos/practica", ("2026-12-25T10:00:00", "lo mío"), ("2026-12-25T10:05:00", "lo de Leo", OTRO))
        p = parte.de("hoy", T, [r])["proyectos"][0]
        self.assertEqual((p["n"], p["que"]), (1, ["lo mío"]))

    def test_lo_privado_no_sale_ni_contado(self):
        repos = [self.repo(a["carpeta"], ("2026-12-25T10:00:00", "secreto")) for a in (DISCRETA, PRIVADA)]
        self.mensajes("2026-12-25", DISCRETA["nombre"], 600, 610, 620)
        self.escribe("hechos.json", [{"titulo": "Llamar al psicólogo", "cuando": "2026-12-25 10:00"}, {"titulo": "Entregar la práctica", "cuando": "2026-12-25 11:00"}])
        d = parte.de("hoy", T, repos)
        self.assertEqual((d["proyectos"], d["hecho"], d["estudio"]), ([], ["Entregar la práctica"], 0))
        for x in ("secreto", DISCRETA["nombre"], PRIVADA["nombre"], "psic"):
            self.assertNotIn(x, d["texto"])

    def test_que_es_solo_suyo(self):
        for x in ("Llamar al psicólogo", "Cita con la médica", "Análisis de sangre", "Pedir la nómina", "Ir al dentista", "La pastilla del desayuno", "Comprar el medicamento"):
            self.assertTrue(nucleo.solo_suyo(x), x)
        for x in ("Entregar la práctica", "Análisis de datos", "Banco de preguntas de Cálculo", "Doblar la ropa", "Mecánica: problemas", "Medicina interna, tema 3"):
            self.assertFalse(nucleo.solo_suyo(x), x)

    def test_el_tiempo_de_cada_uno(self):
        r = self.repo("proyectos/telescopio", ("2026-12-25T10:00:00", "tubo"))
        self.mensajes("2026-12-25", "telescopio", 600, 610, 620, 630)
        self.mensajes("2026-12-25", config.area_de_estudios(), 700, 715, 730)
        self.escribe("estudio-app.json", [{"dia": "2026-12-25", "minutos": 50}, {"dia": "2026-12-24", "minutos": 999}])
        d = parte.de("hoy", T, [r])
        self.assertEqual((d["proyectos"][0]["minutos"], d["estudio"]), (30, 80))
        self.assertIn("telescopio: 1 cambio, 30 min\n- tubo", d["texto"])
        self.assertIn("Estudio: 1 h 20", d["texto"])

    def test_si_son_muchos_dice_cuantos_quedan(self):
        r = self.repo("proyectos/telescopio", *[("2026-12-25T10:%02d:00" % i, "cambio %d (#%d)" % (i, i)) for i in range(9)])
        d = parte.de("hoy", T, [r])
        self.assertEqual(d["texto"].splitlines(), ["Viernes 25 de diciembre", "", "telescopio: 9 cambios"] + ["- cambio %d" % i for i in range(8, 2, -1)] + ["- y 3 más"])

    def test_sin_nada(self):
        d = parte.de("ayer", T, [])
        self.assertEqual(d["texto"], "Jueves 24 de diciembre\n\nNada apuntado.")
        self.assertIn("error", parte.de("nunca", T, []))

    def test_una_semana_entre_dos_meses(self):
        self.assertEqual(parte.titulo(date(2026, 11, 30), date(2026, 12, 4)), "Semana del 30 de noviembre al 4 de diciembre")
        self.assertEqual(parte.titulo(date(2026, 12, 21), date(2026, 12, 25)), "Semana del 21 al 25 de diciembre")

    def test_la_orden_de_la_terminal(self):
        self.pon(mock.patch.object(vida, "proyectos", return_value={"lista": [self.repo("proyectos/telescopio", ("2026-12-24T18:00:00", "tubo"))]}))
        self.assertIn("telescopio: 1 cambio", "\n".join(orden.corre(["parte", "ayer"], T)))
        self.assertIn("Nada apuntado", "\n".join(orden.corre(["parte"], T)))
        with self.assertRaises(orden.Mal):
            orden.corre(["parte", "mañana"], T)


class DiasConAlgo(Base):
    def test_lo_hecho_y_lo_guardado(self):
        self.repo("proyectos/telescopio", ("2026-12-20T10:00:00", "el domingo"), ("2026-12-21T00:10:00", "el lunes, nada más empezar"))
        self.escribe("hechos.json", [{"titulo": "Una", "cuando": "2026-12-23 10:00"}, {"titulo": "una", "cuando": "2026-12-22 10:00"}])
        h = vida.hecho_semana(date(2026, 12, 25))
        self.assertEqual((h["dias"], h["commits"], h["total"]), (["2026-12-21", "2026-12-23"], 1, 1))


class Revision(Base):
    def test_la_ultima_y_las_de_antes(self):
        self.assertEqual(ventanas.revision()["fecha"], "")
        self.escribe("revision-2026-12-13.md", "# Revisión de la semana\n\nBien.\n")
        self.escribe("revision-2026-12-20.md", "# Revisión de la semana\n\n## Hecho\n- **Óptica**: el tema 2\n")
        self.escribe("revision-vieja.md", "no")
        r = ventanas.revision()
        self.assertEqual((r["fecha"], r["otras"], [b["t"] for b in r["bloques"]]), ("2026-12-20", ["2026-12-13"], ["titulo", "punto"]))
        self.assertEqual(ventanas.revision("2026-12-13")["bloques"][0]["x"], "Bien.")
        self.assertEqual(ventanas.revision("../../etc")["fecha"], "2026-12-20", "una fecha rara no abre nada")


if __name__ == "__main__":
    unittest.main()
