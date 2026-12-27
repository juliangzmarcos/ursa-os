# -*- coding: utf-8 -*-
"""
Pruebas de lo del 22 dic 2026: la bandeja «Te espera», el rato por área y el bot que contesta. Con fichas,
transcripciones y un Telegram de mentira: no mandan nada, no llaman a Claude ni tocan ficheros de verdad.
"""
import json
import os
import shutil
import sys
import tempfile
import unittest
from datetime import date, datetime, timedelta, timezone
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
import momento   # noqa: E402
import nucleo   # noqa: E402
import repasar   # noqa: E402
import acciones   # noqa: E402
import sesiones   # noqa: E402

AHORA = datetime(2026, 12, 22, 19, 0)
SID = "local_00000000-0000-0000-0000-%012d"


class ConCarpeta(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        for m, k, v in ((sesiones, "FICHAS", os.path.join(self.dir, "fichas")), (sesiones, "PROYECTOS", os.path.join(self.dir, "proy")),
                        (sesiones, "INDICE", os.path.join(self.dir, "indice.json")), (comun, "ESTADO", self.dir)):
            p = mock.patch.object(m, k, v)
            p.start()
            self.addCleanup(p.stop)
        os.makedirs(sesiones.FICHAS)
        os.makedirs(os.path.join(sesiones.PROYECTOS, "p"))

    def ficha(self, n, carpeta, pide="", dias=0, al_dia=True, **mas):
        d = {"sessionId": SID % n, "cwd": os.path.join(sesiones.DEV, carpeta), "title": "Sesión %d" % n, "isArchived": False, "postTurnSummaryFor": "u1" if al_dia else "viejo",
             "lastActivityAt": (AHORA - timedelta(days=dias)).timestamp() * 1000, "lastAssistantUuid": "u1",
             "postTurnSummary": {"needs_action": pide, "status_category": "blocked" if pide else "completed",
                                 "summarizes_uuid": "u1" if al_dia else "viejo"}}
        d.update(mas)
        with open(os.path.join(sesiones.FICHAS, "local_%d.json" % n), "w", encoding="utf-8") as f:
            json.dump(d, f)

    def linea(self, uuid, hora_utc, carpeta="universidad", modo="a", **mas):
        o = {"type": "user", "uuid": uuid, "timestamp": hora_utc, "origin": {"kind": "human"}, "cwd": os.path.join(sesiones.DEV, carpeta),
             "message": {"content": "hola"}}
        o.update(mas)
        with open(os.path.join(sesiones.PROYECTOS, "p", "s.jsonl"), modo, encoding="utf-8") as f:
            f.write(json.dumps(o) + "\n")


class Bandeja(ConCarpeta):
    def test_quien_espera_y_quien_se_archiva(self):
        self.ficha(1, "personal/coche", "unas fotos")
        self.ficha(2, "personal/deporte", dias=10)
        self.ficha(3, "universidad", "ya contestado", al_dia=False)
        self.ficha(4, "universidad", "algo", isArchived=True)
        self.ficha(5, "universidad", dias=0)
        b = sesiones.bandeja(AHORA)
        self.assertEqual([x["pide"] for x in b["esperan"]], ["unas fotos"])
        self.assertEqual([x["area"] for x in b["cerrables"]], ["deporte"])
        self.assertEqual(b["abiertas"], 4)

    def test_lo_privado(self):
        self.ficha(1, "personal/mente", "secreto")
        self.ficha(2, "personal/salud", "secreto")
        b = sesiones.bandeja(AHORA)
        self.assertNotIn("secreto", json.dumps(b))
        self.assertEqual([x["titulo"] for x in b["esperan"]], ["Salud"])
        self.assertIsNone(sesiones.enlace(SID % 1))
        self.assertTrue(sesiones.enlace(SID % 2))

    def test_si_ya_ha_contestado_no_espera(self):
        self.ficha(1, "universidad", "algo", turnOpenAt=1)
        self.assertEqual(sesiones.bandeja(AHORA)["esperan"], [])

    def test_fuera_del_mac_sin_detalle_donde_se_habla_de_todo(self):
        self.ficha(1, "personal", "secreto", title="Diario de hoy")
        self.ficha(2, "organizador", "secreto")
        self.ficha(3, "universidad", "mirar el extracto de CajaMía")
        self.ficha(4, "universidad", "la foto del ejercicio")
        f = sesiones.para_fuera(sesiones.bandeja(AHORA))
        t = json.dumps(f, ensure_ascii=False)
        for malo in ("secreto", "Diario", "CajaMía"):
            self.assertNotIn(malo, t)
        self.assertIn("la foto del ejercicio", t)

    def test_sin_la_app_de_claude_la_oficina_sale(self):
        o = sesiones.oficina(AHORA)
        self.assertEqual((sesiones.bandeja(AHORA)["esperan"], o["hoy"]), ([], []))
        self.assertEqual({m["estado"] for m in o["mesas"]}, {"vacia", "privada"})

    def test_si_la_app_cambia_no_revienta(self):
        self.ficha(1, "universidad", lastActivityAt="")
        self.assertIn("error", sesiones.bandeja(AHORA), "hay fichas y no se entiende ninguna")
        self.ficha(1, "universidad", postTurnSummary="raro")
        self.ficha(2, "universidad", lastActivityAt="raro")
        with open(os.path.join(sesiones.FICHAS, "local_9.json"), "w") as f:
            f.write("{a medias")
        self.assertEqual(sesiones.bandeja(AHORA)["esperan"], [])

    def test_el_panel_solo_abre_sesiones_que_existen(self):
        self.ficha(1, "universidad", "x")
        self.assertEqual(acciones.lanzar("sesion", {"ruta": SID % 1}), (True, "claude://claude.ai/epitaxy/" + SID % 1))
        for mala in (SID % 7, "../../x", "", None):
            self.assertFalse(acciones.lanzar("sesion", {"ruta": mala})[0])


class Actividad(ConCarpeta):
    @staticmethod
    def utc(h, m, dia=22):
        return datetime(2026, 12, dia, h, m).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")

    def test_ratos(self):
        self.assertEqual(sesiones.ratos([]), 0)
        self.assertEqual(sesiones.ratos([600]), 5)
        self.assertEqual(sesiones.ratos([600, 615, 630, 700]), 35)

    def test_la_madrugada_es_del_dia_anterior_y_mente_no_cuenta(self):
        self.linea("a", self.utc(23, 50, 21))
        self.linea("b", self.utc(0, 5))
        self.linea("c", self.utc(12, 0), "personal/mente")
        self.linea("d", self.utc(12, 0), "personal/diario")
        a = sesiones.actividad(date(2026, 12, 21), sesiones.actualizar(date(2026, 12, 22)))
        self.assertEqual((a["minutos"], a["ultimo"]), (15, "00:05"))
        self.assertEqual(sesiones.actividad(date(2026, 12, 22))["areas"], [])
        with open(sesiones.INDICE) as f:
            self.assertNotIn("mente", f.read())

    def test_lee_solo_lo_nuevo_y_no_cuenta_dos_veces(self):
        hoy = date(2026, 12, 22)
        self.linea("a", self.utc(10, 0))
        sesiones.actualizar(hoy)
        self.linea("a", self.utc(10, 0))                                     # copiado, como en una bifurcación
        self.linea("t", self.utc(10, 5), type="assistant", message={"id": "m", "usage": {"input_tokens": 3, "output_tokens": 4}})
        with open(os.path.join(sesiones.PROYECTOS, "p", "s.jsonl"), "a") as f:
            f.write('{"type": "user", "origin": {"kind": "human"}, "a medio')
        idx = sesiones.actualizar(hoy)
        self.assertEqual(len(idx["dias"]["2026-12-22"]["mensajes"]), 1)
        self.assertEqual(sesiones.tokens(hoy, idx)["hoy"], 7)
        self.linea("z", self.utc(11, 0), modo="w")                           # el fichero encoge: se lee desde el principio
        self.assertEqual(len(sesiones.actualizar(hoy)["dias"]["2026-12-22"]["mensajes"]), 2)

    def test_un_indice_roto_se_rehace(self):
        with open(sesiones.INDICE, "w") as f:
            f.write("[]")
        self.linea("a", self.utc(10, 0))
        self.assertEqual(sesiones.actividad(date(2026, 12, 22), sesiones.actualizar(date(2026, 12, 22)))["areas"][0]["mensajes"], 1)


class Titulos(unittest.TestCase):
    def test_las_notas_de_cambio_no_son_el_titulo(self):
        casos = {
            "🔀 **22 dic: el lunes no pudo ser; va hoy** · 🔭 **Telescopio: recoger el trípode** (pagado)": ("🔭", "Telescopio: recoger el trípode"),
            "🔀 **22 dic (con Leo): al mié 30** · 📚 🔀 **Movida el 2 dic: al lun 7** · 📚 **Lo de Noa** (x)": ("📚", "Lo de Noa"),
            "🔀 **22 dic: x** · **la tienda dice que llega** · 🔧 🔀 **Movida el 29** · **Montar la estantería.** Un **M6**": ("", "Montar la estantería"),
            "🔀 **22 dic: x** · **Movida el 3 oct** y **el 5 nov**: **sáb 9 a las 12:00**. 📸 **Foto del mes** — y": ("📸", "Foto del mes"),
            "🔁 **Si en marzo sigue sin llegar la beca:** ir a secretaría": ("🔁", "Si en marzo sigue sin llegar la beca"),
            "📝 **EXAMEN FINAL de Álgebra** — 60 %": ("📝", "EXAMEN FINAL de Álgebra"),
            "🔀 **22 dic: solo la nota**": ("🔀", "22 dic: solo la nota"),
        }
        for fila, esperado in casos.items():
            self.assertEqual(nucleo.titulo_de(fila), esperado)


class Repasar(unittest.TestCase):
    HOY = date(2026, 12, 22)
    MAPA = "\n".join(["| Estado | Tipo | Tema | Practicar | Cuánto cae |", "|---|---|---|---|---|",
                      "| 🟢 | **Fácil** | 1 | h1 | 20 dic · ✅ solo |",
                      "| 🟡 | ***Esquema*:** dibujar | 2 | Hoja 1 | **3 puntos, sale siempre** · 8 oct |",
                      "| 🔴 | **Raro** | 3 | h3 | Poco |",
                      "| ⬜ | **Medio** | 3 | h4 | ~5 de 15 · examen el 21 ene |"])

    def test_orden_y_datos(self):
        ts = repasar.tipos(self.MAPA, self.HOY)
        self.assertEqual([t["que"] for t in ts], ["Esquema", "Medio", "Raro", "Fácil"])
        self.assertEqual((ts[0]["practicar"], ts[0]["dias"]), ("Hoja 1", 75))
        self.assertIn("75 días", repasar.por_que(ts[0]))

    def test_lo_verde_vuelve_cuando_se_olvida(self):
        ver = lambda hoy: next(t["valor"] for t in repasar.tipos(self.MAPA, hoy) if t["que"] == "Fácil")
        self.assertGreater(ver(date(2027, 2, 20)), 3 * ver(self.HOY))

    def test_fechas_del_ano_pasado_y_raras(self):
        self.assertEqual(repasar.ultima_fecha("30 dic y 31 feb", date(2027, 1, 3)), date(2026, 12, 30))
        self.assertIsNone(repasar.ultima_fecha("sin fecha", self.HOY))
        self.assertIsNone(repasar.ultima_fecha("examen el 21 ene", self.HOY))
        self.assertEqual(repasar.peso("No ha caído en ningún parcial, 0,5 puntos"), 0.2)

    def test_hoy_toca(self):
        ex = [{"titulo": "B", "asignatura": "calculo", "dias": 60}, {"titulo": "A", "asignatura": "algebra-lineal", "dias": 24},
              {"titulo": "Guitarra", "asignatura": None, "dias": 6}]
        r = repasar.hoy_toca(ex, self.HOY, lambda a: self.MAPA, lambda a, h: None)
        self.assertEqual([x["examen"] for x in r], ["A"])
        self.assertEqual(repasar.hoy_toca(ex, self.HOY, lambda a: None, lambda a, h: None), [])

    def test_el_resumen_solo_lo_dice_con_bloque_de_estudio(self):
        import resumen
        with mock.patch.object(agenda, "calendario", lambda a, b: [{"tipo": "personal"}]):
            self.assertEqual(resumen.parte_estudio(self.HOY), [])


class Bot(ConCarpeta):
    YO = 42

    def setUp(self):
        super().setUp()
        self.mandado = []
        for p in (mock.patch.object(bot.telegram, "api", lambda m, d=None, timeout=30: self.mandado.append((m, d)) or {}),
                  mock.patch.object(bot.telegram, "chat_id", lambda: self.YO),
                  mock.patch.object(conversacion, "conversar", lambda q, t: ("claude: " + q, None)),
                  mock.patch.object(agenda, "calendario", lambda a, b: []),
                  mock.patch.dict(nucleo.RUTAS, {"captura": os.path.join(self.dir, "c.md"), "tareas": os.path.join(self.dir, "t.md"),
                                                "recordatorios": os.path.join(self.dir, "r.md"), "hoy": os.path.join(self.dir, "hoy.json")})):
            p.start()
            self.addCleanup(p.stop)
        with open(nucleo.RUTAS["tareas"], "w", encoding="utf-8") as f:
            f.write("| [ ] | 2026-12-22 | 18:30 | 🔭 **Recoger el trípode** | Personal | |\n"
                    "| [ ] | 2026-12-23 | — | 💊 **Salud: la pastilla** | Personal | |\n"
                    "| [ ] | 2026-12-23 | — | 💶 **Importar los gastos** | personal/economico | |\n")
        open(nucleo.RUTAS["recordatorios"], "w").close()

    def mensaje(self, texto, de=YO, chat=YO, tipo="private"):
        bot.atender({"message": {"from": {"id": de}, "chat": {"id": chat, "type": tipo}, "text": texto}}, self.YO)

    def test_solo_contesta_a_su_duenio(self):
        self.mensaje("/hoy", de=7, chat=7)
        self.mensaje("/hoy", chat=-100, tipo="group")
        self.mensaje("apunta hola", de=7)
        bot.atender({"callback_query": {"id": "1", "from": {"id": 7}, "message": {"chat": {"id": 7}}, "data": "e:voy"}}, self.YO)
        self.assertEqual(self.mandado, [])
        self.assertFalse(os.path.exists(nucleo.RUTAS["captura"]))

    def test_lo_de_datos_no_llama_a_claude(self):
        for q in ("¿qué hago ahora?", "/hoy", "/plazos", "/espera", "/dia", "/estudiar", "¿qué estudio?", "¿necesitas algo de mí?", "/loquesea", ""):
            self.assertNotIn("claude:", bot.contestar(q, AHORA)[0], q)
        self.assertIn("claude:", bot.contestar("¿qué hago si suspendo?", AHORA)[0])

    def test_ahora_da_lo_de_hoy_y_lo_de_economico_no_sale(self):
        self.assertIn("Recoger el trípode", respuestas.ahora(AHORA))
        todo = respuestas.plazos(AHORA)[0] + conversacion.contexto(AHORA)
        self.assertIn("pastilla", todo)
        self.assertNotIn("Importar los gastos", todo)

    def test_el_bucle_no_repite_ni_se_cae(self):
        """Dos mensajes, uno revienta: el otro se contesta, el offset avanza antes de atender y un corte de red no lo para."""
        m = lambda n, texto: {"update_id": n, "message": {"from": {"id": self.YO}, "chat": {"id": self.YO, "type": "private"}, "text": texto}}
        tandas = [bot.telegram.ErrorTelegram("sin conexión"), [m(5, "explota"), m(6, "/plazos")]]
        estado, pedidos = {"chat_id": self.YO}, []

        def api(metodo, d=None, timeout=30):
            if metodo != "getUpdates":
                if metodo == "sendMessage":
                    self.mandado.append(d["text"])
                return {}
            pedidos.append(d["offset"])
            if not tandas:
                raise KeyboardInterrupt
            x = tandas.pop(0)
            if isinstance(x, Exception):
                raise x
            return x

        def pregunta(q, t):
            self.assertEqual(estado["offset"], 6)
            raise RuntimeError("bum")
        with mock.patch.object(bot.telegram, "api", api), mock.patch.object(bot.telegram, "leer_estado", lambda: dict(estado)), \
                mock.patch.object(bot.telegram, "guardar_estado", estado.update), mock.patch.object(conversacion, "conversar", pregunta), \
                mock.patch.object(bot.time, "sleep"), mock.patch.object(comun, "log"):
            with self.assertRaises(KeyboardInterrupt):
                bot.escuchar()
        self.assertEqual(pedidos, [0, 0, 7])
        self.assertIn("Algo ha fallado", self.mandado[0])
        self.assertEqual(len(self.mandado), 2)

    def borrador(self, *lista):
        comun.guardar_json("borrador-2026-12-22.json", {"fecha": "2026-12-22", "lista": list(lista)})

    def test_en_el_bot_sale_lo_de_salud_y_no_el_dinero(self):
        self.borrador({"titulo": "Gotas de los ojos", "por": "a las 14:00"}, {"titulo": "Mirar lo de CajaMía", "por": "extracto de julio"})
        cita = {"inicio": "2026-12-22 20:00", "fin": "2026-12-22 21:00", "titulo_corto": "Fisioterapeuta", "lugar": "Hospital", "tipo": "personal"}
        with mock.patch.object(agenda, "calendario", lambda a, b: [cita]):
            todo = respuestas.hoy(AHORA) + respuestas.ahora(AHORA) + conversacion.contexto(AHORA)
        for sale in ("Gotas", "Fisio", "Algo personal"):
            self.assertIn(sale, todo)
        for malo in ("CajaMía", "extracto"):
            self.assertNotIn(malo, todo)
        self.assertFalse(nucleo.delicado("Banco de ejercicios de Álgebra"))

    def test_el_resumen_solo_tapa_mente_y_el_diario(self):
        tapa = lambda x: nucleo.tapar(x, solo_mente=True)["titulo"].startswith("Algo personal")
        for t in ("Gotas de los ojos", "Importar el extracto del banco", "Fisioterapeuta a las 10"):
            self.assertFalse(tapa({"titulo": t}), t)
        self.assertFalse(tapa({"titulo": "Ordenar gastos", "privada": True, "de_mente": False}))
        for x in ({"titulo": "Hablar de lo de mente/"}, {"titulo": "Releer mi diario"}, {"titulo": "Una cosa", "de_mente": True}):
            self.assertTrue(tapa(x), x)

    def test_una_opcion_se_enciende_el_dia_que_toca(self):
        for v, dia, sale in (("2027-01-01", date(2026, 12, 31), False), ("2027-01-01", date(2027, 1, 1), True), (True, date(2026, 12, 23), True),
                             ("si", date(2027, 1, 1), False), (1, date(2027, 1, 1), False)):
            comun.guardar_json("bot.json", {"empujon": v})
            self.assertIs(comun.opciones(dia)["empujon"], sale, (v, dia))
            self.assertIs(comun.opciones(dia)["marcar"], False)

    def test_sin_calendario_no_dice_que_estas_libre(self):
        with mock.patch.object(agenda, "calendario", lambda a, b: {"error": "x"}):
            self.assertNotIn("Nada en el calendario", respuestas.hoy(AHORA))
            for r in (respuestas.hoy(AHORA), respuestas.ahora(AHORA)):
                self.assertIn("No puedo leer el Calendario", r)
            self.assertIn("NO SE HA PODIDO LEER", conversacion.contexto(AHORA))

    def test_lo_de_manana_no_se_da_por_pasado(self):
        self.assertIsNone(respuestas._hora_en("Vence mañana a las 10:00"))
        self.assertEqual(respuestas._hora_en("Hoy a las 19:00"), 1140)

    def test_el_borrador_lleva_botones_y_quita_lo_hecho(self):
        with open(nucleo.RUTAS["tareas"], "a", encoding="utf-8") as f:
            f.write("| [x] | 2026-12-22 | 10:00 | 📦 **Devolver libro biblioteca** | Personal | |\n")
        self.borrador({"titulo": "Recoger el trípode en la tienda"}, {"titulo": "Devolver el libro de la biblioteca"}, {"titulo": "Otra cosa distinta"})
        o = momento.hoy_por_orden(AHORA, {}, [], None, None, None)
        self.assertEqual([x["titulo"] for x in o["lista"]], ["Recoger el trípode en la tienda", "Otra cosa distinta"])
        self.assertEqual(o["lista"][0]["hecho"]["fichero"], "tareas")

    def test_apuntar_largo_no_pierde_nada(self):
        respuestas.apuntar(" ".join("palabra%d" % i for i in range(150)))
        with open(nucleo.RUTAS["captura"], encoding="utf-8") as f:
            t = f.read()
        self.assertTrue(all("palabra%d" % i in t for i in range(150)))
        self.assertIsNone(bot.APUNTA.match("captura de pantalla: ¿cómo se hace?"))
        self.assertTrue(bot.APUNTA.match("captura: x") and bot.APUNTA.match("/captura x"))

    def test_no_pisa_el_chat_si_telegram_json_no_se_lee(self):
        with mock.patch.object(bot.telegram, "leer_estado", lambda: {}), mock.patch.object(bot.telegram, "guardar_estado") as g:
            self.assertRaises(bot.telegram.ErrorTelegram, bot.guardar_offset, 3)
            g.assert_not_called()

    def test_apuntar(self):
        self.mensaje("Apúntame comprar pilas")
        with open(nucleo.RUTAS["captura"], encoding="utf-8") as f:
            self.assertIn("comprar pilas", f.read())
        self.assertIn("Qué apunto", bot.contestar("/apunta", AHORA)[0])

    def test_marcar_esta_apagado_hasta_que_lo_encienda(self):
        self.assertIsNone(respuestas.plazos(AHORA)[1])
        with mock.patch("hecho.marcar") as m:
            q = {"id": "1", "data": "h:t:" + "a" * 12}
            bot.pulsado(q)
            m.assert_not_called()
            comun.guardar_json("bot.json", {"marcar": True})
            m.return_value = (True, {"titulo": "x", "id": "b" * 12})
            bot.pulsado(q)
            m.assert_called_once_with("tareas", "a" * 12)
        for f in respuestas.plazos(AHORA)[1]:
            for b in f:
                self.assertRegex(b["callback_data"], r"^h:[rt]:[0-9a-f]{12}$")

    def test_empujon(self):
        ev = {"inicio": "2026-12-22 18:40", "fin": "2026-12-22 20:00", "tipo": "estudio", "titulo_corto": "Álgebra"}
        toca = lambda ya=(), activo=False, t=AHORA, e=ev: propone.toca_empujon(t, [e], list(ya), lambda d: activo)
        self.assertTrue(toca())
        self.assertIsNone(toca(activo=True))
        self.assertIsNone(toca(ya=[{"clave": toca()["clave"], "cuando": "2026-12-22 18:55"}]))
        self.assertIsNone(toca(ya=[{"cuando": "2026-12-22 10:00"}, {"cuando": "2026-12-22 12:00"}]))
        self.assertIsNone(toca(t=AHORA + timedelta(minutes=40)))
        self.assertIsNone(toca(e=dict(ev, tipo="personal")))


class Preguntar(ConCarpeta):
    def test_claude_va_sin_herramientas(self):
        with mock.patch.object(conversacion, "contexto", lambda t, m=None: "DATOS"), mock.patch.object(bot.subprocess, "run") as run:
            run.return_value = mock.Mock(returncode=0, stdout="Sí <3", stderr="")
            self.assertEqual(conversacion.preguntar("¿puedo?", AHORA), "Sí &lt;3")
            orden = run.call_args[0][0]
            self.assertEqual(orden[orden.index("--tools") + 1], "")
            self.assertIn("--strict-mcp-config", orden)
            self.assertEqual(run.call_args[1]["env"]["CLAUDE_CODE_DISABLE_AUTO_MEMORY"], "1")
            self.assertEqual(os.listdir(run.call_args[1]["cwd"]), [])
            self.assertNotIn("¿puedo?", " ".join(orden))          # la pregunta va por la entrada, no por la orden
            run.return_value = mock.Mock(returncode=1, stdout="", stderr="OAuth session expired")
            self.assertIn("claude auth login", conversacion.preguntar("x", AHORA))


if __name__ == "__main__":
    unittest.main()
