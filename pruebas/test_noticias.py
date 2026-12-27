# -*- coding: utf-8 -*-
"""El oso de las noticias (24 dic 2026): sin internet, con listas de mentira. Lo de fuera no se fía de nadie."""
import os
import shutil
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from email.utils import format_datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "panel"), os.path.join(RAIZ, "automaticas")]
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import noticias   # noqa: E402

T = datetime(2026, 12, 24, 9, 0)


def rss(*cosas):
    return ("<?xml version='1.0' encoding='utf-8'?><rss><channel><title>La casa</title>%s</channel></rss>" % "".join(
        "<item><title><![CDATA[%s]]></title><link><![CDATA[%s]]></link><pubDate>%s</pubDate></item>" % (q, u, format_datetime((T - timedelta(hours=h)).astimezone())) for q, u, h in cosas)).encode()


class Noticias(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        for p in (mock.patch.object(noticias, "ESTADO", self.dir), mock.patch.object(noticias.sesiones, "fichas", lambda: [])):
            p.start()
            self.addCleanup(p.stop)

    def leer(self, *cosas):
        return noticias.leer_lista(rss(*cosas), "Xataka", True, T)

    def poner(self, *cosas, **mas):
        noticias._guardar(dict({"cuando": "2026-12-24 08:00", "intento": "2026-12-24 08:00", "lista": self.leer(*cosas)}, **mas))

    def test_se_lee_limpia(self):
        l = self.leer(("Claude   estrena <b>algo</b> &amp;amp; más\n​", "https://a.es/1", 2))
        self.assertEqual((l[0]["titulo"], l[0]["url"], l[0]["fecha"]), ("Claude estrena algo & más", "https://a.es/1", "2026-12-24 07:00"))

    def test_lo_que_no_vale(self):
        self.assertEqual(self.leer(("Vieja", "https://a.es/1", 200), ("Del futuro", "https://a.es/2", -60), ("Trampa", "javascript:alert(1)", 1), ("Otra", 'https://a.es/"onclick', 1), ("", "https://a.es/3", 1)), [])
        for malo in (b"<!DOCTYPE x [<!ENTITY a 'b'>]><rss/>", b"no es xml", b"<rss>" + b"a" * noticias.TOPE_BYTES):
            with self.assertRaises(Exception):
                noticias.leer_lista(malo, "x", True, T)

    def test_atom_y_las_versiones(self):
        atom = b"""<feed xmlns="http://www.w3.org/2005/Atom"><entry><title>v2.1.9</title><updated>2026-12-24T03:55:01.123Z</updated><link rel="self" href="https://g.com/x"/>
            <link rel="alternate" href="https://g.com/9"/><content type="html">&lt;h2&gt;What's changed&lt;/h2&gt;&lt;li&gt;Hooks nuevos&lt;/li&gt;</content></entry>
            <entry><title>v2.1.8</title><updated>2026-12-23T03:55:01Z</updated><link href="https://g.com/8"/></entry></feed>"""
        l = noticias.leer_lista(atom, "Claude Code", False, T)
        self.assertEqual([(x["titulo"], x["url"]) for x in l], [("Claude Code 2.1.9: Hooks nuevos", "https://g.com/9")])      # solo la última

    def test_elige_lo_suyo_y_dice_por_que(self):
        self.poner(("Anthropic presenta otro Claude", "https://a.es/1", 3), ("Un volcán en Islandia", "https://a.es/2", 1), ("Las mejores ofertas en iPhone", "https://a.es/3", 1), ("Nuevas becas para estudiantes", "https://a.es/4", 5),
                   ("Lufthansa retira un avión de su programación", "https://a.es/5", 1), ("Steve Jobs y la IA", "https://a.es/6", 1))
        self.assertEqual([(x["tema"], x["porque"]) for x in noticias.elegidas(T, anda=set())][:2], [("claude", "lo usas cada día"), ("estudios", "te toca como estudiante")])
        self.assertEqual(len(noticias.elegidas(T, anda=set())), 3)
        self.assertGreater(noticias.puntua({"titulo": "Python 4", "fecha": "2026-12-24 08:00"}, T, {"codigo"})[0], noticias.puntua({"titulo": "Python 4", "fecha": "2026-12-24 08:00"}, T)[0])

    def test_lo_privado_no_cuenta_para_saber_en_que_anda(self):
        ms = int(T.timestamp() * 1000)
        f = lambda cwd, titulo: {"cwd": os.path.join(noticias.sesiones.DEV, cwd), "lastActivityAt": ms, "title": titulo, "sessionId": "x"}
        with mock.patch.object(noticias.sesiones, "fichas", lambda: [f("personal/mente", "iphone"), f("personal/salud", "un telescopio"), f("proyectos/x", "Un script en Python")]):
            self.assertEqual(noticias.en_que_anda(T), {"codigo"})

    def test_variadas(self):
        self.poner(*[("Claude hace la cosa número%d distinta%d" % (i, i), "https://a.es/%d" % i, i) for i in range(9)])
        self.assertEqual(len(noticias.elegidas(T, anda=set())), 3)      # tres de la misma casa, como mucho

    def test_las_de_la_manana_no_se_repiten(self):
        self.poner(("Claude aprende a dibujar", "https://a.es/1", 3), ("Claude aprende a cantar", "https://a.es/2", 4), ("Becas para estudiantes de Madrid", "https://a.es/3", 5))
        l = noticias.de_la_manana(T)
        self.assertEqual([x["url"] for x in l], ["https://a.es/1", "https://a.es/3"])      # de temas distintos
        noticias.mandadas([x["url"] for x in l], T)
        self.assertEqual([x["url"] for x in noticias.de_la_manana(T)], ["https://a.es/2"])

    def test_sin_internet_se_queda_lo_que_habia(self):
        self.poner(("Claude aprende a dibujar", "https://a.es/1", 3), mandadas={"https://a.es/9": "2026-12-23"})
        with mock.patch.object(noticias, "_baja", side_effect=OSError("sin red")):
            self.assertFalse(noticias.bajar(T))
        d = noticias.guardado()
        self.assertEqual((len(d["lista"]), d["cuando"], d["intento"], len(d["fallan"])), (1, "2026-12-24 08:00", "2026-12-24 09:00", len(noticias.FUENTES)))
        self.assertFalse(noticias.viejas(T + timedelta(hours=1)))
        self.assertTrue(noticias.viejas(T + timedelta(hours=5)))
        with mock.patch.object(noticias, "_baja", return_value=self.leer(("Claude", "https://a.es/7", 1))):
            self.assertTrue(noticias.bajar(T))
        self.assertEqual(noticias.guardado()["mandadas"], {"https://a.es/9": "2026-12-23"})      # lo ya mandado no se olvida

    def test_en_el_resumen(self):
        import resumen
        self.poner(("Claude & <compañía>", "https://a.es/1?a=1&b=2", 3))
        with mock.patch.dict(os.environ, {"URSA_NO_LANZAR": "1"}):
            l = resumen.parte_noticias(T)
        self.assertEqual(l[1], "🗞️ <b>Para ti</b>")
        self.assertIn('<a href="https://a.es/1?a=1&amp;b=2">Claude &amp;</a> <i>(Xataka; lo usas cada día)</i>', l[2])
        with mock.patch.object(resumen, "texto", return_value="\n".join(l)), mock.patch.object(resumen, "_mandar", return_value="enviado"):
            self.assertEqual(resumen.enviar(T), "enviado")
        self.assertIn("https://a.es/1?a=1&b=2", noticias.guardado()["mandadas"])
        noticias._guardar({})
        with mock.patch.dict(os.environ, {"URSA_NO_LANZAR": "1"}):
            self.assertEqual(resumen.parte_noticias(T), [])

    def test_a_claude_no_le_llegan(self):
        for f in ("automaticas/bot.py", "panel/organizador.py"):
            with open(os.path.join(RAIZ, f), encoding="utf-8") as x:
                self.assertNotIn("noticias", x.read().lower(), "un titular de fuera no entra en lo que lee Claude")


if __name__ == "__main__":
    unittest.main()
