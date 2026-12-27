# -*- coding: utf-8 -*-
"""
Pruebas de las notas de voz y del /test del bot (23 dic 2026). Con un Telegram, un Whisper y un Claude de mentira: no mandan
nada, no transcriben ni tocan ficheros de verdad.
"""
import json
import os
import random
import shutil
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"      # que ninguna prueba llame a Claude de verdad (24 dic)

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import bot        # noqa: E402
import comun  # noqa: E402
import conversacion  # noqa: E402
import propone  # noqa: E402
import respuestas  # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import preguntas  # noqa: E402
import voz        # noqa: E402

AHORA = datetime(2026, 12, 23, 10, 0)
HOY = AHORA.date()
YO = 42
A = "algebra-lineal"


def una(n, asig=A, **k):
    return dict({"id": "%08x" % n, "asig": asig, "fichero": "chapter-5-eigen.md", "enunciado": "Statement %d <b>" % n, "codigo": "", "donde": "§ %d" % n,
                 "opciones": ["TRUE", "FALSE"], "bien": 1, "porque": "Porque sí & ya", "caja": 0, "toca": "", "veces": 0, "fallos": 0}, **k)


class Base(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.api = []
        apuntes = os.path.join(self.dir, "curso", A, "apuntes")
        os.makedirs(apuntes)
        with open(os.path.join(self.dir, "curso", A, "estudio.md"), "w", encoding="utf-8") as f:
            f.write("# Mapa\n## 🎯 El final\nCae V/F, V/F y verdadero o falso.\n## Chapter 5 — Eigen · 🔴→🟡 (10 oct: 🔴)\n## Chapter 7 — SVD · ⬜\n")
        for n in (5, 7):
            with open(os.path.join(apuntes, "chapter-%d-x.md" % n), "w", encoding="utf-8") as f:
                f.write("cabecera con fechas\n## 1. Uno\n" + "a" * 5000 + "\n## Lo que viene\nnada\n## 2. Dos\n" + "b" * 5000)
        open(os.path.join(apuntes, "vocabulario.md"), "w").close()
        for p in (mock.patch.object(comun, "ESTADO", self.dir), mock.patch.object(preguntas, "BANCO", os.path.join(self.dir, "preguntas.json")),
                  mock.patch.object(nucleo, "CUATRI", os.path.join(self.dir, "curso")), mock.patch.object(nucleo, "refrescar_curso", lambda: None),
                  mock.patch.object(nucleo, "ahora", lambda: AHORA), mock.patch.object(bot.telegram, "chat_id", lambda: YO),
                  mock.patch.object(bot.telegram, "api", lambda m, d=None, timeout=30: self.api.append((m, d)) or {}),
                  mock.patch.object(preguntas, "asignaturas", lambda h: [(A, "Álgebra Lineal"), ("programacion", "Programación")]),
                  mock.patch.object(conversacion, "conversar", lambda q, t: ("claude: " + q, None)), mock.patch.object(comun, "log"),
                  mock.patch.dict(nucleo.RUTAS, {"captura": os.path.join(self.dir, "c.md")})):
            p.start()
            self.addCleanup(p.stop)

    def banco(self, *ps):
        preguntas.guardar({"preguntas": list(ps), "tandas": {}, "dia": {}, "sesion": None})

    def la(self, pid):
        return next(p for p in preguntas.leer()["preguntas"] if p["id"] == pid)

    def puesta(self):
        s = preguntas.leer()["sesion"]
        return s["ids"][s["i"]]

    def textos(self):
        return [d["text"] for m, d in self.api if m == "sendMessage"]

    def capturado(self):
        with open(nucleo.RUTAS["captura"], encoding="utf-8") as f:
            return f.read()

    def toca(self, dato):
        bot.atender({"callback_query": {"id": "1", "from": {"id": YO}, "message": {"message_id": 9, "chat": {"id": YO}}, "data": dato}}, YO)


class Test(Base):
    def test_un_test_entero(self):
        self.banco(*[una(n) for n in range(10)])
        texto, botones = bot.contestar("/test álgebra", AHORA)
        self.assertIn("1 de 3", texto)
        self.assertIn("&lt;b&gt;", texto)
        a = self.puesta()
        self.toca("t:r:%s:1" % a)                       # bien y lo sabía
        self.assertIn("¿Sabías el porqué?", self.textos()[-1])
        self.toca("t:s:%s:1" % a)
        b = self.puesta()
        self.toca("t:r:%s:1" % b)                       # bien, pero inventado
        self.toca("t:s:%s:0" % b)
        c = self.puesta()
        self.toca("t:r:%s:0" % c)                       # mal
        self.assertIn("Es <b>FALSE</b>", self.textos()[-1])
        self.toca("t:s:%s:2" % c)
        self.assertIn("1 de 3 sabiendo", self.textos()[-1])
        manana = (HOY + timedelta(days=1)).isoformat()
        self.assertEqual((self.la(a)["toca"], self.la(a)["fallos"]), ((HOY + timedelta(days=3)).isoformat(), 0))
        for x in (b, c):
            self.assertEqual((self.la(x)["toca"], self.la(x)["fallos"], self.la(x)["caja"]), (manana, 1, 0))
        self.assertEqual({p["id"] for p in preguntas.fallos(A)}, {b, c})

    def test_un_boton_viejo_o_repetido_no_hace_nada(self):
        self.banco(*[una(n) for n in range(10)])
        bot.contestar("/test algebra", AHORA)
        a = self.puesta()
        self.toca("t:s:%s:1" % a)                       # sin haber contestado
        self.toca("t:r:%s:0" % a)
        self.toca("t:r:%s:1" % a)                       # otra vez la misma
        self.toca("t:r:ffffffff:0")
        self.toca("t:r:%s:9" % a)
        self.assertEqual((self.la(a)["veces"], self.la(a)["fallos"]), (1, 1))
        self.assertEqual(len(self.textos()), 1)

    def test_la_que_esta_mal_hecha_sale_y_no_cuenta(self):
        self.banco(una(1), una(2), una(3))
        with mock.patch.object(bot, "tanda", lambda *a: True):
            bot.contestar("/test algebra", AHORA)
        a = self.puesta()
        self.toca("t:r:%s:0" % a)
        self.toca("t:x:%s:0" % a)
        self.assertIn("1 de 2", self.textos()[-1])
        self.assertNotIn(a, [p["id"] for p in preguntas.de(preguntas.leer(), A) + preguntas.fallos()])

    def test_contestar_escribiendo(self):
        self.banco(*[una(n) for n in range(10)])
        bot.contestar("test de álgebra", AHORA)
        self.assertIn("¡Bien!", bot.contestar("Falso.", AHORA)[0])
        self.assertEqual(bot.contestar("falso", AHORA)[0], "claude: falso")     # ya contestada: no la da por buena otra vez

    def test_sin_test_una_letra_es_una_pregunta_normal(self):
        self.assertEqual(bot.contestar("b", AHORA)[0], "claude: b")

    def test_que_frases_piden_un_test(self):
        with mock.patch.object(bot, "test", lambda c, t: ("TEST %s" % c, None)):
            for q in ("/test", "test", "hazme un test", "Hazme un test de Álgebra.", "/test programación", "otro test"):
                self.assertIn("TEST", bot.contestar(q, AHORA)[0], q)
            for q in ("¿cuándo es el test de álgebra?", "test 2 de álgebra, qué saqué", "test de embarazo", "preguntas que le hago a la profe"):
                self.assertIn("claude", bot.contestar(q, AHORA)[0], q)

    def test_lo_fallado_vuelve_antes_y_nada_se_repite_el_mismo_dia(self):
        ayer, luego = "2026-12-22", "2026-12-30"
        ps = [una(1, veces=2, fallos=2, toca=ayer), una(2, veces=1, fallos=1, toca=ayer), una(3, veces=1, fallos=0, toca=ayer),
              una(4, veces=1, toca=luego, vista=HOY.isoformat())] + [una(n) for n in range(5, 9)]
        ids = {p["id"] for p in preguntas.escoger(ps, HOY)}
        self.assertLess({"00000001", "00000002"}, ids)
        self.assertEqual(len(ids), 3)
        self.assertEqual(preguntas.escoger([ps[3]], HOY), [])

    def test_sin_preguntas_las_prepara_y_las_manda(self):
        hechos = []

        def preparar(asig, llamar, hoy):
            hechos.append(asig)
            self.banco(una(1), una(2), una(3))
            return 3

        class Ya:
            def __init__(self, target, daemon):
                self.start = target
        with mock.patch.object(preguntas, "preparar", preparar), mock.patch.object(bot.threading, "Thread", Ya):
            self.assertIn("apuntes", bot.contestar("/test algebra", AHORA)[0])
        self.assertEqual(hechos, [A])
        self.assertIn("1 de 3", self.textos()[-1])
        self.assertEqual(bot.PREPARANDO, set())


class Proponer(Base):
    def ev(self, titulo, a="", b="", dia="2026-12-23"):
        return {"titulo_corto": titulo, "todoElDia": not a, "inicio": "%s %s" % (dia, a or "00:00"), "fin": "%s %s" % (dia, b or "23:59"), "tipo": "x"}

    def test_cuando_propone(self):
        t = AHORA.replace(hour=13)
        si = lambda t=t, d=None, evs=(), hecho=False: propone.toca_proponer(t, d or {}, evs if evs is None else list(evs), hecho)
        self.assertTrue(si())
        self.assertTrue(si(evs=[self.ev("🚆 Pirineos"), self.ev("Comer", "14:00", "15:00")]))
        self.assertFalse(si(t=t.replace(hour=9)))
        self.assertFalse(si(t=t.replace(hour=21)))
        self.assertFalse(si(hecho=True))
        self.assertFalse(si(evs=None))                                              # sin poder leer el calendario, callado
        for x in (self.ev("🎄 Sin estudiar (día libre)"), self.ev("🎸 EXAMEN PRÁCTICO de guitarra"), self.ev("Clase", "12:30", "14:00"),
                  self.ev("Clase", "13:05", "14:00"), self.ev("📝 EXAMEN FINAL de Álgebra", "16:00", "20:00")):
            self.assertFalse(si(evs=[x]), x["titulo_corto"])

    def test_una_vez_al_dia_y_luego_una_mas(self):
        t, hoy = AHORA.replace(hour=15), HOY.isoformat()
        self.assertFalse(propone.toca_proponer(t, {"fecha": hoy, "luego": ""}, [], False))
        self.assertFalse(propone.toca_proponer(t, {"fecha": hoy, "luego": "15:30"}, [], False))
        self.assertTrue(propone.toca_proponer(t, {"fecha": hoy, "luego": "14:50"}, [], False))
        self.assertTrue(propone.toca_proponer(t, {"fecha": "2026-12-22", "sin_contestar": 2}, [], False))
        self.assertFalse(propone.toca_proponer(t, {"fecha": "2026-12-22", "sin_contestar": 3}, [], False))
        self.assertTrue(propone.toca_proponer(t, {"fecha": "2026-12-20", "sin_contestar": 3}, [], False))

    def propone(self, hora, lista=()):
        with mock.patch.object(respuestas, "eventos", lambda t, dias=1: []), mock.patch.object(respuestas, "del_dia", lambda t: (list(lista), {}, [])), \
                mock.patch.object(preguntas, "cual_proponer", lambda h: (A, "Álgebra Lineal", 23)):
            propone.proponer_test(AHORA.replace(hour=hora))
        return len(self.textos())

    def test_de_principio_a_fin(self):
        self.banco(*[una(n) for n in range(10)])
        self.assertEqual(self.propone(11), 0)
        self.assertEqual(self.propone(12, [{"titulo": "Sin estudio hoy (toca descansar)"}]), 0)
        self.assertEqual(self.propone(12), 1)
        self.assertIn("El final es en 23 días", self.textos()[-1])
        self.assertEqual(self.propone(13), 1)
        with mock.patch.object(nucleo, "ahora", lambda: AHORA.replace(hour=13)):
            self.toca("t:l:0")
        self.assertEqual(self.propone(14), 2)                                       # solo el «Vale, en un par de horas»
        self.assertEqual(self.propone(15), 3)
        ultimo = [d for m, d in self.api if m == "sendMessage"][-1]["reply_markup"]["inline_keyboard"][0]
        self.assertEqual([b["text"] for b in ultimo], ["Venga 💪", "Hoy no"])          # el segundo ya no deja «Luego»
        self.toca(ultimo[0]["callback_data"])
        self.assertIn("1 de 3", self.textos()[-1])
        self.toca("t:r:%s:1" % self.puesta())
        n = len(self.textos())
        self.assertEqual(self.propone(18), n)

    def test_van_rotando(self):
        ex = [{"asignatura": A, "dias": 5, "titulo": "x"}, {"asignatura": "programacion", "dias": 9, "titulo": "y"}]
        with mock.patch.object(agenda, "plazos", lambda h: {}), mock.patch.object(agenda, "examenes", lambda p, h: ex), \
                mock.patch.dict(nucleo.ASIGNATURAS, {A: "Álgebra", "programacion": "Programación"}):
            self.assertEqual(preguntas.cual_proponer(HOY)[0], A)
            self.banco(una(1, vista="2026-12-22"))
            self.assertEqual(preguntas.cual_proponer(HOY)[0], "programacion")
            ex[:] = [{"asignatura": A, "dias": 0, "titulo": "hoy"}]
            self.assertIsNone(preguntas.cual_proponer(HOY))


class Ayuda(Base):
    def test_pedirla_con_palabras(self):
        for q in ("ayuda", "Comandos", "¿qué comandos hay?", "dime todos los comandos que hay", "¿Qué puedes hacer?", "¿qué sabes hacer?", "/ayuda", "/start", "menú",
                  "¿qué te puedo pedir?"):
            self.assertIs(bot.contestar(bot.de_viva_voz(q), AHORA)[0], bot.AYUDA, q)
        for q in ("ayuda con el ejercicio 3", "¿qué puedes hacer si suspendo?"):
            self.assertIn("claude:", bot.contestar(q, AHORA)[0], q)

    def test_estan_todos(self):
        for c, _ in bot.MENU:
            if c != "ayuda":
                self.assertIn("/%s " % c, bot.AYUDA)


class Donde(Base):
    def test_a_quien_se_lo_pido(self):
        for q, n in (("¿Dónde pido lo del gimnasio?", "deporte"), ("¿a quién le pido que me explique un ejercicio?", "universidad"),
                     ("¿dónde pregunto por las vitaminas?", "salud"), ("oye, ¿dónde va lo del seguro del coche?", "coche"),
                     ("¿en qué carpeta hablo de los gastos del mes?", "economico"), ("/donde cambiar el panel", "ursa-os"),
                     ("¿dónde pido lo de Álgebra?", "universidad"), ("¿A quién le cuento cómo me siento?", "mente"),
                     ("¿dónde pido que me organice la semana?", "organizador"), ("¿dónde pido que me arregles el CV?", "laboral"), ("¿dónde cuento lo de la cita?", "organizador")):
            r = bot.contestar(bot.de_viva_voz(q), AHORA)[0]
            self.assertIn("<b>%s</b>" % n, r, q)
            self.assertNotIn("claude:", r)

    def test_si_no_esta_claro_a_claude(self):
        for q in ("¿dónde pido lo de la tarta?", "¿dónde pido un plan de estudio y de gimnasio?"):
            self.assertIn("claude:", bot.contestar(q, AHORA)[0], q)

    def test_no_se_lleva_otras_preguntas(self):
        for q in ("¿dónde es el examen de Álgebra?", "¿dónde hago el examen?", "¿dónde he quedado?", "¿quién da Álgebra?", "¿dónde va el tren?"):
            self.assertEqual(bot.contestar(q, AHORA)[0], "claude: " + q, q)

    def test_el_mapa_entero(self):
        r = bot.contestar("/donde", AHORA)[0]
        for _, n, carpeta, _, _ in respuestas.MESAS:
            self.assertIn(n, r)


class Tandas(Base):
    def tanda(self, responde, preguntas_=None):
        ps = preguntas_ or [{"enunciado": "If A is square then number %d" % n, "opciones": ["TRUE", "FALSE"], "bien": n % 2, "porque": "por el teorema %d" % n, "donde": "§ 1"} for n in range(4)]
        vistos = []

        def llamar(instrucciones, encargo, tope):
            vistos.append(encargo)
            return "Aquí van:\n" + json.dumps(ps) if instrucciones == preguntas.ESCRIBE else responde
        return preguntas.preparar(A, llamar, HOY, random.Random(1)), vistos

    def test_solo_se_quedan_las_que_coinciden(self):
        n, vistos = self.tanda(json.dumps([{"n": 1, "bien": 0, "clara": True}, {"n": 2, "bien": 0, "clara": True}, {"n": 3, "bien": 0, "clara": False}]))
        self.assertEqual(n, 1)
        self.assertNotIn("teorema", vistos[1])                 # quien corrige no ve la solución
        self.assertIn("aaaa", vistos[0] + "aaaa")
        self.assertIn("chapter-5", vistos[0])                  # el 🟡 antes que el ⬜
        self.assertNotIn("cabecera con fechas", vistos[0])

    def test_si_claude_falla_no_se_rompe_y_cuenta_en_el_tope(self):
        for _ in range(preguntas.TANDAS_DIA + 3):
            self.assertEqual(preguntas.preparar(A, lambda *a: None, HOY), 0)
        d = preguntas.leer()
        self.assertEqual(d["dia"]["tandas"], preguntas.TANDAS_DIA)
        self.assertEqual(sum(d["tandas"].values()), preguntas.TANDAS_DIA)
        self.assertEqual(len(d["tandas"]), 4)                  # y va cambiando de trozo

    def test_las_mal_formadas_fuera(self):
        ok = {"enunciado": "A long enough question", "opciones": ["1", "2", "3", "4"], "bien": 2, "porque": "una razón de verdad"}
        self.assertTrue(preguntas.valida(ok))
        for k, v in (("bien", 4), ("bien", True), ("bien", "2"), ("opciones", ["1", "1", "2"]), ("opciones", ["sí", "no"]), ("opciones", "x"),
                     ("opciones", ["x" * 200, "2", "3", "4"]), ("enunciado", ""), ("porque", ""), ("enunciado", "Compute \\frac{1}{2} now")):
            self.assertIsNone(preguntas.valida(dict(ok, **{k: v})), (k, v))

    def test_un_banco_roto_se_aparta_y_no_se_pisa(self):
        with open(preguntas.BANCO, "w") as f:
            f.write("{roto")
        self.assertEqual(preguntas.leer()["preguntas"], [])
        self.assertTrue(os.path.exists(preguntas.BANCO + ".roto"))

    def test_los_apuntes_de_verdad_dan_trozos(self):
        self.assertEqual(preguntas.formato("El examen: tipo test"), "opciones")
        self.assertEqual(preguntas.formato(preguntas.estudio(A)), "vf")
        self.assertEqual(preguntas.estado_de("chapter-5-x.md", preguntas.estudio(A)), "🟡")
        self.assertEqual(preguntas.estado_de("units-2-4-x.md", "## Units 2–4 — P · 🔴"), "🔴")


class Voz(Base):
    def nota(self, dicho, dura=5):
        with mock.patch.object(bot.telegram, "bajar", lambda f, r, tope=0: open(r, "w").close()), mock.patch.object(bot, "transcribir", lambda r: dicho):
            bot.atender({"message": {"from": {"id": YO}, "chat": {"id": YO, "type": "private"}, "voice": {"file_id": "x", "duration": dura}}}, YO)

    def test_apunta_hablando(self):
        self.nota("Oye, apúntame que se me ha ocurrido una idea.")
        self.assertTrue(self.capturado().strip().endswith("· se me ha ocurrido una idea."))
        self.assertIn("«Oye, apúntame", self.textos()[-1])

    def test_una_pregunta_se_contesta_y_se_puede_apuntar(self):
        self.nota("¿Qué tengo el lunes?")
        self.assertIn("claude: ¿Qué tengo el lunes?", self.textos()[-1])
        b = [d for m, d in self.api if m == "sendMessage"][-1]["reply_markup"]["inline_keyboard"][0][0]
        self.toca(b["callback_data"])
        self.assertIn("Qué tengo el lunes", self.capturado())

    def test_una_idea_larga_no_va_a_claude_sin_preguntar(self):
        self.nota("me gustaría que la aplicación " + "hiciera cosas " * 40)
        self.assertNotIn("claude:", self.textos()[-1])
        botones = [d for m, d in self.api if m == "sendMessage"][-1]["reply_markup"]["inline_keyboard"][0]
        self.assertEqual(len(botones), 2)
        self.toca(botones[0]["callback_data"])
        self.assertEqual(self.capturado().count("hiciera"), 40)               # entera, aunque sea larga

    def test_silencio_fallo_y_larguisima(self):
        for dicho, dura, sale in (("", 5, "No he oído"), (None, 5, "No he podido"), ("x", 9999, "larguísima")):
            self.nota(dicho, dura)
            self.assertIn(sale, self.textos()[-1])

    def test_otro_no_puede_mandar_notas(self):
        with mock.patch.object(bot, "transcribir") as tr:
            bot.atender({"message": {"from": {"id": 7}, "chat": {"id": 7, "type": "private"}, "voice": {"file_id": "x"}}}, YO)
            tr.assert_not_called()
        self.assertEqual(self.api, [])

    def test_lo_que_whisper_se_inventa(self):
        for x in ("Gracias por ver el video.", " Subtítulos realizados por la comunidad de Amara.org", "Suscríbete al canal!"):
            self.assertEqual(voz.limpiar(x), "")
        self.assertEqual(voz.limpiar(" Gracias por avisar. "), "Gracias por avisar.")
        self.assertTrue(voz.es_eco("¿Qué tengo hoy? Recuérdame llamar mañana. Hazme un test de Álgebra."))
        for x in ("Hazme un test de Álgebra.", "Apunta que tengo que repasar lo de los planos antes del final de Álgebra, y comprar pilas"):
            self.assertFalse(voz.es_eco(x), x)

    def test_bajar_no_ensena_el_token(self):
        import urllib.error
        real = bot.telegram.bajar
        with mock.patch.object(bot.telegram, "token", lambda: "SECRETO"), mock.patch.object(bot.telegram, "api", lambda m, d: {"file_path": "voice/a.oga"}), \
                mock.patch.object(bot.telegram.urllib.request, "urlopen", side_effect=urllib.error.URLError("https://x/SECRETO")):
            with self.assertRaises(bot.telegram.ErrorTelegram) as c:
                real("x", os.path.join(self.dir, "n"))
        self.assertNotIn("SECRETO", str(c.exception))


if __name__ == "__main__":
    unittest.main()
