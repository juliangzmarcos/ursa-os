# -*- coding: utf-8 -*-
"""
Pruebas de lo que se quedó sin hacer (24 dic 2026): recolocar.py le busca sitio sin apretar, y los repasos cuentan los días hasta el examen.
Con un calendario y unos planes de mentira.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import date, datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "pruebas")]
import test_cambios as tc     # noqa: E402  (deja puesta la configuración de Ada y las rutas)
import bot        # noqa: E402
import comun  # noqa: E402
import cambios    # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import preguntas  # noqa: E402
import recolocar  # noqa: E402
import resumen    # noqa: E402

T = datetime(2026, 12, 24, 21, 0)
ASIGS = [{"asig": "algebra-lineal", "examen": "2027-01-15"}, {"asig": "programacion", "examen": "2026-12-29"}]


def bl(asig, n, fecha, hora="", minutos=90, hecho=False):
    return {"asig": asig, "n": n, "fecha": fecha, "hora": hora, "min": minutos, "hecho": hecho, "id": "%s-%s" % (asig, n or fecha), "que": "tema %d" % n}


def ev(ini, fin, titulo, asig=None, **k):
    return dict(tc.ev(ini, fin, titulo), asignatura=asig, **k)


ATRAS = [bl("algebra-lineal", 1, "2026-12-24", "16:30"), bl("algebra-lineal", 2, "2026-12-26", "17:00")]
SUYO = ev("2026-12-24 16:30", "2026-12-24 18:00", "📚 Álgebra, paso 1: sistemas (1 h 30)", "algebra-lineal")


class Sitio(unittest.TestCase):
    def donde(self, bloques, evs=(), t=T, **k):
        return [i and i.strftime("%d %H:%M") for _, _, i, _ in recolocar.buscar(bloques, ASIGS, list(evs), t, **k)]

    def test_cuales_se_quedaron_atras(self):
        bs = [bl("a", 1, "2026-12-24", "16:30"), bl("a", 2, "2026-12-24", "20:00"), bl("a", 3, "2026-12-24"), bl("a", 4, "2026-12-23"), bl("a", 5, "2026-12-23", hecho=True), bl("a", 0, "2026-12-23"), bl("a", 6, "2026-12-01")]
        self.assertEqual([b["n"] for b in recolocar.atrasados(bs, T)], [1, 4])     # ni lo que aún dura, ni lo de hoy sin hora, ni la víspera, ni lo de hace un mes

    def test_el_primer_rato_libre_y_con_aire(self):
        self.assertEqual(self.donde(ATRAS), ["25 09:30"])
        self.assertEqual(self.donde(ATRAS, [ev("2026-12-25 10:30", "2026-12-25 12:00", "Desayuno")]), ["25 12:15"])      # diez minutos después, al cuarto
        self.assertEqual(self.donde(ATRAS, t=datetime(2026, 12, 24, 18, 5)), ["24 18:15"])                                # hoy mismo, si aún cabe

    def test_ni_en_dias_libres_ni_de_examen_ni_apretando(self):
        libre = ev("2026-12-25 00:00", "2026-12-25 23:59", "Navidad, sin estudiar", todoElDia=True)
        self.assertEqual(self.donde(ATRAS, [dict(libre, todoElDia=True)]), ["26 09:30"])
        self.assertEqual(self.donde(ATRAS, con_examen={"2026-12-25"}), ["26 09:30"])
        self.assertEqual(self.donde(ATRAS, [ev("2026-12-25 16:00", "2026-12-25 17:00", "🧪 Examen de guitarra")]), ["26 09:30"])
        self.assertEqual(self.donde(ATRAS + [bl("programacion", 7, "2026-12-25", minutos=240)]), ["26 09:30"])            # ese día ya lleva 4 h

    def test_antes_del_siguiente_y_si_no_lo_dice(self):
        lleno = [ev("2026-12-25 09:00", "2026-12-25 22:00", "Fuera"), ev("2026-12-26 09:00", "2026-12-26 17:00", "Fuera")]
        r = recolocar.buscar(ATRAS, ASIGS, lleno, T)[0]
        self.assertEqual((r[2], r[3]), (datetime(2026, 12, 26, 17, 15), 2))
        self.assertIsNone(recolocar.buscar(ATRAS, ASIGS, [], T)[0][3])

    def test_nunca_el_dia_del_examen_ni_despues(self):
        self.assertEqual(self.donde([bl("programacion", 1, "2026-12-27", "10:00", 120)], [ev("2026-12-28 09:00", "2026-12-28 22:00", "Fuera")], datetime(2026, 12, 27, 21, 0)), [None])

    def test_varios_no_se_pisan_y_uno_doble_se_mueve_una_vez(self):
        bs = [bl("algebra-lineal", 6, "2026-12-23"), bl("algebra-lineal", 7, "2026-12-23"), bl("programacion", 1, "2026-12-23")]
        self.assertEqual(self.donde(bs), ["25 09:30", "25 11:15", "25 15:30"])
        doble = ev("2026-12-23 10:00", "2026-12-23 12:00", "📚 Álgebra, bloques 6 y 7: least squares", "algebra-lineal")
        self.assertEqual(len(recolocar.buscar(bs[:2], ASIGS, [doble], T)), 1)
        self.assertEqual(recolocar.numeros("📚 Álgebra, pasos 4, 5 y 6: bases (2 h)"), {4, 5, 6})

    def test_otro_rato_es_otro_de_verdad(self):
        self.assertEqual(self.donde(ATRAS, evita=[datetime(2026, 12, 25, 9, 30)]), ["25 11:30"])


class Proponer(tc.Base):
    def setUp(self):
        super().setUp()
        self.bloques, self.evs = ATRAS, [SUYO]
        for p in (mock.patch.object(agenda, "calendario", lambda *a: list(self.evs)), mock.patch.object(agenda, "plazos", lambda h: {"lista": []}),
                  mock.patch.object(recolocar.camino, "todo", lambda *a: {"bloques": self.bloques, "asignaturas": ASIGS})):
            p.start()
            self.addCleanup(p.stop)

    def test_mueve_el_suyo_con_su_si(self):
        cs, dice = recolocar.proponer(T)
        self.assertEqual([c["texto"] for c in cs], ["Álgebra, paso 1: hoy, 16:30–18:00 → mañana, 9:30–11:00"])
        self.assertEqual(dice, "Le he buscado sitio.")
        self.cal.assert_not_called()
        self.assertTrue(cambios.hacer(cs[0]["id"], T)[0])
        self.cal.assert_called_once_with("mover", "2026-12-24 16:30", SUYO["titulo"], "2026-12-25 09:30")

    def test_lo_de_otro_dia_tambien_pero_solo_por_aqui(self):
        t = datetime(2026, 12, 25, 21, 0)
        self.assertEqual([c["de"] for c in recolocar.proponer(t)[0]], ["2026-12-24 16:30"])
        with self.assertRaises(cambios.No):          # hablando, lo de ayer no se mueve
            cambios.proponer({"que": "mover", "evento": "E1", "fecha": "2026-12-26", "hora": "10:00"}, {"E1": SUYO}, t, lambda f: [])

    def test_si_no_estaba_en_el_calendario_lo_crea(self):
        self.evs = []
        c = recolocar.proponer(T)[0][0]
        self.assertEqual((c["que"], c["titulo"], c["calendario"], c["minutos"]), ("crear", "📚 Álgebra Lineal, bloque 1: tema 1", "Universidad", 90))
        self.assertTrue(agenda.ESTUDIO.search(nucleo.normal(c["titulo"])) and 1 in recolocar.numeros(c["titulo"]))      # el camino lo reconocerá

    def test_otro_rato(self):
        a = recolocar.proponer(T)[0][0]
        b = recolocar.proponer(T, otro=True)[0][0]
        c = recolocar.proponer(T, otro=True)[0][0]
        self.assertEqual(len({a["a"], b["a"], c["a"]}), 3)
        self.assertEqual([cambios.uno(x["id"])["estado"] for x in (a, b, c)], ["no", "no", "propuesto"])

    def test_si_no_cabe_no_aprieta(self):
        self.bloques = ATRAS[:1] + [bl("programacion", 9, (T.date() + timedelta(days=i)).isoformat(), minutos=280) for i in range(1, 12)]
        cs, dice = recolocar.proponer(T)
        self.assertEqual(cs, [])
        self.assertIn("no me cabe sin apretarte", dice)
        self.bloques = []
        self.assertEqual(recolocar.proponer(T), ([], "No se ha quedado nada atrás 👌"))

    def test_por_telegram_y_queda_en_la_conversacion(self):
        r, b = bot.contestar("recolócame lo que se me ha quedado atrás", T)
        self.assertIn("mañana, 9:30–11:00", r)
        self.assertEqual([x["text"] for x in b[0]], ["Sí", "No", "🔁 Otro rato"])
        self.assertTrue(all(len(x["callback_data"].encode()) <= 64 for x in b[0]))
        self.assertEqual(len(comun.leer_json("bot-historial.json", [])[-1]["cambios"]), 1)
        for no in ("recoloca Álgebra a las 5", "pasa Álgebra a las 17:00", "reorganiza mi habitación"):
            self.assertFalse(bot.RECOLOCA.match(no), no)

    def test_el_resumen_lo_dice_un_dia_y_ya(self):
        self.assertEqual(resumen.parte_atras(datetime(2026, 12, 25, 8, 0)), ["", "🧩 Álgebra Lineal, bloque 1, se quedó sin hacer. /recolocar le busca sitio"])
        self.assertEqual(resumen.parte_atras(datetime(2026, 12, 26, 8, 0)), [])
        self.evs = [ev("2026-12-25 00:00", "2026-12-25 23:59", "Sin estudiar", todoElDia=True)]
        self.evs[0]["todoElDia"] = True
        self.assertEqual(resumen.parte_atras(datetime(2026, 12, 25, 8, 0)), [])


class Repasos(unittest.TestCase):
    def test_siempre_se_ve_otra_vez_antes_del_examen(self):
        hoy, examen, vistas = date(2027, 1, 2), date(2027, 1, 12), []
        with mock.patch.object(preguntas, "dias_al_examen", lambda a, h: (examen - h).days if h <= examen else None):
            d = hoy
            while d < examen:
                d = date.fromisoformat(preguntas.vuelve(3, "x", d))
                vistas.append(d.day)
        self.assertEqual(vistas, [8, 10, 11, 27])     # la víspera es la última; después, cuando toque
        with mock.patch.object(preguntas, "dias_al_examen", lambda a, h: None):
            self.assertEqual(preguntas.vuelve(3, "x", hoy), "2027-01-18")      # sin examen, los 16 días de siempre
        with mock.patch.object(agenda, "plazos", side_effect=OSError):
            self.assertIsNone(preguntas.dias_al_examen("x", hoy))


class RecienInstalado(unittest.TestCase):
    def test_lo_primero_que_se_guarda_crea_su_carpeta(self):
        """24 dic: sin estado/, el primer «Sí» de alguien nuevo reventaba. Lo sacó la demostración."""
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d)
        with mock.patch.object(cambios, "FICHERO", os.path.join(d, "a", "cambios.json")), mock.patch.object(preguntas, "BANCO", os.path.join(d, "b", "banco.json")), mock.patch.object(comun, "ESTADO", os.path.join(d, "c")):
            cambios.proponer({"que": "crear", "titulo": "Dentista", "fecha": "2026-12-28", "hora": "10:00"}, {}, T, lambda f: [])
            with preguntas.CANDADO:
                preguntas.guardar({"preguntas": []})
            comun.guardar_json("x.json", [])
            self.assertEqual(len(cambios.leer()), 1)

    def test_la_demostracion_funciona_entera(self):
        r = subprocess.run([sys.executable, os.path.join(RAIZ, "pruebas", "demo.py"), "--comprobar"], capture_output=True, text=True, timeout=90, env=dict(os.environ, URSA_SIN_APP="1"))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("Termodinámica, bloque 1", r.stdout)
        self.assertIn("sí: Movido ✅", r.stdout)


class Reinicio(unittest.TestCase):
    def test_el_bot_mira_todo_lo_que_carga(self):
        bot.version()
        self.assertLessEqual({"camino.py", "buzon.py", "organizador.py", "recolocar.py", "cambios.py", "bot.py"}, {os.path.basename(f) for f in bot._suyos})


if __name__ == "__main__":
    unittest.main()
