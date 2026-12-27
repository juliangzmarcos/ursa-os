# -*- coding: utf-8 -*-
"""Practicar inglés (ingles.py y el bot): solo se corrige lo que ha escrito de verdad, y de ahí salen las tarjetas."""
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
import ingles  # noqa: E402

T = datetime(2027, 5, 11, 18, 0)
SALE = """That sounds great! Which lens did you use?

ARREGLO {"mal": "I have 20 years", "bien": "I am 20 years old", "por": "la edad va con «to be»"}
- `ARREGLO: {"mal": "yesterday I go", "bien": "yesterday I went", "por": "pasado"}`
ARREGLO {"mal": "esto no lo ha dicho", "bien": "nope", "por": ""}
ARREGLO {roto"""
DICE = "Hello! I have 20 years and Yesterday I go to the lab"


class Ingles(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.TemporaryDirectory()
        self.addCleanup(self.d.cleanup)
        p = mock.patch.object(ingles, "FICHERO", os.path.join(self.d.name, "estado", "ingles.json"))
        p.start()
        self.addCleanup(p.stop)

    def test_solo_lo_que_ha_escrito(self):
        texto, a = ingles.con_arreglos(SALE, DICE)
        self.assertEqual(texto, "That sounds great! Which lens did you use?")
        self.assertEqual([x["bien"] for x in a], ["I am 20 years old", "yesterday I went"])
        self.assertEqual(ingles.con_arreglos('Hi!\nARREGLO {"mal": "Hello", "bien": "hello", "por": ""}', "Hello")[1], [])       # una mayúscula no es un fallo
        self.assertEqual(ingles.con_arreglos('ARREGLO ["a"]\nARREGLO {"mal": 3}', "3"), ("", []))

    def test_las_tarjetas_salen_de_sus_fallos(self):
        self.assertEqual((ingles.cuantas(), ingles.baraja()["lista"]), (0, []))
        ingles.guardar([], T)
        self.assertFalse(os.path.exists(ingles.FICHERO))
        a = ingles.con_arreglos(SALE, DICE)[1]
        ingles.guardar(a, T)
        ingles.guardar([dict(a[0], mal="I have twenty years")], T)
        l = ingles.baraja()["lista"]
        self.assertEqual([(x["q"], x["di"]) for x in l], [("I have twenty years", "I am 20 years old"), ("yesterday I go", "yesterday I went")])  # lo que repite, primero
        self.assertEqual(l[0]["a"], "I am 20 years old · la edad va con «to be»")

    def test_en_la_conversacion(self):
        pedido = {}
        def llamar(ins, encargo, modelo, tope):
            pedido["ins"] = ins
            return SALE, None
        with mock.patch.object(comun, "ESTADO", self.d.name), mock.patch.object(conversacion, "llamar", llamar), mock.patch.object(conversacion, "contexto", lambda t, m=None: "nada"), \
                mock.patch.object(conversacion, "en_el_mac", lambda t: ""), mock.patch.object(bot, "contestar", side_effect=AssertionError("no son órdenes del bot")):
            r = bot.para_la_app(DICE, T, True)
            self.assertEqual(r["texto"], "That sounds great! Which lens did you use?")
            self.assertIn("MODO INGLÉS", pedido["ins"])
            x = comun.leer_json("bot-historial.json", [])[-1]
            self.assertEqual((x["ingles"], len(x["arreglos"]), x["el"]), (True, 2, DICE))
            conversacion.conversar("hola", T)
            self.assertNotIn("MODO INGLÉS", pedido["ins"])
            self.assertNotIn("ingles", comun.leer_json("bot-historial.json", [])[-1])


if __name__ == "__main__":
    unittest.main()
