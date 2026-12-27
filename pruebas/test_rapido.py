# -*- coding: utf-8 -*-
"""
Pruebas del cálculo exprés del panel (24 dic 2026): al abrir el Mac, lo de hoy sale enseguida y lo lento, detrás.
"""
import json
import os
import shutil
import sys
import tempfile
import threading
import time
import unittest
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
sys.path.insert(0, os.path.join(RAIZ, "automaticas"))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import datos   # noqa: E402
import nucleo   # noqa: E402
import sesiones   # noqa: E402
import al_dia   # noqa: E402
import rutas   # noqa: E402

BASE = dict({k: {"v": "viejo"} for k in datos.LENTOS}, generado="2026-12-23 22:00:00", plazos="viejos",
            actividad={"fecha": "2026-12-23", "minutos": 90, "areas": [1], "primero": "9:00", "ultimo": "20:00"})


class Base(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)
        self.estado = {"datos": None, "hora": 0, "empezado": 0, "caros": {}, "hora_caros": 0}
        for p in (mock.patch.object(al_dia, "CACHE", self.dir), mock.patch.object(al_dia, "estado", self.estado),
                  mock.patch.object(al_dia, "despierta", threading.Event())):
            p.start()
            self.addCleanup(p.stop)

    def disco(self):
        with open(os.path.join(self.dir, "estado.json"), encoding="utf-8") as f:
            return json.load(f)


class Expres(Base):
    def test_no_repite_lo_lento_ni_guarda_fallos_ni_la_actividad_de_ayer(self):
        base = dict(BASE, bandeja={"error": "algo"})
        with mock.patch.object(datos, "todo", lambda reusar: reusar), mock.patch.object(nucleo, "ahora", lambda: datetime(2026, 12, 24, 8)):
            r = datos.al_momento(base)
        self.assertEqual(set(r), set(datos.LENTOS) - {"bandeja"} | {"actividad"})      # lo que falló se vuelve a probar
        self.assertEqual((r["actividad"]["fecha"], r["actividad"]["minutos"]), ("2026-12-24", 0))

    def test_al_arrancar_usa_lo_del_disco(self):
        self.assertIsNone(al_dia.al_momento())                 # la primera vez no hay nada: toca el cálculo entero
        with open(os.path.join(self.dir, "estado.json"), "w", encoding="utf-8") as f:
            json.dump(BASE, f)
        with mock.patch.object(datos, "al_momento", lambda b: dict(b, plazos="nuevos")), mock.patch.object(al_dia, "recalcular") as r:
            al_dia.primer_calculo()
        r.assert_not_called()
        self.assertEqual((self.disco()["plazos"], self.estado["datos"]["proyectos"]), ("nuevos", {"v": "viejo"}))

    def test_el_que_se_quedo_a_medias_no_pisa_lo_nuevo(self):
        self.estado["datos"] = dict(BASE)
        a_medias, sigue = threading.Event(), threading.Event()

        def todo(reusar=None):                                   # el entero: se duerme el Mac a la mitad
            a_medias.set()
            sigue.wait(5)
            return dict({k: {"v": "nuevo"} for k in datos.LENTOS}, plazos="de antes de dormir", generado="2026-12-23 22:03:00")
        with mock.patch.object(datos, "todo", todo), mock.patch.object(datos, "al_momento", lambda b: dict(b, plazos="de ahora", generado="2026-12-24 08:00:00")):
            h = threading.Thread(target=al_dia.recalcular, kwargs={"caros_tambien": True})
            h.start()
            a_medias.wait(5)
            al_dia.al_momento()                                # no espera al otro
            self.assertEqual(self.disco()["plazos"], "de ahora")
            sigue.set()
            h.join(5)
        d = self.disco()
        self.assertEqual((d["plazos"], d["generado"], d["proyectos"]), ("de ahora", "2026-12-24 08:00:00", {"v": "nuevo"}))
        self.assertEqual(self.estado["caros"]["proyectos"], {"v": "nuevo"})

    def test_cada_calculo_lleva_sus_cuentas(self):
        visto = {}

        def uno(n, reusar):
            datos._hilo.reusar, datos._hilo.tiempos = reusar, {}
            time.sleep(0.02)
            visto[n] = (datos._seguro("x", lambda: "calculado"), sorted(datos._hilo.tiempos))
        hs = [threading.Thread(target=uno, args=a) for a in (("exprés", {"x": "reusado"}), ("entero", {}))]
        [h.start() for h in hs]
        [h.join() for h in hs]
        self.assertEqual(visto, {"exprés": ("reusado", []), "entero": ("calculado", ["x"])})


