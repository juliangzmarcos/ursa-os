# -*- coding: utf-8 -*-
"""
Pruebas de lo que cambia hablando (24 dic 2026): Claude propone, cambios.py lo comprueba y solo se hace con su «Sí».
Con un calendario, unas listas y un Claude de mentira.
"""
import json
import os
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
os.environ["URSA_CLAUDE"] = "/usr/bin/false"

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import bot        # noqa: E402
import comun  # noqa: E402
import conversacion  # noqa: E402
import respuestas  # noqa: E402
import cambios    # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import repasar   # noqa: E402
import vida   # noqa: E402
import hecho      # noqa: E402

AHORA = datetime(2026, 12, 24, 10, 0)


def ev(ini, fin, titulo, cal="Universidad", **k):
    return dict({"inicio": ini, "fin": fin, "titulo": titulo, "titulo_corto": titulo, "calendario": cal, "todoElDia": False, "repite": False,
                 "lugar": "", "tipo": "estudio" if cal == "Universidad" else "personal"}, **k)


PASO1 = ev("2026-12-26 11:00", "2026-12-26 13:30", "📚 Álgebra, paso 1: vectores y rectas (2 h 30)")
PASO2 = ev("2026-12-26 17:30", "2026-12-26 19:30", "📚 Álgebra, paso 2: planos (2 h)")


class Base(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.nov = os.path.join(self.dir, "novedades.md")
        with open(self.nov, "w", encoding="utf-8") as f:
            f.write("# Buzón\n\n## Novedades\n- [x] algo de antes\n")
        self.cal = mock.Mock(return_value=(True, "ok"))
        for p in (mock.patch.object(cambios, "FICHERO", os.path.join(self.dir, "cambios.json")), mock.patch.object(cambios, "NOVEDADES", self.nov),
                  mock.patch.object(cambios, "_calendario", self.cal), mock.patch.object(comun, "ESTADO", self.dir), mock.patch.object(comun, "log")):
            p.start()
            self.addCleanup(p.stop)

    def propone(self, d, mapa=None, evs=(PASO1, PASO2)):
        return cambios.proponer(d, mapa or {"E1": PASO1}, AHORA, lambda f: list(evs))

    def novedades(self):
        with open(self.nov, encoding="utf-8") as f:
            return f.read()


class Mover(Base):
    def test_lo_dice_claro_y_no_hace_nada_hasta_el_si(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-26", "hora": "9:00"})
        self.assertEqual(c["texto"], "Álgebra, paso 1: sáb 26, 11:00–13:30 → sáb 26, 9:00–11:30")
        self.assertEqual(c["aviso"], "")          # no choca consigo mismo
        self.cal.assert_not_called()
        self.assertEqual(cambios.hacer(c["id"], AHORA), (True, "Movido ✅"))
        self.cal.assert_called_once_with("mover", "2026-12-26 11:00", PASO1["titulo"], "2026-12-26 09:00")
        self.assertIn("**Álgebra, paso 1** pasa del sáb 26 dic, 11:00 al sáb 26 dic, 9:00", self.novedades())
        self.assertIn("plan-finales.md", self.novedades())
        self.assertFalse(cambios.hacer(c["id"], AHORA)[0])       # dos toques, un cambio
        self.assertEqual(self.cal.call_count, 1)

    def test_deshacer_lo_deja_como_estaba(self):
        antes = self.novedades()
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "17:00"})
        self.assertFalse(cambios.deshacer(c["id"])[0])           # aún no se ha hecho
        cambios.hacer(c["id"], AHORA)
        self.assertTrue(cambios.deshacer(c["id"])[0])
        self.assertEqual(self.cal.call_args[0], ("mover", "2026-12-27 17:00", PASO1["titulo"], "2026-12-26 11:00"))
        self.assertEqual(self.novedades(), antes)

    def test_avisa_si_choca(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-26", "hora": "17:00"})
        self.assertEqual(c["aviso"], "A esa hora tienes Álgebra, paso 2 (17:30).")

    def test_un_rato_de_estudio_se_mueve_aunque_haya_pasado_su_hora(self):
        x = lambda ini, tipo="estudio", cal="Universidad": {"inicio": ini, "tipo": tipo, "calendario": cal, "titulo": "X"}
        t = datetime(2026, 12, 24, 17, 30)
        self.assertTrue(cambios.se_mueve(x("2026-12-24 16:30"), t))
        self.assertTrue(cambios.se_mueve(x("2026-12-24 16:30"), datetime(2026, 12, 25, 1, 0)))      # de madrugada, aún es su hoy
        self.assertFalse(cambios.se_mueve(x("2026-12-23 16:30"), t))
        self.assertFalse(cambios.se_mueve(x("2026-12-24 16:30", "personal", "Personal"), t))
        self.assertFalse(cambios.se_mueve(x("2026-12-24 16:30", "estudio", "Clases"), t))

    def test_lo_que_no_se_mueve(self):
        no = [ev("2026-12-26 09:00", "2026-12-26 10:30", "Álgebra Lineal", "Clases"), dict(PASO1, repite=True), dict(PASO1, todoElDia=True),
              ev("2027-01-18 09:00", "2027-01-18 11:00", "📝 EXAMEN final de Óptica"), ev("2026-12-23 08:00", "2026-12-23 09:00", "📚 Ya pasó")]
        for x in no:
            with self.assertRaises(cambios.No):
                self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "10:00"}, {"E1": x})
        for d in ({"fecha": "2026-12-23", "hora": "10:00"}, {"fecha": "2026-12-32", "hora": "10:00"}, {"fecha": "mañana", "hora": "10:00"},
                  {"fecha": "2026-12-26"}, {"fecha": "2026-12-26", "hora": "11:00"}, {"fecha": "2028-01-01", "hora": "10:00"}):
            with self.assertRaises(cambios.No):
                self.propone(dict(d, que="mover", evento="E1"))
        self.assertEqual(cambios.leer(), [])

    def test_si_el_calendario_falla_no_se_da_por_hecho(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "17:00"})
        self.cal.return_value = (False, "ya no está donde estaba")
        self.assertEqual(cambios.hacer(c["id"], AHORA), (False, "No he podido: ya no está donde estaba."))
        self.assertEqual(cambios.uno(c["id"])["estado"], "propuesto")
        self.assertNotIn("pasa del", self.novedades())

    def test_un_si_de_ayer_no_vale(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "17:00"})
        self.assertFalse(cambios.hacer(c["id"], AHORA + timedelta(days=1))[0])
        self.cal.assert_not_called()


