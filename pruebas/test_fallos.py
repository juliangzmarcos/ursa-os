# -*- coding: utf-8 -*-
"""Cuando Claude no contesta (claude.py): por qué, dicho en cristiano, y que la app se entera para poder contestar con la IA del Mac."""
import os
import sys
import tempfile
import unittest
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for c in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, c))
import bot  # noqa: E402
import comun  # noqa: E402
import conversacion  # noqa: E402
import claude  # noqa: E402

T = datetime(2027, 5, 11, 18, 0)


class Fallos(unittest.TestCase):
    def test_por_que(self):
        casos = {"You've hit your session limit · resets 8:30pm (Europe/Madrid)": ("cupo", "vuelve a las 20:30"),
                 "You've hit your weekly limit · resets Dec 28 at 9am": ("cupo", "vuelve el 28 dic a las 9:00"),
                 "Claude AI usage limit reached|1790000000": ("cupo", "por ahora"),
                 "Invalid API key · Please run /login": ("sesion", "claude auth login"),
                 "API Error: Unable to connect to API (ENOTFOUND)": ("red", "internet"),
                 "algo raro": ("otro", "no ha podido")}
        for sale, (que, dice) in casos.items():
            f = claude.por_que(sale)
            self.assertEqual(f.que, que, sale)
            self.assertIn(dice, f)
        self.assertEqual([claude.cuando_vuelve("resets " + x) for x in ("12am", "12:15pm", "1:05am", "at 11pm", "Jan 3, 1pm", "pronto")],
                         [", vuelve a las 0:00", ", vuelve a las 12:15", ", vuelve a la 1:05", ", vuelve a las 23:00", ", vuelve el 3 ene a las 13:00", " por ahora"])

    def test_a_que_hora_vuelve_el_cupo(self):
        casos = {"You've hit your session limit · resets 8:30pm (Europe/Madrid)": "2027-05-11 20:31", "You've hit your session limit · resets 1am": "2027-05-12 01:01",
                 "You've hit your weekly limit · resets May 13 at 9am": "2027-05-13 09:01", "You've hit your weekly limit · resets Jan 3 at 9am": "2027-01-03 09:01",
                 "You've hit your session limit · resets 6pm": "2027-05-11 18:05", claude.por_que("You've hit your limit · resets 8pm"): "2027-05-11 20:01",
                 "You've hit your limit": "", "Can't reach the API server": "", "La tienda vuelve a las 17:00": ""}
        for sale, hora in casos.items():
            if "Jan" in sale:          # en diciembre, el 3 de enero es del año que viene
                self.assertEqual(claude.a_que_hora(sale, datetime(2026, 12, 30, 22, 30)), hora)
            else:
                self.assertEqual(claude.a_que_hora(sale, T), hora, sale)

    def test_la_app_se_entera_y_no_queda_en_la_conversacion(self):
        with tempfile.TemporaryDirectory() as d, mock.patch.object(comun, "ESTADO", d), mock.patch.object(conversacion, "contexto", lambda t, m=None: ""), \
                mock.patch.object(conversacion, "en_el_mac", lambda t: ""), mock.patch.object(conversacion, "llamar", lambda *a: (None, claude.por_que("You've hit your limit · resets 5pm"))):
            for ingles in (False, True):
                self.assertEqual(bot.para_la_app("¿Cómo lo ves, me da tiempo a todo?", T, ingles), {"texto": "🪫 Se ha acabado el cupo de Claude, vuelve a las 17:00.", "fallo": "cupo"})
            self.assertEqual(comun.leer_json("bot-historial.json", []), [])


if __name__ == "__main__":
    unittest.main()
