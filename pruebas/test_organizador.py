# -*- coding: utf-8 -*-
"""Pruebas de «una sola conversación» (24 dic 2026): lo del Mac llega al chat y lo del chat, al Mac. Con una sesión de mentira."""
import io
import json
import os
import sys
import unittest
from datetime import datetime, timedelta, timezone
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from test_conversacion import ConCarpeta, conversacion, sesiones   # noqa: E402
os.environ.setdefault("URSA_CONFIG", os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import organizador   # noqa: E402
import nucleo   # noqa: E402

T = datetime(2026, 12, 24, 19, 0)


def utc(t):
    return t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")


class UnaConversacion(ConCarpeta):
    def setUp(self):
        super().setUp()
        p = mock.patch.object(organizador, "ESTADO", self.dir)
        p.start()
        self.addCleanup(p.stop)
        self.ruta = os.path.join(self.dir, "s.jsonl")
        self.n = 0

    def dice(self, quien, texto, hace=1, **mas):
        self.n += 1
        o = {"uuid": "u%d" % self.n, "timestamp": utc(T - timedelta(hours=hace)), "type": quien}
        o.update({"origin": {"kind": "human"}, "message": {"content": texto}} if quien == "user" else {"message": {"content": [{"type": "text", "text": texto}]}})
        o.update(mas)
        with open(self.ruta, "a", encoding="utf-8") as f:
            f.write(json.dumps(o, ensure_ascii=False, separators=(",", ":")) + "\n")

    def charla(self, *lineas):
        with open(os.path.join(self.dir, "bot-historial.json"), "w", encoding="utf-8") as f:
            json.dump([{"cuando": (T - timedelta(hours=h)).isoformat(), "el": el, "yo": yo, "cambios": c} for h, el, yo, c in lineas], f)

    def test_del_mac_al_chat(self):
        self.dice("user", "esto es de hace una semana", hace=170)
        self.dice("user", "el **sábado** ceno con Leo <system-reminder>nada</system-reminder>", hace=5)
        self.dice("assistant", "Voy a mirarlo", hace=5)
        self.dice("assistant", "Anotado: el sábado, cena.", hace=5)
        self.dice("user", "un subagente", hace=4, isSidechain=True)
        r = organizador.lo_hablado(T, self.ruta)
        self.assertEqual([(x["el"], x["yo"]) for x in r], [("el sábado ceno con Leo", "Anotado: el sábado, cena.")])

    def test_lo_privado_no_sale_del_mac(self):
        self.dice("user", "mira el extracto de CajaMía")
        self.dice("assistant", "Has gastado 40 €")
        self.dice("user", "¿qué toca?")
        self.dice("assistant", "Lo tienes en mente/promesas.md")
        self.dice("user", "¿y mañana?")
        self.dice("assistant", "Programación a las 11:30")
        self.assertEqual([x["el"] for x in organizador.lo_hablado(T, self.ruta)], ["¿y mañana?"])

    def test_solo_las_ultimas_y_sin_reventar(self):
        with open(self.ruta, "w", encoding="utf-8") as f:
            f.write('{"timestamp": roto "human"\n[]\n')
        for i in range(12):
            self.dice("user", "mensaje %d" % i)
        self.assertEqual(len(organizador.lo_hablado(T, self.ruta)), organizador.VUELTAS)
        self.assertEqual(organizador.lo_hablado(T, os.path.join(self.dir, "no-existe")), [])
        self.assertEqual(organizador.lo_hablado(T), [], "sin sesión apuntada, nada")

    def test_del_chat_al_mac_una_sola_vez(self):
        with open(os.path.join(self.dir, "cambios.json"), "w", encoding="utf-8") as f:
            json.dump([{"id": "a1", "texto": "Cine: sáb 26, 18:00", "estado": "hecho"}, {"id": "a2", "texto": "Gimnasio: dom 27", "estado": "propuesto"}], f)
        self.charla((40, "muy viejo", "sí", []), (3, "ponme cine", "Puedo ponerlo a las 18:00", ["a1", "a2"]))
        s = organizador.lo_nuevo("sesion-1", T)
        self.assertIn("ponme cine", s)
        self.assertIn("Cine: sáb 26, 18:00. dijo que sí: ya está hecho", s)
        self.assertIn("Gimnasio: dom 27. aún no ha contestado", s)
        self.assertNotIn("muy viejo", s)
        self.assertEqual(organizador.lo_nuevo("sesion-1", T), "", "ya lo ha visto")
        self.assertIn("ponme cine", organizador.lo_nuevo("sesion-2", T), "otra sesión, no")
        self.charla((3, "ponme cine", "Puedo", []), (1, "¿y mañana?", "Programación", []))
        self.assertNotIn("cine", organizador.lo_nuevo("sesion-1", T), "solo lo nuevo")

    def test_el_gancho(self):
        self.charla((0.1, "hola", "¡hola!", []))
        def gancho(entra, **entorno):
            with mock.patch.dict(os.environ, dict({"URSA_AUTOMATICA": ""}, **entorno)), mock.patch("sys.stdin", io.StringIO(entra)), mock.patch("sys.stdout", io.StringIO()) as sale, \
                    mock.patch.object(organizador, "datetime", mock.Mock(now=lambda: T)):
                self.assertEqual(organizador.main(), 0)
                return sale.getvalue()
        self.assertEqual(gancho('{"session_id": "abcdefgh-1"}', URSA_AUTOMATICA="1"), "", "en las tareas, callado")
        self.assertEqual(gancho("no es json"), "")
        self.assertEqual(gancho('{"session_id": "../../x"}'), "")
        self.assertIn("hola", gancho('{"session_id": "abcdefgh-1"}'))

    def test_llega_a_claude(self):
        visto = {}
        def llamar(instrucciones, encargo, modelo, tope):
            visto["e"] = encargo
            return "Vale", None
        self.dice("user", "el sábado ceno con Leo")
        with mock.patch.object(conversacion, "llamar", llamar), mock.patch.object(conversacion, "contexto", lambda t, m=None: "nada"), mock.patch.object(organizador, "_transcripcion", lambda: self.ruta):
            conversacion.conversar("¿qué hago el sábado?", T)
        self.assertIn("LO ÚLTIMO EN VUESTRA SESIÓN DEL MAC", visto["e"])
        self.assertIn("ceno con Leo", visto["e"])
        with mock.patch.object(conversacion, "llamar", llamar), mock.patch.object(conversacion, "contexto", lambda t, m=None: "nada"), mock.patch.object(organizador, "lo_hablado", side_effect=ValueError("formato nuevo")):
            self.assertIn("Vale", conversacion.conversar("hola", T)[0], "si la app cambia el formato, el chat sigue")

    def test_areas(self):
        with mock.patch.object(sesiones, "DEV", self.dir):
            for c, que in (("universidad", "Estudia por la mañana"), ("personal/salud", "No sale"), ("personal/mente", "Ni de broma")):
                os.makedirs(os.path.join(self.dir, c))
                with open(os.path.join(self.dir, c, "organizador.md"), "w", encoding="utf-8") as f:
                    f.write("# x\n## Dónde mirar\n- a\n## Ten en cuenta\n- %s\n- Otra\n## Reglas\n- b\n" % que)
            self.assertEqual(organizador.areas(nucleo.delicado), ["universidad: Estudia por la mañana", "universidad: Otra"])


if __name__ == "__main__":
    unittest.main()