class CrearYHecho(Base):
    def test_crear(self):
        c = self.propone({"que": "crear", "titulo": "Cine", "fecha": "2026-12-26", "hora": "18:00", "minutos": 120, "calendario": "Personal"})
        self.assertEqual((c["texto"], c["aviso"]), ("Cine: sáb 26, 18:00–20:00", "A esa hora tienes Álgebra, paso 2 (17:30)."))
        self.assertEqual(cambios.hacer(c["id"], AHORA)[1], "Puesto ✅")
        self.cal.assert_called_once_with("crear", "2026-12-26 18:00", 120, "Cine", "Personal")
        self.assertTrue(cambios.deshacer(c["id"])[0])
        self.assertEqual(self.cal.call_args[0], ("quitar", "2026-12-26 18:00", "Cine"))
        with self.assertRaises(cambios.No):
            self.propone({"que": "crear", "titulo": "Cine", "fecha": "2026-12-26", "hora": "18:00", "calendario": "Clases"})

    def test_hecho(self):
        c = self.propone({"que": "hecho", "tarea": "T1"}, {"T1": {"titulo": "Maleta", "fichero": "tareas", "id": "a" * 12}})
        with mock.patch.object(hecho, "marcar", return_value=(True, {"id": "b" * 12})) as m, mock.patch.object(hecho, "deshacer", return_value=(True, {})) as d:
            self.assertTrue(cambios.hacer(c["id"], AHORA)[0])
            m.assert_called_once_with("tareas", "a" * 12)
            self.assertTrue(cambios.deshacer(c["id"])[0])
            d.assert_called_once_with("tareas", "b" * 12)
        self.assertNotIn("Maleta", self.novedades())

    def test_no_lo_deja_quieto(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "17:00"})
        self.assertTrue(cambios.dejar(c["id"])[0])
        self.assertFalse(cambios.hacer(c["id"], AHORA)[0])
        self.cal.assert_not_called()


