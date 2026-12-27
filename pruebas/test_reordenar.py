# -*- coding: utf-8 -*-
"""
Pruebas del orden de «Hoy» a lo largo del día (25 dic 2026): lo nuevo entra solo, «Reordenar» no pierde ni inventa nada, y lo privado no sale.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from datetime import datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import agenda      # noqa: E402
import camino      # noqa: E402
import claude      # noqa: E402
import config      # noqa: E402
import momento     # noqa: E402
import nucleo      # noqa: E402
import nuevo       # noqa: E402
import reordenar   # noqa: E402

T = datetime(2027, 5, 12, 11, 0)
HOY = "2027-05-12"
ASIG, NOMBRE = config.C["asignaturas"][0][:2]
CABEZA = "| ✓ | Fecha | Hora | Qué | Dónde | Aviso |\n|---|---|---|---|---|---|\n"


def fila(que, fecha=HOY, hora="", donde="Casa", marca=" "):
    return "| [%s] | %s | %s | %s | %s | ⏰ |\n" % (marca, fecha, hora, que, donde)


class Base(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        rutas = {k: os.path.join(self.d, f) for k, f in (("hoy", "hoy.json"), ("recordatorios", "recordatorios.md"), ("tareas", "tareas.md"))}
        self.evs, self.bloques = [], []
        for quien, que, valor in ((nuevo, "RUTA", os.path.join(self.d, "vistas.json")), (agenda, "calendario", lambda a, b: self.evs),
                                  (camino, "todo", lambda *a, **k: {"bloques": self.bloques})):
            m = mock.patch.object(quien, que, valor)
            m.start()
            self.addCleanup(m.stop)
        m = mock.patch.dict(nucleo.RUTAS, rutas)
        m.start()
        self.addCleanup(m.stop)
        self.pon("recordatorios.md", CABEZA + fila("📦 Entregar la práctica de lentes", hora="23:59"))
        self.pon("tareas.md", CABEZA + fila("Pedir el espejo del telescopio"))
        self.pon("borrador-%s.json" % HOY, {"fecha": HOY, "lista": [{"titulo": "%s, bloque 2: redes" % NOMBRE, "por": "10:00, 90 min", "tipo": "estudio", "etiqueta": NOMBRE},
                                                                   {"titulo": "Entregar la práctica de lentes", "por": "Antes de las 23:59", "tipo": "plazo", "etiqueta": "Hoy"}]})

    def pon(self, f, x):
        r = os.path.join(self.d, f)
        with open(r, "w", encoding="utf-8") as h:
            h.write(x if isinstance(x, str) else json.dumps(x, ensure_ascii=False))
        return r

    def fecha(self, f, t):
        os.utime(os.path.join(self.d, f), (time.mktime(t.timetuple()),) * 2)

    def orden(self, t=T):
        pl = agenda.plazos(t.date())
        return momento.hoy_por_orden(t, pl, agenda.examenes(pl, t.date()), None, None, self.evs)

    def titulos(self, t=T):
        return [i["titulo"] for i in self.orden(t)["lista"]]


class LoNuevo(Base):
    def setUp(self):
        super().setUp()
        self.fecha("borrador-%s.json" % HOY, T - timedelta(hours=12))
        nuevo.apunta(T - timedelta(hours=13), agenda.plazos(T.date()), self.evs)
        self.antes = self.titulos()

    def mira(self):
        nuevo.apunta(T, agenda.plazos(T.date()), self.evs)
        return self.orden()

    def test_lo_que_ya_estaba_y_se_dejo_fuera_no_vuelve(self):
        self.assertNotIn("Pedir el espejo del telescopio", self.antes)
        self.assertEqual([i["titulo"] for i in self.mira()["lista"]], self.antes)
        self.assertNotIn("nuevas", self.mira())

    def test_un_plazo_nuevo_para_hoy_entra_al_final_con_su_visto(self):
        self.pon("recordatorios.md", CABEZA + fila("📦 Entregar la práctica de lentes", hora="23:59") + fila("Apuntarse a la visita del observatorio", hora="18:00")
                 + fila("Algo de la semana que viene", fecha="2027-05-19"))
        o = self.mira()
        self.assertEqual([i["titulo"] for i in o["lista"]], self.antes + ["Apuntarse a la visita del observatorio"])
        self.assertEqual((o["nuevas"], o["lista"][-1]["etiqueta"], o["lista"][-1]["por"], bool(o["lista"][-1]["hecho"]["id"])), (1, "Nuevo", "Vence hoy a las 18:00", True))

    def test_lo_que_se_mueve_a_hoy_tambien(self):
        self.pon("tareas.md", CABEZA + fila("Llamar al taller", fecha="2027-05-14"))
        nuevo.apunta(T - timedelta(hours=13), agenda.plazos(T.date()), self.evs)
        self.pon("tareas.md", CABEZA + fila("Llamar al taller"))
        self.assertEqual([i["titulo"] for i in self.mira()["lista"]][-1], "Llamar al taller")

    def test_un_bloque_movido_a_hoy_entra_y_el_que_ya_estaba_no_se_repite(self):
        b = lambda n, h: {"titulo": "📚 %s, bloque %d: lo que sea" % (NOMBRE, n), "titulo_corto": "📚 %s, bloque %d: lo que sea" % (NOMBRE, n), "tipo": "estudio",
                          "asignatura": ASIG, "inicio": "%s %s" % (HOY, h), "fin": "%s 20:00" % HOY}
        self.evs += [b(1, "17:00"), b(2, "10:00")]
        o = self.mira()
        self.assertEqual([i["titulo"] for i in o["lista"]][2:], ["%s, bloque 1: lo que sea" % NOMBRE])
        self.assertEqual((o["lista"][-1]["por"], o["lista"][-1]["accion"]["asig"]), ("A las 17:00, en tu calendario", ASIG))

    def test_un_bloque_con_su_visto_sale_de_la_lista(self):
        self.bloques.append({"id": ASIG + "-2", "asig": ASIG, "n": 2, "que": "redes", "min": 90, "fecha": HOY, "hecho": True})
        self.assertEqual(self.titulos(), ["Entregar la práctica de lentes"])


class Aplicar(unittest.TestCase):
    SUYAS = {"C1": {"titulo": "Uno", "por": "a las 10:00"}, "C2": {"titulo": "Dos", "por": "luego"}, "M1": {"titulo": "Tres", "por": "hoy"}}

    def va(self, orden, nota="", dicho="AHORA 11:00. Clase a las 17:00"):
        l, n = reordenar.aplicar("Aquí tienes:\n```json\n%s\n```" % json.dumps({"orden": orden, "nota": nota}), self.SUYAS, dicho)
        return l and [(i["titulo"], i["por"]) for i in l], n

    def test_ordena_y_pone_su_porque(self):
        self.assertEqual(self.va([{"id": "C2", "por": "Ahora, **antes** de las 17:00"}, {"id": "M1"}, {"id": "c1", "por": ""}], "Lo corto primero."),
                         ([("Dos", "Ahora, antes de las 17:00"), ("Tres", "hoy"), ("Uno", "a las 10:00")], "Lo corto primero."))

    def test_lo_que_se_deja_vuelve_y_lo_que_se_inventa_no_entra(self):
        self.assertEqual([x[0] for x in self.va([{"id": "C2"}, {"id": "C9", "por": "inventada"}, {"id": "C2"}])[0]], ["Dos", "Uno"])      # la M puede dejarla fuera; la C, no

    def test_una_hora_que_no_existe_o_un_numero_suelto_no_se_ensenan(self):
        self.assertEqual(self.va([{"id": "C1", "por": "a las 18:30"}, {"id": "C2", "por": "después de C1"}], "Todo a las 09:15"), ([("Uno", "a las 10:00"), ("Dos", "luego")], ""))

    def test_una_coma_de_mas_no_lo_estropea(self):
        malo = '{"orden":[{"id":"C2","por":"Ahora, con \\"calma\\".","},{"id":"C1","por":"Luego."}],"nota":"Lo corto primero."}'
        l, nota = reordenar.aplicar(malo, self.SUYAS, "")
        self.assertEqual(([(i["titulo"], i["por"]) for i in l], nota), ([("Dos", 'Ahora, con "calma".'), ("Uno", "Luego.")], "Lo corto primero."))

    def test_si_no_es_un_orden_no_vale(self):
        for sale in ("No puedo ayudarte con eso", "{}", '{"orden": "C1"}', '{"orden": []}', '{"orden": [{"id": "M1"}]}', '{"orden": ["C1"]}'):
            self.assertEqual(reordenar.aplicar(sale, self.SUYAS, ""), (None, ""), sale)


class Reordenar(Base):
    def contesta(self, *ids, nota="Primero lo que vence."):
        self.visto = []

        def f(instrucciones, encargo, modelo, tope):
            self.visto.append(encargo)
            return json.dumps({"orden": [{"id": k, "por": "ahora"} for k in ids], "nota": nota}), None
        return f

    def test_se_guarda_y_manda(self):
        r = reordenar.hacer(T, {}, self.contesta("C2", "M1", "C1"))
        self.assertEqual(r, {"ok": True, "info": "Primero lo que vence."})
        o = self.orden()
        self.assertEqual((o["origen"], o["hora"], o["nota"]), ("reordenado", "11:00", "Primero lo que vence."))
        self.assertEqual([i["titulo"] for i in o["lista"]], ["Entregar la práctica de lentes", "Pedir el espejo del telescopio", "%s, bloque 2: redes" % NOMBRE])
        self.assertEqual([bool(i.get("hecho")) for i in o["lista"]], [True, True, False])                      # cada una con su ✓ de siempre

    def test_al_marcarla_desaparece_y_al_dia_siguiente_ya_no_vale(self):
        reordenar.hacer(T, {}, self.contesta("C2", "C1"))
        self.pon("recordatorios.md", CABEZA + fila("📦 Entregar la práctica de lentes", hora="23:59", marca="x"))
        self.assertEqual(self.titulos(), ["%s, bloque 2: redes" % NOMBRE])
        self.assertNotEqual(self.orden(T + timedelta(days=1))["origen"], "reordenado")

    def test_su_cierre_de_despues_manda_y_el_de_antes_no(self):
        self.pon("hoy.json", {"fecha": HOY, "confirmado": "23:10", "lista": [{"titulo": "Lo que dije yo"}, {"titulo": "Y esto"}]})
        self.fecha("hoy.json", datetime.now() - timedelta(hours=9))
        reordenar.hacer(T, {}, self.contesta("C2", "C1"))
        self.assertEqual((self.orden()["origen"], self.titulos()[:2]), ("reordenado", ["Y esto", "Lo que dije yo"]))
        self.fecha("hoy.json", datetime.now() + timedelta(minutes=5))
        self.assertEqual((self.orden()["origen"], self.titulos()[:2]), ("claude", ["Lo que dije yo", "Y esto"]))

    def test_lo_privado_no_se_manda_y_se_queda_en_su_sitio(self):
        secreto = "%s: respirar" % next(a["letrero"] for a in config.AREAS if a["privacidad"] == "privada")
        self.pon("hoy.json", {"fecha": HOY, "confirmado": "23:10", "lista": [{"titulo": "Una cosa"}, {"titulo": secreto, "de_mente": True, "privada": True}, {"titulo": "Otra cosa"}]})
        r = reordenar.hacer(T, {"hechas": [secreto + " por la mañana"], "estudiado": 40}, self.contesta("C2", "C1", "C3"))
        self.assertTrue(r["ok"])
        self.assertNotIn("respirar", self.visto[0])
        self.assertIn("LLEVA 40 MIN", self.visto[0])
        self.assertEqual(self.titulos()[1], secreto)

    def test_lo_ya_hecho_y_lo_pasado_no_se_ordenan(self):
        self.pon("hoy.json", {"fecha": HOY, "confirmado": "23:10", "lista": [{"titulo": "Médico (09:00–09:30)", "tipo": "personal"}, {"titulo": "Una cosa"}, {"titulo": "Regar"}, {"titulo": "Otra cosa"}]})
        self.assertTrue(reordenar.hacer(T, {"hechas": ["Regar"]}, self.contesta("C2", "C1"))["ok"])
        cosas = self.visto[0].split("COSAS:")[1]
        self.assertNotIn("Regar", cosas)
        self.assertNotIn("Médico", cosas)
        self.assertEqual(self.titulos()[:2] + self.titulos()[-1:], ["Otra cosa", "Una cosa", "Médico (09:00–09:30)"])

    def test_si_claude_no_puede_todo_sigue_igual(self):
        antes = self.titulos()
        r = reordenar.hacer(T, {}, lambda *a: (None, claude.por_que("You've hit your session limit · resets 5:30pm")))
        self.assertEqual((r["ok"], r["fallo"]), (False, "cupo"))
        self.assertEqual(r["info"], "🪫 Se ha acabado el cupo de Claude, vuelve a las 17:30")
        veces = []
        r = reordenar.hacer(T, {}, lambda *a: (veces.append(1) or "ni idea", None))
        self.assertEqual((r["ok"], len(veces)), (False, 2))                       # lo intenta dos veces, y no más
        self.assertEqual((self.titulos(), os.path.exists(reordenar.ruta())), (antes, False))

    def test_con_una_sola_cosa_no_gasta(self):
        self.pon("recordatorios.md", CABEZA)
        self.pon("tareas.md", CABEZA)
        self.pon("borrador-%s.json" % HOY, {"fecha": HOY, "lista": [{"titulo": "Solo esto"}]})
        r = reordenar.hacer(T, {}, lambda *a: self.fail("no hacía falta"))
        self.assertEqual(r, {"ok": False, "info": "No hay nada que reordenar: queda una cosa"})

    def test_la_noche_antes_deja_el_borrador_de_manana(self):
        man = (T + timedelta(days=1)).date().isoformat()
        self.pon("recordatorios.md", CABEZA + fila("Entregar la práctica de lentes", fecha=man) + fila("Llevar el cuaderno de óptica", fecha=man))
        visto = []

        def contesta(i, d, *_):
            visto.append(d)
            return '{"orden": [{"id": "C2", "por": "Lo primero, que es un momento."}, {"id": "C1"}], "nota": "Mañana corta."}', None
        self.assertEqual(reordenar.manana(man, contesta), {"ok": True, "info": "borrador guardado: 2 cosas"})
        self.assertIn("AHORA: ", visto[0])
        self.assertIn(man + " 08:00", visto[0])
        o = self.orden(T + timedelta(days=1))
        self.assertEqual((o["origen"], [i["titulo"] for i in o["lista"]][:2]), ("borrador", ["Llevar el cuaderno de óptica", "Entregar la práctica de lentes"]))
        self.assertEqual(self.orden()["origen"], "borrador", "el de hoy no se toca")
        self.assertEqual(reordenar.manana(man, lambda *_: (None, claude.por_que("Not logged in · Please run /login")))["ok"], False)      # y así la tarea avisa

    def test_la_noche_antes_sin_nada_que_ordenar_no_gasta(self):
        lejos = (T + timedelta(days=40)).date().isoformat()
        r = reordenar.manana(lejos, lambda *_: self.fail("no hacía falta"))
        self.assertEqual((r["ok"], "ordenar para mañana" in r["info"]), (True, True))

    def test_el_de_las_22_30_solo_sigue_la_skill_si_dice_como(self):
        """La skill del cierre que viene con UrsaOS no lleva la receta del borrador: por seguirla, quien acababa de instalarlo se quedaba sin plan."""
        t = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, t)
        suya = os.path.join(t, "org", ".claude", "skills", "cierre-del-dia", "SKILL.md")
        for d in (os.path.dirname(suya), os.path.join(t, "automaticas"), os.path.join(t, "estado")):
            os.makedirs(d)
        guion = os.path.join(t, "automaticas", "borrador-manana.sh")
        shutil.copy(os.path.join(RAIZ, "automaticas", "borrador-manana.sh"), guion)
        with open(os.path.join(t, "automaticas", "reordenar.py"), "w") as f:
            f.write("print('con las reglas')")
        with open(os.path.join(t, "automaticas", "lib.sh"), "w") as f:
            f.write("ORGANIZADOR='%s/org' ESTADO='%s/estado' URSA='%s' LOG=/dev/null NOMBRE=Ada PRIVADO=''\nlog() { echo \"$*\"; }\n" % (t, t, t)
                    + "".join("%s() { return 0; }\n" % x for x in ("marcar", "avisar", "avisar_sesion", "esperar_despierto", "esperar_api"))
                    + "sin_cupo() { return 1; }\nes_de_la_sesion() { return 1; }\nclaude_dos_intentos() { echo '{\"lista\": []}'; }\n")
        corre = lambda: subprocess.run(["/bin/zsh", guion], capture_output=True, text=True).stdout      # noqa: E731
        shutil.copy(os.path.join(RAIZ, "instalar", "perfiles", "base", "skills", "cierre-del-dia", "SKILL.md"), suya)
        self.assertEqual((corre().split("\n")[1], os.listdir(os.path.join(t, "estado"))), ("con las reglas", []))
        with open(suya, "a", encoding="utf-8") as f:
            f.write("\n## El borrador automático de las 22:30\n")
        self.assertNotIn("con las reglas", corre())
        self.assertEqual(len(os.listdir(os.path.join(t, "estado"))), 1)

    def test_deshacer(self):
        antes = self.titulos()
        reordenar.hacer(T, {}, self.contesta("C2", "C1"))
        self.assertNotEqual(self.titulos(), antes)
        self.assertTrue(reordenar.quitar()["ok"] and reordenar.quitar()["ok"])
        self.assertEqual(self.titulos(), antes)


if __name__ == "__main__":
    unittest.main()
