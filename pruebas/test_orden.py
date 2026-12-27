# -*- coding: utf-8 -*-
"""
Pruebas de «ursa», la orden de la terminal y de las demás carpetas (25 dic 2026). Con la configuración de Ada y datos de mentira.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import buzon      # noqa: E402
import cambios    # noqa: E402
import camino     # noqa: E402
import config     # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import orden      # noqa: E402
import preguntas  # noqa: E402
import sesiones   # noqa: E402

T = datetime(2026, 12, 25, 12, 0)
ASIG, NOMBRE, CLAVES = config.C["asignaturas"][0]
OTRA = config.C["asignaturas"][1][0]


def bloque(asig, n, fecha, hecho=False, que="Algo"):
    return {"asig": asig, "fecha": fecha, "hora": "11:30", "id": "%s-%d" % (asig, n), "n": n, "que": que, "min": 75, "hecho": hecho}


ESTADO = {
    "generado": "2026-12-25 11:58:00",
    "semana": {"eventos": [{"inicio": "2026-12-25 11:30", "fin": "2026-12-25 12:45", "todoElDia": False, "titulo": "Estudio, **bloque 1**"},
                           {"inicio": "2026-12-25 21:00", "fin": "2026-12-25 23:00", "todoElDia": False, "titulo": "Cena"},
                           {"inicio": "2026-12-25", "fin": "2026-12-25", "todoElDia": True, "titulo": "Navidad"}]},
    "hoy_por_orden": {"lista": [{"titulo": "El `for`"}, {"titulo": "Cosa íntima", "privada": True}]},
    "examenes": [{"titulo": "Final de Óptica", "dias": 18}],
    "promesas": {"lista": [{"titulo": "PROMESA"}]}, "diario": "DIARIO",
    "estudio": {"por_asignatura": {ASIG: {"rojo": 1, "amarillo": 2, "verde": 3, "gris": 4, "total": 10}}},
    "camino": {"bloques": [bloque(ASIG, 1, "2026-12-24", que="Lentes"), bloque(ASIG, 2, "2026-12-26", True), bloque(OTRA, 1, "2026-12-27", que="Ondas")],
               "asignaturas": [{"asig": ASIG, "nombre": NOMBRE, "dias": 18, "cuando": "mar 12 ene"}, {"asig": OTRA, "nombre": "Otra", "dias": 5, "cuando": "mié 30 dic"}],
               "simulacros": [{"asig": ASIG, "bloque": ASIG + "-9", "hecho": False, "titulo": "ENUNCIADO"}]},
}


class Orden(unittest.TestCase):
    def setUp(self):
        self.dir = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.dir)
        self.antes = os.getcwd()
        self.addCleanup(os.chdir, self.antes)
        self.cache, self.nov = os.path.join(self.dir, "estado.json"), os.path.join(self.dir, "novedades.md")
        self.pon(ESTADO)
        with open(self.nov, "w", encoding="utf-8") as f:
            f.write("# Buzón\n\n## Novedades\n- [ ] vieja\n")
        for p in (mock.patch.object(orden, "CACHE", self.cache), mock.patch.object(cambios, "NOVEDADES", self.nov), mock.patch.object(config, "RAIZ", self.dir),
                  mock.patch.dict(nucleo.RUTAS, captura=os.path.join(self.dir, "CAPTURA.md")), mock.patch.object(buzon, "FICHERO", os.path.join(self.dir, "buzon.md")),
                  mock.patch.object(preguntas, "fallos", lambda a: [])):
            p.start()
            self.addCleanup(p.stop)

    def pon(self, e):
        with open(self.cache, "w", encoding="utf-8") as f:
            json.dump(e, f)

    def di(self, *a):
        return "\n".join(orden.corre(list(a), T))

    def lee(self, ruta):
        with open(ruta, encoding="utf-8") as f:
            return f.read()

    def en_area(self, privacidad):
        a = next((a for a in config.AREAS if a["privacidad"] == privacidad), None) or dict(config.AREAS[0], privacidad=privacidad)
        d = os.path.join(self.dir, a["carpeta"], "dentro")
        os.makedirs(d)
        os.chdir(d)
        return mock.patch.object(config, "AREAS", [a]), a

    def test_hoy(self):
        s = self.di("hoy")
        for x in ("Ahora: Estudio, bloque 1 (hasta las 12:45)", "21:00  Cena", "1. El for", "Se quedó atrás", "Lentes", "Final de Óptica en 18 días"):
            self.assertIn(x, s)
        for x in ("íntima", "PROMESA", "DIARIO", "⚠️", "Navidad"):
            self.assertNotIn(x, s)

    def test_hoy_sin_permiso_del_calendario(self):
        """En un Mac recién hecho, «ursa hoy» se rompía (27 dic)."""
        self.pon(dict(ESTADO, semana={"eventos": {"error": "permiso de Calendario denegado"}}))
        t = self.di("hoy")
        self.assertIn("No puedo ver tu calendario", t)
        self.assertNotIn("Nada más con hora", t)

    def test_avisa_si_lo_calculado_es_viejo(self):
        self.pon(dict(ESTADO, generado="2026-12-25 09:00:00"))
        self.assertIn("Datos de hace 3 h", self.di("hoy"))

    def test_sin_panel_lo_dice(self):
        os.unlink(self.cache)
        self.assertRaisesRegex(orden.Mal, "en marcha", self.di, "hoy")

    def test_examen_de_una(self):
        with mock.patch.object(preguntas, "fallos", lambda a: [{"caja": 0, "enunciado": "¿Qué es un `foco`?", "donde": "§ 2", "opciones": ["no", "sí"], "bien": 1}, {"caja": 3, "enunciado": "YA", "donde": "", "opciones": ["a"], "bien": 0}]):
            s = self.di("examen", CLAVES[0])
        for x in ("examen en 18 días", "1 de 2 bloques", "Se quedó atrás: bloque 1, Lentes", "1 h 15", "🟢 3", "¿Qué es un foco? (§ 2) — sí", "🔒"):
            self.assertIn(x, s)
        for x in ("ENUNCIADO", "YA", "Ondas"):
            self.assertNotIn(x, s)

    def test_examen_de_todas(self):
        s = self.di("examen")
        self.assertEqual(s.count("🎓"), 2)
        self.assertIn("Toca: bloque 1, Ondas · 1 h 15 · dom 27 a las 11:30", s)

    def test_duda(self):
        uno = {"asig": "optica", "nombre": "Óptica", "num": "2", "tema": "Redes", "titulo": "Qué es una red", "trozo": "Muchísimas rendijas.", "ruta": "u/optica/apuntes/a.md", "linea": 14}
        with mock.patch.object(orden.duda, "buscar", return_value={"lista": [uno], "cerca": False}) as b:
            self.assertEqual(self.di("duda", "pongo", "más", "rendijas"), "📖 Qué es una red · Óptica · 2\n   %s:14\n   Muchísimas rendijas." % nucleo.corta(os.path.join(nucleo.DEV, "u/optica/apuntes/a.md")))
            self.assertEqual(b.call_args.args, ("pongo más rendijas",))
            b.return_value = {"lista": [dict(uno, costo=True)], "cerca": False}
            self.assertIn("Óptica · 2 · 💡 aquí ya te costó\n", self.di("duda", "pongo", "más", "rendijas"))
            b.return_value = {"lista": [dict(uno, trozo="")], "cerca": True}
            self.assertTrue(self.di("duda", "agujeros", "negros").startswith("No sale tal cual"))
            b.return_value = {"lista": [], "cerca": False}
            self.assertEqual(self.di("duda", "agujeros", "negros"), "No lo encuentro en tus apuntes.")
        with self.assertRaises(orden.Mal):
            self.di("duda")

    def test_lo_que_no_conoce(self):
        for a in (["examen", "zoología"], ["hecho", "zoología", "1"], ["hecho", ASIG], ["volar"], ["apunta"], ["hueco", "5"]):
            self.assertRaises(orden.Mal, self.di, *a)

    def test_ayuda(self):
        self.assertIn("ursa hueco", self.di())

    def test_hueco(self):
        evs = [{"inicio": "2026-12-25 15:00", "fin": "2026-12-25 22:00", "todoElDia": False, "titulo": "Cine"}, {"inicio": "2026-12-26", "fin": "2026-12-26", "todoElDia": True, "titulo": "Sin estudiar"}]
        with mock.patch.object(agenda, "calendario", lambda a, b: evs):
            self.assertEqual(self.di("hueco", "90").split("\n")[1:3], ["· hoy, de 12:15 a 13:45", "· mañana, de 09:30 a 11:00"])
            s = self.di("hueco", "90", CLAVES[0])
            self.assertNotIn("mañana", s)
            self.assertEqual(len(self.di("hueco", "90", OTRA).split("\n")), 5)      # hoy, y tres antes de su examen
        with mock.patch.object(agenda, "calendario", lambda a, b: {"error": "x"}):
            self.assertRaisesRegex(orden.Mal, "no contesta", self.di, "hueco")

    def test_hecho_y_deshecho(self):
        with mock.patch.object(camino, "marcar", return_value=(True, "¡Bloque hecho! 💪")) as m:
            self.assertIn("bloque 2", self.di("hecho", CLAVES[0], "2"))
            self.di("deshecho", ASIG, "2")
        self.assertEqual([c.args for c in m.call_args_list], [(ASIG, ASIG + "-2", True), (ASIG, ASIG + "-2", False)])
        with mock.patch.object(camino, "marcar", return_value=(False, "ese bloque no lo conozco")):
            self.assertRaisesRegex(orden.Mal, "Ese bloque", self.di, "hecho", ASIG, "77")

    def test_novedad_con_su_formato_y_su_area(self):
        p, a = self.en_area("normal")
        with p:
            self.di("novedad", "la cita\npasa al martes", "Calendario ✅")
        self.assertIn("## Novedades\n- [ ] 2026-12-25 12:00 · %s · la cita pasa al martes · Calendario ✅\n- [ ] vieja" % a["nombre"], self.lee(self.nov))

    def test_novedad_en_un_buzon_sin_apartado(self):
        with open(self.nov, "w", encoding="utf-8") as f:
            f.write("# Buzón\n")
        self.di("novedad", "algo nuevo")
        self.assertTrue(self.lee(self.nov).startswith("# Buzón\n\n- [ ] 2026-12-25 12:00"))
        self.assertIn("sin apuntar", self.lee(self.nov))

    def test_de_una_privada_no_sale_nada(self):
        p, _ = self.en_area("privada")
        with p:
            for a in (["novedad", "algo mío"], ["apunta", "algo mío"], ["idea", "algo mío"]):
                self.assertRaisesRegex(orden.Mal, "privada", self.di, *a)
        self.assertEqual(sorted(x for x in os.listdir(self.dir) if x.endswith(".md")), ["novedades.md"])
        self.assertNotIn("mío", self.lee(self.nov))

    def test_apunta_e_idea(self):
        self.di("apunta", "comprar", "pilas")
        self.di("idea", "que cante")
        self.assertIn("· comprar pilas\n", self.lee(nucleo.RUTAS["captura"]))
        self.assertIn("que cante", self.lee(buzon.FICHERO))

    def test_quien(self):
        with mock.patch.object(sesiones, "MESAS", [("🩺", "salud", "personal/salud", "médicos", "medic|cita"), ("🏋️", "deporte", "deporte", "entrenar", "gimnas|entren")]):
            self.assertIn("salud: médicos", self.di("quien", "pedir cita al médico"))
            self.assertIn("No está claro", self.di("quién", "cita para entrenar"))
            self.assertIn("No está claro", self.di("quien", "xyz"))

    def test_desde_otra_carpeta_y_por_un_enlace(self):
        os.symlink(os.path.join(RAIZ, "ursa"), os.path.join(self.dir, "ursa"))
        r = subprocess.run([os.path.join(self.dir, "ursa"), "volar"], cwd=self.dir, capture_output=True, text=True)
        self.assertEqual([r.returncode, r.stdout], [1, ""])
        self.assertIn("No sé qué es «volar»", r.stderr)


if __name__ == "__main__":
    unittest.main()