class Recordar(Base):
    def test_suena_en_el_iphone_y_se_deshace(self):
        with mock.patch.object(nucleo, "ejecutar", side_effect=["Creado en Recordatorios: Llamar a Leo · x", "Borrado: Recordatorios | Llamar a Leo", "ERROR: 0 pendientes contienen"]) as ej:
            c = self.propone({"que": "recordar", "titulo": "Llamar a  Leo", "fecha": "2026-12-25", "hora": "9:30", "lista": "UrsaOS"})
            self.assertEqual((c["texto"], c["lista"], ej.call_count), ("Llamar a Leo: mañana, 9:30", "Recordatorios", 0))
            self.assertEqual(cambios.hacer(c["id"], AHORA), (True, "Te lo recordaré ✅"))
            self.assertEqual(ej.call_args[0][0][-4:], ["crear", "Recordatorios", "Llamar a Leo", "2026-12-25 09:30"])
            self.assertEqual(cambios.deshacer(c["id"]), (True, "Deshecho: está como antes"))
            self.assertEqual(ej.call_args[0][0][-3:], ["borrar", "Llamar a Leo", "2026-12-25 09:30"])
        self.assertEqual(self.novedades(), "# Buzón\n\n## Novedades\n- [x] algo de antes\n")      # para mañana es una alarma: sin línea

    def test_si_es_para_mas_adelante_lo_sabe_el_organizador(self):
        with mock.patch.object(nucleo, "ejecutar", return_value="Creado en Universidad: x"):
            c = self.propone({"que": "recordar", "titulo": "Pedir la revisión", "fecha": "2027-01-20", "hora": "10:00", "lista": "Universidad"})
            cambios.hacer(c["id"], AHORA)
        self.assertIn("· universidad · (pedido en la app y confirmado) recordatorio nuevo: **Pedir la revisión**, mié 20 ene, 10:00", self.novedades())

    def test_si_falla_no_se_da_por_hecho(self):
        with mock.patch.object(nucleo, "ejecutar", return_value=None):
            c = self.propone({"que": "recordar", "titulo": "Algo", "fecha": "2026-12-25", "hora": "9:30"})
            self.assertFalse(cambios.hacer(c["id"], AHORA)[0])
        self.assertEqual(cambios.uno(c["id"])["estado"], "propuesto")

    def test_lo_de_cada_dia_no_se_cierra(self):
        with self.assertRaises(cambios.No):
            self.propone({"que": "hecho", "tarea": "T1"}, {"T1": {"titulo": "Casa: regar las plantas, cada día hasta ~2027-01-20", "fichero": "tareas", "id": "a" * 12}})


class DeMadrugada(Base):
    def test_dice_el_dia_y_no_manana(self):
        t = datetime(2026, 12, 24, 0, 36)
        dice = lambda f: cambios.proponer({"que": "crear", "titulo": "Cine", "fecha": f, "hora": "18:00"}, {}, t, lambda d: [])["texto"]
        self.assertEqual((dice("2026-12-24"), dice("2026-12-25")), ("Cine: jue 24, 18:00–19:00", "Cine: vie 25, 18:00–19:00"))

    def test_claude_lo_sabe(self):
        def ctx(t):
            with mock.patch.object(respuestas, "eventos", lambda t, n: []), mock.patch.object(respuestas, "del_dia", lambda t: ([], {"lista": []}, [])), mock.patch.object(vida, "tareas", lambda h: {"lista": []}), \
                    mock.patch.object(bot.sesiones, "bandeja", lambda t: {"esperan": [], "cerrables": []}), mock.patch.object(repasar, "hoy_toca", lambda e, h: []):
                return conversacion.contexto(t)
        self.assertIn("cuando dice «mañana» es jue 2026-12-24", ctx(datetime(2026, 12, 24, 0, 36)))
        self.assertIn("«Hoy» es jue 2026-12-24 y «mañana», vie 2026-12-25", ctx(AHORA))


