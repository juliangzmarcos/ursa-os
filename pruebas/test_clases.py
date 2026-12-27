# -*- coding: utf-8 -*-
"""
Pruebas de los apuntes con un botón (24 dic 2026): de qué clase es cada grabación, que el audio llega entero al transcriptor, y qué se le dice a Claude.
Con un calendario, unas grabaciones y un transcriptor de mentira.
"""
import io
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "pruebas")]
import test_cambios as tc     # noqa: E402,F401  (deja puesta la configuración de Ada y las rutas)
import clases     # noqa: E402
import agenda   # noqa: E402
import nucleo   # noqa: E402
import acciones   # noqa: E402
import entrada    # noqa: E402

T = datetime(2026, 12, 10, 18, 0)
A, B = sorted(nucleo.ASIGNATURAS)[:2]
FF = shutil.which("ffmpeg", path=clases.ENV["PATH"])


def clase(ini, fin, asig, tipo="clase"):
    return {"inicio": ini, "fin": fin, "todoElDia": False, "tipo": tipo, "asignatura": asig, "titulo": asig}


EVS = [clase("2026-12-09 09:00", "2026-12-09 10:30", A), clase("2026-12-10 09:00", "2026-12-10 10:30", A), clase("2026-12-10 10:45", "2026-12-10 12:15", B),
       clase("2026-12-10 16:00", "2026-12-10 17:00", None, "uni")]
IDA, IDB = "2026-12-10-" + A, "2026-12-10-" + B


class DeQueClase(unittest.TestCase):
    def q(self, hora, minutos, evs=EVS):
        return [c["id"] for c in clases.de_que_clase(datetime.strptime("2026-12-10 " + hora, clases.F), minutos, clases.clases_de(evs))]

    def test_la_que_mas_pisa(self):
        self.assertEqual(self.q("08:55", 90), [IDA])            # empezó antes de que empezara la clase
        self.assertEqual(self.q("10:25", 100), [IDB])           # aún en la anterior, pero es de la siguiente
        self.assertEqual(self.q("09:40", 8), [IDA])             # un trozo
        self.assertEqual(self.q("14:00", 30), [])               # nada a esa hora
        self.assertEqual(self.q("16:05", 40), [])               # una tutoría no es una clase

    def test_si_hay_dos_a_la_vez_no_elige(self):
        self.assertEqual(sorted(self.q("10:45", 90, EVS + [clase("2026-12-10 10:45", "2026-12-10 12:15", A + "-x")])), sorted([IDB, IDA + "-x"]))

    def test_una_foto(self):
        self.assertEqual(self.q("10:35", 0), [IDA, IDB])        # entre las dos: no se sabe
        self.assertEqual(self.q("11:00", 0), [IDB])

    def test_dos_ratos_de_lo_mismo_son_una_clase(self):
        c = clases.clases_de(EVS + [clase("2026-12-10 15:00", "2026-12-10 16:00", A)])
        self.assertEqual([x["id"] for x in c], ["2026-12-09-" + A, IDA, IDB])
        self.assertEqual(len(c[1]["ratos"]), 2)