class Pantalla(Base):
    def vigila(self, pasos, hora=0):
        """pasos: [(encendida, segundos dormido)…]; devuelve cuántas veces ha hecho el exprés."""
        self.estado["hora"] = hora
        i = {"n": -1, "dormido": 0.0}

        class Fin(Exception):
            pass

        def dormir(_):
            i["n"] += 1
            if i["n"] == len(pasos):
                raise Fin
            i["dormido"] += pasos[i["n"]][1]
        reloj = mock.Mock(sleep=dormir, time=lambda: 1e6 + i["dormido"], monotonic=lambda: 5.0)
        with mock.patch.object(al_dia, "time", reloj), mock.patch.object(al_dia, "pantalla", lambda: pasos[i["n"]][0]), \
                mock.patch.object(al_dia, "al_momento") as m:
            self.assertRaises(Fin, al_dia.vigilar_pantalla)
        return m.call_count

    def test_solo_al_abrirlo(self):
        self.assertEqual(self.vigila([(True, 0)] * 4), 0)                                     # usándolo, nada
        self.assertEqual(self.vigila([(True, 0), (True, 3600), (True, 0)]), 1)                # se durmió y vuelve
        self.assertTrue(al_dia.despierta.is_set())
        self.assertEqual(self.vigila([(False, 90), (False, 90), (False, 0)]), 0)              # despierta solo, con la tapa cerrada
        self.assertEqual(self.vigila([(False, 90), (False, 90), (True, 0), (True, 0)]), 1)    # y ahora la abre
        self.assertEqual(self.vigila([(False, 0), (True, 0)], hora=1e6 - 10), 0)              # apagó la pantalla un momento

    def test_si_falla_el_expres_sigue_el_entero(self):
        with mock.patch.object(al_dia.sys, "stderr"):
            with mock.patch.object(al_dia, "al_momento", side_effect=ValueError("x")):
                with mock.patch.object(al_dia, "recalcular") as r:
                    al_dia.tras_cambiar(("hecho_semana",))
        r.assert_called_once_with(rehacer=("hecho_semana",))


class ParaElIphone(Base):
    def test_lo_que_falta_o_esta_roto_no_tumba_nada(self):
        roto = os.path.join(self.dir, "roto.json")
        with open(roto, "w") as f:
            f.write("{")
        self.assertEqual((rutas.leer_json(roto), rutas.leer_json("/no/existe")), ([], []))
        self.assertEqual(sorted(rutas.PARA_LA_APP), ["avisos", "cambios", "charla", "estilo", "estudio"])


class SemanaDeEstudio(unittest.TestCase):
    def test_solo_la_uni_y_de_lunes_a_hoy(self):
        idx = {"dias": {"2026-12-20": {"mensajes": {"a": [600, "universidad"]}}, "2026-12-21": {"mensajes": {"b": [600, "universidad"], "c": [610, "universidad"], "d": [900, "ursa-os"]}}}}
        self.assertEqual(sesiones.estudio_semana(datetime(2026, 12, 23).date(), idx), {"2026-12-21": 10, "2026-12-22": 0, "2026-12-23": 0})


if __name__ == "__main__":
    unittest.main()