class VariosALaVez(Base):
    DOS = [{"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "10:00"}, {"que": "mover", "evento": "E2", "fecha": "2026-12-27", "hora": "12:00"}]

    def dos(self, pide=None, evs=(PASO1, PASO2)):
        cs = []
        for d in pide or self.DOS:
            cs.append(cambios.proponer(d, {"E1": PASO1, "E2": PASO2}, AHORA, lambda f: list(evs), cs))
        return cs

    def test_cuentan_unos_con_otros(self):
        a, b = self.dos()                                                                    # 10:00–12:30 y 12:00–14:00: se pisan
        self.assertEqual((a["aviso"], b["aviso"]), ("", "A esa hora tienes Álgebra, paso 1 (10:00)."))
        a, b = self.dos([dict(self.DOS[0], fecha="2026-12-26", hora="17:30"), dict(self.DOS[1], fecha="2026-12-26", hora="11:00")])
        self.assertEqual(b["aviso"], "")                                                     # cambiarse el sitio: el paso 1 ya no está ahí

    def test_si_a_todo_y_deshacer(self):
        ids = ".".join(c["id"] for c in self.dos())
        self.assertEqual([(ok, i) for _, ok, i in cambios.varios(ids, "si", AHORA)], [(True, "Movido ✅")] * 2)
        self.assertEqual([(ok, i) for _, ok, i in cambios.varios(ids, "deshacer", AHORA)], [(True, "Deshecho: está como antes")] * 2)
        self.assertEqual([x[0][2] for x in self.cal.call_args_list], [PASO1["titulo"], PASO2["titulo"], PASO2["titulo"], PASO1["titulo"]])      # al revés
        self.assertNotIn("Álgebra", self.novedades())


class Conversacion(Base):
    def habla(self, sale, texto="pasa Álgebra a las 5", mapa=None):
        def ctx(t, m=None):
            m.update(mapa or {"E1": PASO1})
            return "DATOS"
        with mock.patch.object(conversacion, "contexto", ctx), mock.patch.object(conversacion, "llamar", return_value=(sale, None)) as ll, \
                mock.patch.object(agenda, "calendario", lambda a, b: [PASO1]), mock.patch.object(nucleo, "refrescar_curso"), \
                mock.patch.object(bot, "respuesta_escrita", return_value=None):
            return bot.charlar(texto, AHORA), ll

    def historial(self):
        with open(os.path.join(self.dir, "bot-historial.json"), encoding="utf-8") as f:
            return json.load(f)

    def test_propone_con_botones_y_lo_recuerda(self):
        (r, b), _ = self.habla('¡Claro! Te la dejo por la tarde.\nCAMBIO {"que": "mover", "evento": "E1", "fecha": "2026-12-26", "hora": "17:00"}')
        self.assertNotIn("CAMBIO", r)
        self.assertIn("<b>Álgebra, paso 1: sáb 26, 11:00–13:30 → sáb 26, 17:00–19:30</b>", r)
        cid = b[0][0]["callback_data"][4:]
        self.assertEqual([x["callback_data"] for x in b[0]], ["c:s:" + cid, "c:n:" + cid])
        self.assertEqual((self.historial()[-1]["yo"], self.historial()[-1]["cambios"]), ("¡Claro! Te la dejo por la tarde.", [cid]))
        cambios.dejar(cid)
        _, ll = self.habla("Vale", "mejor a las 6")
        self.assertIn("Dijo que no", ll.call_args[0][1])          # sabe qué propuso y qué contestó

    def test_no_dice_hecho_antes_de_tiempo(self):
        for dice, queda in (("Hecho 💪 El sábado te va bien.", "El sábado te va bien."), ("¡Listo! quedaría a las 17:00", "Quedaría a las 17:00"), ("Hecho.", "A ver si es esto:"),
                            ("Puedo pasarlo a las 17:00", "Puedo pasarlo a las 17:00")):
            (r, _), _ = self.habla(dice + '\nCAMBIO {"que": "mover", "evento": "E1", "fecha": "2026-12-26", "hora": "17:00"}')
            self.assertTrue(r.startswith(queda), r)

    def test_si_no_se_puede_lo_explica_sin_botones(self):
        (r, b), _ = self.habla('Te lo muevo.\nCAMBIO {"que": "mover", "evento": "E9", "fecha": "2026-12-26", "hora": "17:00"}')
        self.assertIsNone(b)
        self.assertIn("con el organizador", r)
        for raro in ('Vale.\nCAMBIO {"que": }', "Vale.\nCAMBIO mover el lunes"):
            (r, b), _ = self.habla(raro)
            self.assertIsNone(b)
            self.assertNotIn("CAMBIO", r)

    def test_los_botones_de_telegram(self):
        c = self.propone({"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "17:00"})
        dichos = []
        with mock.patch.object(bot.telegram, "api"), mock.patch.object(bot, "quitar_botones"), mock.patch.object(nucleo, "ahora", lambda: AHORA), \
                mock.patch.object(comun, "mandar", lambda txt, b=None: dichos.append((txt.split("\n")[0], b and b[0][0]["callback_data"]))):
            for que in ("s", "s", "d"):
                bot.pulsado({"id": "1", "data": "c:%s:%s" % (que, c["id"])})
        self.assertEqual(dichos, [("Movido ✅", "c:d:" + c["id"]), ("Eso ya está hecho 👌", None), ("Deshecho: está como antes", None)])
        self.assertEqual(self.cal.call_count, 2)

    def test_dos_a_la_vez_por_telegram(self):
        (r, b), _ = self.habla("Los dos al domingo.\n" + "\n".join("CAMBIO " + json.dumps(d) for d in VariosALaVez.DOS) + '\nCAMBIO {"que": "mover", "evento": "E9", "fecha": "2026-12-27", "hora": "12:00"}',
                               mapa={"E1": PASO1, "E2": PASO2})
        self.assertEqual((r.count("🔀"), r.count("con el organizador"), b[0][0]["text"]), (2, 1, "Sí a todo"))
        self.assertLessEqual(len(b[0][0]["callback_data"]), 64)                               # el tope de Telegram
        ids, dichos = b[0][0]["callback_data"][4:], []
        self.assertEqual(self.historial()[-1]["cambios"], ids.split("."))
        self.cal.side_effect = [(True, "ok"), (False, "ya no está donde estaba")]
        with mock.patch.object(bot.telegram, "api"), mock.patch.object(bot, "quitar_botones"), mock.patch.object(nucleo, "ahora", lambda: AHORA), \
                mock.patch.object(comun, "mandar", lambda txt, b=None: dichos.append((txt, b and b[0][0]["callback_data"]))):
            bot.pulsado({"id": "1", "data": "c:s:" + ids})
        self.assertIn("Movido ✅\nÁlgebra, paso 1", dichos[0][0])
        self.assertIn("No he podido: ya no está donde estaba.\nÁlgebra, paso 2", dichos[0][0])
        self.assertEqual(dichos[0][1], "c:d:" + ids.split(".")[0])                            # solo se deshace lo que se hizo

    def test_para_la_app(self):
        with mock.patch.object(conversacion, "contexto", lambda t, m=None: m.update(E1=PASO1) or "D"), mock.patch.object(agenda, "calendario", lambda a, b: []), \
                mock.patch.object(nucleo, "refrescar_curso"), mock.patch.object(bot, "respuesta_escrita", return_value=None), \
                mock.patch.object(conversacion, "llamar", return_value=('Al domingo <3\nCAMBIO {"que": "mover", "evento": "E1", "fecha": "2026-12-27", "hora": "10:00"}', None)):
            r = bot.para_la_app("pásala al domingo", AHORA)
        self.assertEqual((r["texto"], r["cambios"]), ("Al domingo <3", [cambios.leer()[-1]["id"]]))

    def test_lo_que_no_pasa_por_claude_tambien_queda(self):
        with mock.patch.object(respuestas, "hoy", lambda t: "📅 <b>Hoy</b> nada"), mock.patch.object(nucleo, "refrescar_curso"), \
                mock.patch.object(bot, "respuesta_escrita", return_value=None):
            bot.charlar("/hoy", AHORA)
            bot.charlar("ayuda", AHORA)
        self.assertEqual([(x["el"], x["yo"]) for x in self.historial()], [("/hoy", "📅 Hoy nada")])

    def test_solo_marca_lo_que_se_puede_tocar(self):
        mapa, clase = {}, ev("2026-12-25 09:00", "2026-12-25 10:30", "Álgebra Lineal", "Clases")
        with mock.patch.object(respuestas, "eventos", lambda t, n: [clase, PASO1]), mock.patch.object(respuestas, "del_dia", lambda t: ([], {"lista": []}, [])), \
                mock.patch.object(vida, "tareas", lambda h: {"lista": [{"titulo": "Maleta", "fecha": "2026-12-24", "area": "Personal", "id": "a" * 12, "privada": False},
                                                                      {"titulo": "Secreta", "fecha": "", "area": "Personal", "id": "c" * 12, "privada": True}]}), \
                mock.patch.object(bot.sesiones, "bandeja", lambda t: {"esperan": [], "cerrables": []}), mock.patch.object(repasar, "hoy_toca", lambda e, h: []):
            txt = conversacion.contexto(AHORA, mapa)
        self.assertEqual(sorted(mapa), ["E1", "T1"])
        self.assertIs(mapa["E1"], PASO1)
        self.assertEqual(mapa["T1"]["fichero"], "tareas")
        self.assertIn("[E1] sáb 2026-12-26 11:00-13:30", txt)
        self.assertNotIn("Secreta", txt)


if __name__ == "__main__":
    unittest.main()