class Todo(unittest.TestCase):
    """El camino entero, con un audio pequeño de verdad."""

    def setUp(self):
        d = self.d = tempfile.mkdtemp(prefix="ursa-clases-")
        self.voz, self.trans, self.entrada = (os.path.join(d, x) for x in ("voz", "trans", "entrada"))
        for x in (self.voz, self.entrada, os.path.join(self.trans, "audios"), os.path.join(self.trans, "transcripciones"), os.path.join(self.trans, "procesado")):
            os.makedirs(x)
        self.orden = os.path.join(d, "transcribir")
        with open(self.orden, "w") as f:        # el transcriptor de mentira: deja el .json con lo que «dura» el audio
            f.write("#!/bin/sh\necho \"$@\" >> %s/llamadas\nn=$(basename \"$1\" .m4a)\necho '{\"segments\":[{\"start\":0,\"end\":%s,\"text\":\"hola\"}]}' > %s/transcripciones/$n.json\n" % (d, "120", self.trans))
        os.chmod(self.orden, 0o755)
        ps = [mock.patch.object(clases, k, v) for k, v in (("HAY", True), ("VOZ", self.voz), ("TRANS", self.trans), ("ENTRADA", self.entrada), ("ORDEN", self.orden), ("MARCHA", os.path.join(d, "clases.json")), ("DE_LA_APP", os.path.join(d, "notas-de-voz.json")), ("SIN_AUDIO", os.path.join(d, "sin.md")))]
        ps += [mock.patch.object(agenda, "calendario", lambda a, b, *x: [e for e in EVS if a.isoformat() <= e["inicio"][:10] <= b.isoformat()]), mock.patch.object(nucleo, "ahora", lambda: T), mock.patch.object(entrada, "ENTRADA", self.entrada)]
        for p in ps:
            p.start()
            self.addCleanup(p.stop)
        self.addCleanup(shutil.rmtree, d)

    def graba(self, nombre, s=120):
        subprocess.run([FF, "-v", "error", "-f", "lavfi", "-i", "sine=duration=%d" % s, "-c:a", "aac", "-f", "mov", os.path.join(self.voz, nombre)], check=True)

    def ficha(self, cid):
        return next(f for f in clases.lista(T)["clases"] if f["id"] == cid)

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_de_la_grabacion_al_texto(self):
        self.graba("20261210 105000-AAAA.qta")
        self.graba("20261210 091000-BBBB.qta")
        con = sqlite3.connect(os.path.join(self.voz, "CloudRecordings.db"))
        con.execute("CREATE TABLE ZCLOUDRECORDING (ZPATH, ZDURATION, ZEVICTIONDATE)")
        con.executemany("INSERT INTO ZCLOUDRECORDING VALUES (?,?,?)", [("20261210 105000-AAAA.qta", 120, None), ("20261210 091000-BBBB.qta", 120, 5)])
        con.commit()
        con.close()
        l = clases.lista(T)
        self.assertEqual([(f["id"], f["estado"]) for f in l["clases"]], [(IDB, "grabada"), (IDA, "nada"), ("2026-12-09-" + A, "nada")])      # la borrada no cuenta
        self.assertEqual((l["hay"], l["faltan"], l["aviso"]), (True, 3, ""))
        self.assertEqual(clases.hacer(IDB), 0)
        self.assertEqual(self.ficha(IDB)["estado"], "lista")
        audio = os.path.join(self.trans, "audios", IDB + ".m4a")
        self.assertLess(abs(clases.segundos(audio) - 120), 1)
        self.assertEqual(sorted(os.listdir(self.voz)), ["20261210 091000-BBBB.qta", "20261210 105000-AAAA.qta", "CloudRecordings.db"])            # lo suyo, intacto
        self.assertEqual(clases.hacer(IDB), 0)          # otra vez: ni copia ni transcribe de nuevo
        self.assertEqual(os.listdir(os.path.join(self.trans, "audios")), [IDB + ".m4a"])
        with open(os.path.join(self.d, "llamadas")) as f:
            self.assertEqual(len(f.readlines()), 1)
        os.rename(os.path.join(self.trans, "transcripciones", IDB + ".json"), os.path.join(self.trans, "procesado", IDB + ".json"))
        self.assertEqual(self.ficha(IDB)["estado"], "apuntes")

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_dos_grabaciones_de_una_clase_son_dos_partes(self):
        self.graba("20261210 104600-AAAA.qta")
        self.graba("20261210 112000-BBBB.qta", 130)
        self.assertEqual(clases.hacer(IDB), 0)
        self.assertEqual(sorted(os.listdir(os.path.join(self.trans, "audios"))), [IDB + "-parte-1.m4a", IDB + "-parte-2.m4a"])
        self.assertEqual(self.ficha(IDB)["estado"], "lista")

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_si_el_transcriptor_falla_lo_dice_y_se_puede_repetir(self):
        self.graba("20261210 105000-AAAA.qta")
        with mock.patch.object(clases, "ORDEN", "/usr/bin/false"):
            self.assertEqual(clases.hacer(IDB), 1)
        f = self.ficha(IDB)
        self.assertEqual(f["estado"], "fallo")
        self.assertIn("Prueba otra vez", f["info"])
        self.assertEqual(clases.hacer(IDB), 0)
        self.assertEqual(self.ficha(IDB)["estado"], "lista")

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_la_lanza_por_detras(self):
        """Con el proceso aparte de verdad: contesta al momento, y si se muere no se queda en «haciendo»."""
        self.graba("20261210 105000-AAAA.qta")
        with mock.patch.object(clases, "_aparte", side_effect=lambda c: mock.Mock(pid=os.getpid(), wait=lambda: 0)) as p, mock.patch.dict(os.environ):
            os.environ.pop("URSA_NO_LANZAR", None)
            self.assertTrue(clases.preparar(IDB, T)[0])
            self.assertEqual(p.call_args[0], (IDB,))
            self.assertEqual(self.ficha(IDB)["estado"], "haciendo")
            self.assertEqual(clases.preparar(IDB, T), (True, "Ya estoy con ella."))
            self.assertEqual(p.call_count, 1)
        clases._apunta(IDB, pid=99999999)
        self.assertEqual(self.ficha(IDB)["estado"], "fallo")

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_si_macos_no_deja_al_panel_mira_la_app(self):
        self.graba("20261210 105000-AAAA.qta")
        bueno = os.listdir

        def cerrada(x="."):
            if x == self.voz:
                raise PermissionError()
            return bueno(x)
        with mock.patch.object(clases.os, "listdir", cerrada):
            l = clases.lista(T)
            self.assertTrue(l["mira_la_app"])
            self.assertIn("Notas de Voz", l["aviso"])
            self.assertEqual(clases.guardar_grabaciones([{"nombre": "20261210 105000-AAAA.qta", "min": 2.0}, {"nombre": "../x.qta", "min": 9}, {"nombre": "20261210 105000-B.qta"}, 7]), (True, "1 grabaciones"))
            f = self.ficha(IDB)
            self.assertEqual((f["estado"], f["audios"], clases.lista(T)["aviso"]), ("grabada", ["20261210 105000-AAAA.qta"], ""))
            self.assertFalse(clases.preparar(IDB, T)[0])            # sin que la app le acerque el audio, no puede
            with open(os.path.join(self.voz, "20261210 105000-AAAA.qta"), "rb") as g:
                dato = g.read()
            self.assertEqual(entrada.guardar_en_entrada("20261210 105000-AAAA.qta", len(dato), io.BytesIO(dato).read, IDB)[0], True)
            f = self.ficha(IDB)
            self.assertEqual((f["estado"], f["audios"], f["otros"]), ("grabada", [], 0))
            self.assertEqual(clases.hacer(IDB), 0)
            self.assertEqual(self.ficha(IDB)["estado"], "lista")

    def test_lo_que_no_puede(self):
        self.assertFalse(clases.preparar("../../x", T)[0])
        self.assertFalse(clases.preparar("2026-12-10-cocina", T)[0])
        self.assertIn("No encuentro la grabación", clases.preparar(IDA, T)[1])
        with mock.patch.object(agenda, "calendario", lambda *a: None):
            self.assertIn("Calendario", clases.lista(T)["aviso"])

    @unittest.skipUnless(FF, "sin ffmpeg")
    def test_una_dudosa_espera_a_que_diga_cual(self):
        self.graba("20261210 105000-AAAA.qta")
        otra = clase("2026-12-10 10:45", "2026-12-10 12:15", A)          # dos asignaturas a la misma hora
        with mock.patch.object(agenda, "calendario", lambda *a: [EVS[2], otra]), mock.patch.object(clases, "_aparte", side_effect=lambda c: mock.Mock(pid=99999999, wait=lambda: 0)), mock.patch.dict(os.environ):
            os.environ.pop("URSA_NO_LANZAR", None)
            self.assertEqual([self.ficha(x)["estado"] for x in (IDA, IDB)], ["dudosa", "dudosa"])
            self.assertFalse(clases.preparar(IDB, T)[0])
            self.assertTrue(clases.preparar(IDB, T, suya=True)[0])
            self.assertEqual(clases.hacer(IDB), 0)
            self.assertEqual([self.ficha(x)["estado"] for x in (IDA, IDB)], ["nada", "lista"])

    def test_las_fotos_van_a_su_clase(self):
        def sube(nombre, clase, dato=b"x"):
            return entrada.guardar_en_entrada(nombre, len(dato), io.BytesIO(dato).read, clase)
        self.assertEqual(sube("pizarra.jpg", IDA), (True, IDA + "/pizarra.jpg"))
        self.assertEqual(sube("pizarra.jpg", IDA), (True, IDA + "/pizarra-2.jpg"))
        self.assertEqual(sube("suelta.jpg", "auto"), (True, "suelta.jpg"))        # sin hora: a la entrada, y organizar la coloca
        with mock.patch.object(clases, "cuando_se_hizo", lambda *a: datetime(2026, 12, 10, 11, 0)):
            self.assertEqual(sube("de-clase.heic", "auto"), (True, IDB + "/de-clase.heic"))
        self.assertFalse(sube("x.jpg", "../fuera")[0])
        self.assertFalse(sube("x.jpg", "2026-12-10-cocina")[0])
        self.assertEqual(sube("normal.pdf", None), (True, "normal.pdf"))
        self.assertEqual([f for f in os.listdir(self.entrada) if f.startswith(".")], [])
        self.assertEqual((self.ficha(IDA)["fotos"], self.ficha(IDA)["estado"]), (2, "sin-audio"))

    def test_lo_que_se_le_dice_a_claude(self):
        self.assertIsNone(clases.encargo("2026-12-10-cocina", T))
        self.assertIn("No hay audio ni fotos", clases.encargo(IDA, T))
        with open(os.path.join(self.trans, "transcripciones", IDA + ".json"), "w") as f:
            json.dump({"segments": []}, f)
        os.makedirs(os.path.join(self.entrada, IDA))
        for n in ("a.jpg", "b.HEIC", "cuaderno.pdf"):
            open(os.path.join(self.entrada, IDA, n), "w").close()
        clases._apunta(IDA, paso="lista", ojo="Se queda en el minuto 20 de 90.")
        e = clases.encargo(IDA, T)
        for x in ("jue 10", "la transcripción (%s)" % IDA, "entrada/%s/: 2 fotos, 1 cuaderno" % IDA, "Ojo: Se queda", "§ El botón"):
            self.assertIn(x, e)
        # La carpeta de estudios, puesta: la de verdad solo está en el Mac de quien la tenga (25 dic)
        with mock.patch.dict(os.environ, {"URSA_NO_LANZAR": "1"}), mock.patch.object(acciones.os.path, "isdir", lambda r: True):
            ok, enlace = acciones.lanzar("apuntes-clase", {"id": IDA})
        self.assertTrue(ok)
        self.assertIn("claude://code/new?folder=", enlace)
        self.assertFalse(acciones.lanzar("apuntes-clase", {"id": "nada"})[0])

    def test_como_ha_salido(self):
        def j(s):
            r = os.path.join(self.d, "t.json")
            with open(r, "w") as f:
                json.dump({"segments": [{"start": a, "end": b, "text": t} for a, b, t in s]}, f)
            return clases.como_ha_salido(r, 600)
        bien = [(i * 10, i * 10 + 10, "frase %d" % i) for i in range(60)]
        self.assertEqual(j(bien), "")
        self.assertIn("minuto 3 de 10", j(bien[:18]))
        self.assertIn("mal", j(bien[:30] + [(300 + i * 10, 310 + i * 10, " Thank you.") for i in range(30)]))
        self.assertIn("No se oye nada", j([]))


class SeEstaHaciendo(unittest.TestCase):
    """25 dic: el número de un proceso se reutiliza, y una clase podía quedarse «haciéndose» para siempre."""

    def setUp(self):
        d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, d, True)
        x = mock.patch.object(clases, "MARCHA", os.path.join(d, "apuntes.json"))
        x.start()
        self.addCleanup(x.stop)

    def test_sigue(self):
        m = lambda **k: dict({"paso": "audio", "pid": os.getpid(), "desde": "2026-12-10 17:30"}, **k)
        self.assertTrue(clases._sigue(m(), T))
        self.assertFalse(clases._sigue(m(desde="2026-12-10 09:00"), T), "nueve horas: ese proceso ya es otro")
        self.assertFalse(clases._sigue(m(paso="hecho"), T))
        self.assertFalse(clases._sigue(m(pid=None), T))
        self.assertFalse(clases._sigue({}, T))

    def test_no_se_pisa_lo_que_ya_ha_dicho(self):
        clases._apunta(IDA, paso="fallo", pid=77, info="sin audio")
        clases._apunta(IDA, salvo_pid=77, paso="audio", pid=77)
        self.assertEqual(clases._marcha()[IDA]["paso"], "fallo")
        clases._apunta(IDA, salvo_pid=78, paso="audio", pid=78)
        self.assertEqual((clases._marcha()[IDA]["paso"], clases._marcha()[IDA]["pid"]), ("audio", 78))


class SinPoner(unittest.TestCase):
    def test_quien_no_lo_usa_no_ve_nada(self):
        with mock.patch.object(clases, "HAY", False):
            self.assertEqual(clases.lista(T), {"hay": False, "clases": [], "faltan": 0, "aviso": ""})
            self.assertFalse(clases.preparar(IDA, T)[0])


if __name__ == "__main__":
    unittest.main()
