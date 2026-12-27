# -*- coding: utf-8 -*-
"""
Pruebas de UrsaOS (20 dic 2026). Solo la biblioteca de Python y ficheros de mentira en una carpeta temporal:
no tocan los ficheros de verdad, ni abren apps de Apple, ni mandan nada.

  /usr/bin/python3 -m unittest discover -s pruebas -q        (desde la raíz del repo; también lo hace el verificador)

Cubren lo que ya se rompió alguna vez: leer las tablas (29 sep y 11 oct), marcar como hecho desde el panel, lo privado
en el buscador y al abrir ficheros, la hora de levantarse del resumen, Telegram con un HTML que no entiende, el
cuatrimestre por fecha y cuándo un fallo es de la sesión de Claude.
"""
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from datetime import date, datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
for sub in ("panel", "automaticas"):
    sys.path.insert(0, os.path.join(RAIZ, sub))
os.environ["URSA_NO_LANZAR"] = "1"
os.environ["URSA_CLAUDE"] = "/usr/bin/false"      # que ninguna prueba llame a Claude de verdad (24 dic)

os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import agenda   # noqa: E402
import estudios   # noqa: E402
import maquina   # noqa: E402
import nucleo   # noqa: E402
import hecho      # noqa: E402
import preguntas  # noqa: E402
import resumen    # noqa: E402
import buscador   # noqa: E402
import entrada   # noqa: E402
import rutas   # noqa: E402
import servidor   # noqa: E402
import telegram   # noqa: E402


class Tablas(unittest.TestCase):
    def test_celdas_respeta_la_barra_escapada(self):
        self.assertEqual(nucleo.celdas(r"| [ ] | 2026-12-21 | 10:00 | a \| b | aula 4 |"),
                         ["[ ]", "2026-12-21", "10:00", "a | b", "aula 4"])

    def test_filas_de_tabla_y_su_estado(self):
        texto = "\n".join(["| | Fecha | Hora | Qué |", "|---|---|---|---|",
                           "| [ ] | 2026-12-22 | 09:30 | 📝 EXAMEN FINAL de Óptica |",
                           "| [x] | 2026-12-01 | | Entrega \\| lab 5 | aula |", "texto suelto"])
        filas = nucleo.filas_de_tabla(texto)
        self.assertEqual([f["fecha"] for f in filas], ["2026-12-22", "2026-12-01"])
        self.assertEqual(filas[1]["que"], "Entrega | lab 5")
        self.assertEqual(len(nucleo.filas_de_tabla(texto, "[ ]")), 1)

    def test_la_casilla_vacia_o_con_un_simbolo_tambien_vale(self):
        """A quien montó el curso con la casilla en blanco no le salía ni un examen (25 dic)."""
        texto = "\n".join(["| Estado | Fecha | Hora | Qué | Dónde |", "|---|---|---|---|---|",
                           "| | 2027-06-01 | 09:00 | Examen final de Cálculo | aula magna |", "|| 2027-06-02 | | Entrega 2 | |",
                           "| ☐ | 2027-06-03 | | Leer el tema 3 | |", "| ✔️ | 2027-05-01 | | Entrega 1 | |", "| [X] | 2027-05-02 | | Matrícula | |",
                           "| | — | | Comprar una libreta | |", "| | | | | |"])
        self.assertEqual([(f["marca"], f["que"]) for f in nucleo.filas_de_tabla(texto)],
                         [("[ ]", "Examen final de Cálculo"), ("[ ]", "Entrega 2"), ("[ ]", "Leer el tema 3"), ("[x]", "Entrega 1"), ("[x]", "Matrícula"),
                          ("[ ]", "Comprar una libreta")])

    def test_otra_tabla_no_es_de_pendientes(self):
        texto = "\n".join(["| | Peso | Nota | Mínimo |", "|---|---|---|---|", "| | 20 % | 8 | 4 |", "| Labs | 2027-01-01 | 8 | 4 |"])
        self.assertEqual(nucleo.filas_de_tabla(texto), [])

    def test_que_cuenta_como_examen(self):
        nucleo.refrescar_curso()
        for t in ("Examen final de Cálculo", "PARTIAL 2 de Cálculo", "Parcial de Álgebra", "Control de Cálculo", "Prueba escrita de Programación", "Recuperación de Cálculo"):
            self.assertTrue(agenda.es_examen("", t, t), t)
        for t in ("Entrega 1 de Cálculo", "Control de gastos", "Prueba de la app", "Repasar el parcial de Cálculo", "Final de la copa"):
            self.assertFalse(agenda.es_examen("", t, t), t)

    def test_asignatura_de_un_titulo(self):
        nucleo.refrescar_curso()
        self.assertEqual(nucleo.asignatura_de("PARTIAL 2 de Cálculo"), "calculo")
        self.assertIsNone(nucleo.asignatura_de("Cena con la familia"))


class LoHecho(unittest.TestCase):
    """El título de lo ya hecho no es la nota de por qué se movió."""

    def test_se_salta_las_notas_de_cambio(self):
        for fila, titulo in (
            ("✅ **Hecho el mié 23, en el tren**: el guion · 🔀 **22 dic (cambio, con Leo): al sáb 26, 11:00** · 🔀 **De las 10:00 a las 12:00** · "
             "🗺️ **Plan del final de Óptica**", "Plan del final de Óptica"),
            ("✅ **Hecho** · 🆕 **Mar 8 (lo pidió Ada)** · 🖼️ **Cartel — repasar el guion antes de exponer**: las 4 dudas", "Cartel — repasar el guion antes de exponer"),
            ("✅ **ENTREGADO** el lun · 🍊 **Entregar la práctica 1**", "Entregar la práctica 1"),
        ):
            self.assertEqual(nucleo.titulo_hecho(fila), titulo)


class Preguntar(unittest.TestCase):
    """Lo que la app le pregunta a Claude pasa por el bot, en otro proceso."""

    def _con(self, salida, codigo=0):
        r = subprocess.CompletedProcess([], codigo, stdout=salida, stderr="")
        with mock.patch.object(rutas.subprocess, "run", return_value=r) as run:
            return rutas.preguntar("  ¿qué  tengo hoy? "), run

    def test_pasa_lo_que_dice_el_bot(self):
        r, run = self._con('{"texto": "Nada con hora.", "cambios": ["0123456789"]}\n')
        self.assertEqual(r, {"ok": True, "info": "Nada con hora.", "cambios": ["0123456789"]})
        self.assertEqual((run.call_args[0][0][-1], run.call_args[1]["input"]), ("--app", "¿qué tengo hoy?"))      # por stdin, no a la vista en ps

    def test_si_falla_lo_dice_en_llano(self):
        for sale in ("", "Traceback…", "[]"):
            self.assertEqual(self._con(sale, 1)[0], {"ok": True, "info": "Claude no ha podido contestar ahora", "fallo": "otro"})      # con «fallo», la app prueba con la IA del Mac
        self.assertEqual(rutas.preguntar("   "), {"ok": False, "info": "vacío"})


class TestEnLaApp(unittest.TestCase):
    """El /test del bot, en la app: mismas preguntas, mismo repaso, sin decir la buena antes de tiempo."""
    NUEVA = {"asig": "programacion", "enunciado": "¿Qué?", "codigo": "", "opciones": ["a", "b"], "bien": 0, "porque": "Porque sí", "fichero": "tema-4-flow.md",
             "donde": "§ 1", "caja": 0, "toca": "", "veces": 0, "fallos": 0}

    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.d)
        for quien, que, valor in ((preguntas, "BANCO", os.path.join(self.d, "preguntas.json")), (preguntas, "traer_bancos", lambda: 0), (preguntas, "permitidas", lambda *_: None)):
            m = mock.patch.object(quien, que, valor)
            m.start()
            self.addCleanup(m.stop)
        preguntas.guardar({"tandas": {}, "dia": {}, "sesion": None, "preguntas": [dict(self.NUEVA, id=str(i)) for i in range(3)]})

    def test_una_ronda_entera(self):
        hoy = date(2026, 12, 24)
        r = preguntas.app("empezar", {"asig": "programacion"}, hoy)
        self.assertNotIn("bien", r["pregunta"])
        self.assertEqual((r["pregunta"]["n"], r["pregunta"]["de"]), (1, 3))
        for elijo, como in ((0, 1), (1, 2), (0, 0)):            # la sabe · la falla · se la inventa
            pid = r["pregunta"]["id"]
            c = preguntas.app("responder", {"id": pid, "n": elijo}, hoy)
            self.assertEqual((c["acierto"], c["buena"], c["donde"]), (elijo == 0, 0, "Tema 4 · § 1"))
            self.assertIsNone(preguntas.app("responder", {"id": pid, "n": 0}, hoy))      # dos veces, no
            r = preguntas.app("seguir", {"id": pid, "n": como}, hoy)
        self.assertIsNone(r["pregunta"])
        self.assertTrue(r["fin"].startswith("1 de 3"))
        self.assertEqual(sorted(p["fallos"] for p in preguntas.leer()["preguntas"]), [0, 1, 1])

    def _mas(self, n):
        d = preguntas.leer()
        d["preguntas"] = [dict(self.NUEVA, id=str(i)) for i in range(n)]
        preguntas.guardar(d)

    def test_para_el_iphone_varios_y_con_su_respuesta(self):
        hoy = date(2026, 12, 24)
        self._mas(7)
        ts = preguntas.tandas("programacion", hoy)
        self.assertEqual(([len(t) for t in ts], len({p["id"] for t in ts for p in t})), ([3, 3, 1], 7))       # sin repetir ninguna
        self.assertEqual({k: ts[0][0][k] for k in ("bien", "porque", "donde", "repaso")}, {"bien": 0, "porque": "Porque sí", "donde": "Tema 4 · § 1", "repaso": False})
        self.assertEqual(preguntas.tandas("programacion", hoy), ts)                                         # las mismas: no hay que volver a mandarlas
        preguntas.anotar(ts[0][0]["id"], 0, 1, hoy)
        self.assertNotIn(ts[0][0]["id"], [p["id"] for t in preguntas.tandas("programacion", hoy) for p in t])
        self.assertEqual(preguntas.tandas("nada", hoy), [])

    def test_contestar_lejos_apunta_lo_mismo(self):
        hoy = date(2026, 12, 24)
        for elijo, como in ((0, 1), (1, 2), (0, 0)):
            with self.subTest(como=como):
                self._mas(1)
                preguntas.app("empezar", {"asig": "programacion"}, hoy)
                preguntas.app("responder", {"id": "0", "n": elijo}, hoy)
                preguntas.app("seguir", {"id": "0", "n": como}, hoy)
                aqui = preguntas.leer()["preguntas"]
                self._mas(1)
                self.assertEqual(preguntas.anotar("0", elijo, como, hoy), "programacion")
                self.assertEqual(preguntas.leer()["preguntas"], aqui)
        self._mas(1)
        for mal in (("9", 0, 1), ("0", 5, 2), ("0", None, 1), ("0", 0, 7), ("0", 1, 1), ("0", 0, 2)):         # «lo sabía» fallándola, no
            self.assertIsNone(preguntas.anotar(*mal, hoy), mal)
        preguntas.anotar("0", 1, 3, hoy)
        self.assertEqual([(p["mala"], p["veces"]) for p in preguntas.leer()["preguntas"]], [(True, 0)])
        self.assertIsNone(preguntas.anotar("0", 0, 1, hoy))

    def test_la_que_llega_tarde_cuenta_el_dia_en_que_se_contesto(self):
        for dia, vista in (("2026-12-22", "2026-12-22"), ("2026-01-01", "2026-12-16"), ("2030-01-01", "2026-12-24"), ("ayer", "2026-12-24")):
            self._mas(1)
            with mock.patch.object(nucleo, "ahora", lambda: datetime(2026, 12, 24, 10, 0)):
                self.assertTrue(rutas.hacer_test_hecho({"id": "0", "n": 1, "como": 2, "dia": dia})["ok"])
            self.assertEqual(preguntas.leer()["preguntas"][0]["vista"], vista)

    def test_si_en_el_iphone_no_quedan_se_sacan_mas(self):
        with mock.patch.object(rutas, "_preparar", return_value=True) as saca:
            self.assertEqual(rutas.hacer_test_hecho({"que": "mas", "asig": "programacion"}), {"ok": True, "preparando": True})
            self.assertEqual(rutas.hacer_test_hecho({"que": "mas", "asig": "../x"}), {"ok": True, "preparando": False})
        self.assertEqual([c[0][0] for c in saca.call_args_list], ["programacion"])

    def test_lo_raro_no_rompe_nada(self):
        hoy = date(2026, 12, 24)
        for que, p in (("responder", {}), ("responder", {"id": "0", "n": "1"}), ("responder", {"id": "0", "n": True}), ("seguir", {"id": "0", "n": 1}), ("borrar", {"id": "0", "n": 1})):
            self.assertIsNone(preguntas.app(que, p, hoy))
        self.assertFalse(rutas.test({"que": "empezar", "asig": "../x"})["ok"])

    def test_dos_procesos_no_se_pisan(self):
        orden = ("import sys; sys.path[:0]=%r; import preguntas; preguntas.BANCO=%r\n"
                 "for _ in range(40):\n    with preguntas.CANDADO:\n        d=preguntas.leer(); d['cuenta']=d.get('cuenta',0)+1; preguntas.guardar(d)"
                 % ([os.path.join(RAIZ, "automaticas"), os.path.join(RAIZ, "panel")], preguntas.BANCO))
        ps = [subprocess.Popen([sys.executable, "-c", orden]) for _ in range(3)]
        self.assertEqual([p.wait() for p in ps], [0, 0, 0])
        self.assertEqual(preguntas.leer()["cuenta"], 120)


class CodigoNuevo(unittest.TestCase):
    """El panel se reinicia solo cuando cambia su código, pero no a medio copiar ni con uno que no arranca."""

    class Srv:
        reiniciar = False
        def quieto(self, tope): self.espero = tope
        def shutdown(self): self.cerrado = True

    def vigila(self, miradas, bien=((True, ""),)):
        srv, bien = self.Srv(), iter(bien)
        with mock.patch.object(servidor, "ficheros_cargados", lambda: ["x"]), mock.patch.object(servidor.time, "sleep"), \
                mock.patch.object(servidor, "horas", mock.Mock(side_effect=miradas)), mock.patch("builtins.print"), \
                mock.patch.object(servidor, "arranca_bien", mock.Mock(side_effect=lambda: next(bien))) as prueba:
            try:
                servidor.vigilar_codigo(srv)
            except StopIteration:       # se acaban las miradas: seguía vigilando
                pass
        return srv, prueba.call_count

    def test_sin_cambios_no_hace_nada(self):
        srv, veces = self.vigila([1, 1, 1, 1])
        self.assertEqual((srv.reiniciar, veces), (False, 0))

    def test_espera_a_que_acabe_de_copiarse(self):
        srv, veces = self.vigila([1, 2, 3, 3, 3])
        self.assertEqual((srv.reiniciar, veces, srv.cerrado, srv.espero), (True, 1, True, 150))
        self.assertFalse(self.vigila([1, 2, 3, 4])[0].reiniciar)

    def test_si_esta_roto_sigue_con_el_viejo_hasta_que_se_arregle(self):
        srv, veces = self.vigila([1, 2, 2, 2, 2], [(False, "SyntaxError")])
        self.assertEqual((srv.reiniciar, veces), (False, 1))
        srv, veces = self.vigila([1, 2, 2, 2, 3, 3], [(False, "SyntaxError"), (True, "")])
        self.assertEqual((srv.reiniciar, veces), (True, 2))

    def test_sabe_que_codigo_usa(self):
        fs = {os.path.basename(f) for f in servidor.ficheros_cargados()}
        self.assertLessEqual({"servidor.py", "datos.py", "hecho.py", "sesiones.py", "repasar.py", "preguntas.py"}, fs)


class RepasoConExamen(unittest.TestCase):
    def test_solo_de_lo_que_tiene_examen(self):
        voc = lambda a: [{"en": a + str(i), "es": "x"} for i in range(9)]
        with mock.patch.object(estudios, "vocabulario", voc), mock.patch.object(estudios, "tarjetas_propias", lambda a: []), \
                mock.patch.object(nucleo, "ASIGNATURAS", {"a": "A", "b": "B"}):
            solo = estudios.repaso(date(2026, 12, 24), 6, [{"asignatura": "b", "dias": 20}, {"asignatura": "a", "dias": 90}])
            self.assertEqual({t["asig"] for t in solo["lista"]}, {"B"})
            self.assertEqual({t["asig"] for t in estudios.repaso(date(2026, 12, 24), 18)["lista"]}, {"A", "B"})


class MarcarHecho(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.ruta = os.path.join(self.dir, "TAREAS.md")
        self.fila = "| [ ] | 2026-12-22 | | Llamar al banco |"
        with open(self.ruta, "w", encoding="utf-8") as f:
            f.write("# Tareas\n\n| | Fecha | Hora | Qué |\n|---|---|---|---|\n%s\n" % self.fila)
        os.chmod(self.ruta, 0o640)

    def tearDown(self):
        shutil.rmtree(self.dir)

    def test_marca_una_vez_y_conserva_permisos(self):
        h = nucleo.huella(self.fila)
        ok, info, nueva = hecho._cambiar_fila(self.ruta, h, "[ ]", "[x]")
        self.assertTrue(ok, info)
        self.assertTrue(nueva.startswith("| [x] |"))
        with open(self.ruta, encoding="utf-8") as f:
            self.assertIn(nueva, f.read())
        self.assertEqual(stat.S_IMODE(os.stat(self.ruta).st_mode), 0o640)
        ok, info, _ = hecho._cambiar_fila(self.ruta, h, "[ ]", "[x]")   # la huella ya no es la misma fila
        self.assertFalse(ok)

    def test_marca_y_deshace_una_fila_sin_casilla(self):
        fila = "| | 2026-12-23 | | Pedir cita |"
        with open(self.ruta, "a", encoding="utf-8") as f:
            f.write(fila + "\n")
        ok, info, nueva = hecho._cambiar_fila(self.ruta, nucleo.huella(fila), "[ ]", "[x]")
        self.assertEqual((ok, nueva), (True, "| [x] | 2026-12-23 | | Pedir cita |"), info)
        ok, info, nueva = hecho._cambiar_fila(self.ruta, nucleo.huella(nueva), "[x]", "[ ]")
        self.assertEqual((ok, nueva), (True, "| [ ] | 2026-12-23 | | Pedir cita |"), info)

    def test_lo_de_cada_dia_no_se_cierra(self):
        fila = "| [ ] | 2026-11-30 | varias | 🪴 **Casa: regar las plantas, cada día hasta ~2027-01-20.** Avisos puestos |"
        with open(self.ruta, "a", encoding="utf-8") as f:
            f.write(fila + "\n")
        with mock.patch.object(hecho, "_ruta", lambda c: self.ruta), mock.patch.object(hecho, "_cambiar_fila") as cambiar:
            ok, r = hecho.marcar("tareas", nucleo.huella(fila))
        self.assertFalse(ok)
        self.assertIn("cada día", r["info"])
        cambiar.assert_not_called()


class Privado(unittest.TestCase):
    """El buscador y «abrir fichero» no enseñan lo privado, y solo abren notas de texto."""

    def setUp(self):
        self.dev = tempfile.mkdtemp()
        for rel, texto in {"universidad/apuntes.md": "integral de prueba",
                           "personal/mente/promesas.md": "integral privada",
                           "personal/diario/2026-12-20.md": "integral del diario",
                           "personal/secreto/nota.md": "integral con marca",
                           "personal/secreto/.privado": "",
                           "proyectos/x/lanzar.command": "echo hola",
                           "proyectos/x/notas.txt": "integral en txt"}.items():
            ruta = os.path.join(self.dev, rel)
            os.makedirs(os.path.dirname(ruta), exist_ok=True)
            with open(ruta, "w", encoding="utf-8") as f:
                f.write(texto)
        self.fuera = tempfile.mkdtemp()
        with open(os.path.join(self.fuera, "fuera.md"), "w") as f:
            f.write("fuera")
        os.symlink(os.path.join(self.fuera, "fuera.md"), os.path.join(self.dev, "universidad", "enlace.md"))
        self.parches = [mock.patch.object(nucleo, "DEV", self.dev),
                        mock.patch.object(entrada, "ENTRADA", os.path.join(self.dev, "universidad", "entrada")),
                        mock.patch.object(nucleo, "CACHE", os.path.join(self.dev, "cache"))]
        for p in self.parches:
            p.start()
        buscador._indice["hora"] = 0

    def tearDown(self):
        for p in self.parches:
            p.stop()
        buscador._indice["hora"] = 0
        buscador._indice["lineas"] = []
        shutil.rmtree(self.dev)
        shutil.rmtree(self.fuera)

    def test_es_privada(self):
        self.assertTrue(buscador.es_privada("personal/mente/promesas.md"))
        self.assertTrue(buscador.es_privada("personal/diario"))
        self.assertTrue(buscador.es_privada("personal/secreto/nota.md"))     # por la marca .privado
        self.assertFalse(buscador.es_privada("personal/mentes/x.md"))         # parecido no es igual
        self.assertFalse(buscador.es_privada("universidad/apuntes.md"))

    def test_el_buscador_no_ve_lo_privado(self):
        rutas = {r["ruta"] for r in buscador.buscar("integral")}
        self.assertEqual(rutas, {"universidad/apuntes.md", "proyectos/x/notas.txt"})

    def test_abrir_solo_notas_de_texto(self):
        self.assertTrue(buscador.abrir_fichero("universidad/apuntes.md")[0])
        self.assertTrue(buscador.abrir_fichero("proyectos/x/notas.txt")[0])
        for rel in ("proyectos/x/lanzar.command", "personal/mente/promesas.md", "personal/secreto/nota.md",
                    "universidad/enlace.md", "../" + os.path.basename(self.fuera) + "/fuera.md", "", "no-existe.md"):
            self.assertFalse(buscador.abrir_fichero(rel)[0], rel)


class Resumen(unittest.TestCase):
    def test_hora_valida(self):
        casos = {"7:15": "07:15", "07:15": "07:15", "7.15": "07:15", "7h15": "07:15", " 8:05 ": "08:05",
                 "25:00": None, "7:75": None, "": None, None: None, "mañana": None}
        for entrada, sale in casos.items():
            self.assertEqual(resumen.hora_valida(entrada), sale, entrada)

    def test_una_parte_que_falla_no_tumba_el_resto(self):
        L = ["cabecera"]
        with mock.patch("sys.stderr"):
            resumen.seguro(L, lambda: 1 / 0)
        resumen.seguro(L, lambda: ["", "otra parte"])
        self.assertEqual(L, ["cabecera", "", "otra parte"])


class Telegram(unittest.TestCase):
    def test_si_no_entiende_el_html_va_en_texto_plano(self):
        llamadas = []

        def api(metodo, datos_=None, timeout=30):
            llamadas.append(dict(datos_))
            if "parse_mode" in datos_:
                raise telegram.ErrorTelegram("sendMessage: Bad Request: can't parse entities")
            return {"ok": True}
        with mock.patch.object(telegram, "api", api), mock.patch.object(telegram, "chat_id", lambda: 1):
            telegram.enviar("<b>Hola</b> &amp; a < b")
        self.assertEqual(len(llamadas), 2)
        self.assertEqual(llamadas[1]["text"], "Hola & a < b")

    def test_otro_error_no_se_disimula(self):
        def api(metodo, datos_=None, timeout=30):
            raise telegram.ErrorTelegram("sendMessage: Unauthorized")
        with mock.patch.object(telegram, "api", api), mock.patch.object(telegram, "chat_id", lambda: 1):
            with self.assertRaises(telegram.ErrorTelegram):
                telegram.enviar("hola")


class LoQueCorreSolo(unittest.TestCase):
    def test_solo_lo_instalado(self):
        with tempfile.TemporaryDirectory() as t, mock.patch.dict(nucleo.RUTAS, automaticas=os.path.join(t, "automaticas.json")):
            self.assertEqual(maquina.automaticas()["lista"], [], "recién instalado, ninguna")
            with open(os.path.join(t, "motor.json"), "w") as f:
                f.write('{"dentro": true, "encendidas": ["panel", "latido"]}')
            with open(os.path.join(t, "automaticas.json"), "w") as f:
                f.write('{"resumen": "2026-12-24 10:00"}')
            self.assertEqual([(x["nombre"], x["ultima"]) for x in maquina.automaticas()["lista"]], [("Resumen de la mañana", "2026-12-24 10:00"), ("Latido", "")],
                             "las encendidas, y las que hayan corrido")
            with open(os.path.join(t, "motor.json"), "w") as f:
                f.write('{"dentro": false, "encendidas": ["panel", "latido"]}')
            self.assertEqual([x["nombre"] for x in maquina.automaticas()["lista"]], ["Resumen de la mañana"], "quitado, ya no hace nada")


class Cuatrimestre(unittest.TestCase):
    """curso.json, si lo hay: el panel pasa solo de un cuatrimestre al siguiente."""

    def test_el_panel_cambia_solo(self):
        asig = lambda c, n, k: {"carpeta": c, "corto": n, "claves": [k]}
        curso = {"cuatrimestres": [{"cuatri": "curso-1/cuatri-2", "inicio": "2027-01-25", "asignaturas": [asig("logica", "Lógica", "logica")]},
                                   {"cuatri": "curso-1/cuatri-1", "inicio": "2026-09-01", "asignaturas": [asig("calculo", "Cálculo", "calculo")]}]}
        with tempfile.TemporaryDirectory() as t:
            for dia, carpeta, cuatri in (("2026-12-21", "calculo", "cuatri-1"), ("2027-02-01", "logica", "cuatri-2"), ("2026-01-01", "calculo", "cuatri-1")):      # antes del primero, el primero
                with open(os.path.join(t, "curso.json"), "w", encoding="utf-8") as f:
                    json.dump(curso, f)
                with mock.patch.multiple(nucleo, ORG=t, CUATRI="", ASIGNATURAS={}, CLAVES_ASIG=[]), mock.patch.dict(os.environ, {"URSA_AHORA": dia + " 09:00"}):
                    nucleo.refrescar_curso()
                    self.assertEqual((list(nucleo.ASIGNATURAS), nucleo.CLAVES_ASIG), ([carpeta], [(carpeta, (carpeta,))]))
                    self.assertTrue(nucleo.CUATRI.endswith(os.path.join("curso-1", cuatri)))
            with open(os.path.join(t, "curso.json"), "w") as f:
                f.write("{roto")
            with mock.patch.multiple(nucleo, ORG=t, ASIGNATURAS={"x": "X"}), mock.patch("sys.stderr"):      # roto: se queda con lo que tenía
                nucleo.refrescar_curso()
                self.assertEqual(nucleo.ASIGNATURAS, {"x": "X"})


class FalloDeSesion(unittest.TestCase):
    """es_de_la_sesion (lib.sh): con qué fallos se avisa de que hay que volver a entrar en Claude."""

    def es(self, motivo):
        lib = os.path.join(RAIZ, "automaticas", "lib.sh")
        codigo = 'eval "$(grep "^es_de_la_sesion()" "$1")"; es_de_la_sesion "$2"'
        return subprocess.run(["/bin/zsh", "-c", codigo, "_", lib, motivo]).returncode == 0

    def test_motivos(self):
        self.assertTrue(self.es("Failed to authenticate: OAuth session expired and could not be refreshed"))
        self.assertTrue(self.es("Invalid API key · Please run /login"))
        self.assertFalse(self.es("sin Gmail: no hay conector"))
        self.assertFalse(self.es("no era un JSON: hola"))


class SinCupo(unittest.TestCase):
    """El borrador de verdad (borrador-manana.sh) cuando a Claude no le queda cupo: ni espera ni insiste; deja dicho cuándo repetirse. Lo de fuera,
    de mentira, y como si fueran las 22:30."""
    LIB = """URSA="$D"; ESTADO="$D/estado"; LOG="$ESTADO/errores"; ORGANIZADOR="$D/organizador"; URSA_ESPERA=0
for f in sin_cupo claude_dos_intentos es_de_la_sesion; do eval "$(sed -n "/^$f() {/,/^}/p" "$DE_VERDAD/automaticas/lib.sh")"; done
marcar() { :; }; esperar_despierto() { :; }; esperar_api() { :; }
log() { echo "$*" >> "$ESTADO/registro"; }
avisar() { echo "$1" >> "$ESTADO/avisos"; }
claude_solo_lee() { echo 1 >> "$ESTADO/veces"; echo "$DICE"; return 1; }
date() { [ "$1" = "+%-H" ] && echo 22 || command date "$@"; }
"""

    def corre(self, dice, con_skill=True, motor="1", van="0"):
        with tempfile.TemporaryDirectory() as d:
            def pon(ruta, texto):
                os.makedirs(os.path.dirname(os.path.join(d, ruta)), exist_ok=True)
                with open(os.path.join(d, ruta), "w", encoding="utf-8") as f:
                    f.write(texto)

            def lee(f):
                try:
                    with open(os.path.join(d, "estado", f), encoding="utf-8") as x:
                        return x.read().splitlines()
                except FileNotFoundError:
                    return []
            pon("estado/nada", "")
            pon("automaticas/lib.sh", self.LIB)
            pon("automaticas/claude.py", "import runpy\nrunpy.run_path(%r, run_name='__main__')\n" % os.path.join(RAIZ, "automaticas", "claude.py"))
            pon("automaticas/reordenar.py", "import os, sys\nprint(os.environ['DICE'])\nsys.exit(1)\n")
            shutil.copy(os.path.join(RAIZ, "automaticas", "borrador-manana.sh"), os.path.join(d, "automaticas"))
            if con_skill:
                pon("organizador/.claude/skills/cierre-del-dia/SKILL.md", "## El borrador automático de las 22:30\n")
            subprocess.run(["/bin/zsh", os.path.join(d, "automaticas", "borrador-manana.sh")], capture_output=True, timeout=30,
                           env=dict(os.environ, D=d, DE_VERDAD=RAIZ, DICE=dice, URSA_MOTOR=motor, URSA_OTRA_VEZ=van))
            return len(lee("veces")), lee("otra-vez-borrador.txt"), lee("registro")[-1], lee("avisos")

    LIMITE = "You've hit your session limit · resets 11:30pm (Europe/Madrid)"
    HORA = r"^\d{4}-\d\d-\d\d \d\d:\d\d$"

    def test_no_insiste_y_deja_la_hora(self):
        veces, hora, dice, avisos = self.corre(self.LIMITE)
        self.assertEqual((veces, len(hora), avisos), (1, 1, ["cierre"]))
        self.assertRegex(hora[0], self.HORA)
        self.assertIn("se repite en", dice)                                 # el verificador no lo cuenta como fallo
        self.assertEqual(self.corre(self.LIMITE, van="1")[3], [])           # al repetirse, no avisa otra vez del cierre

    def test_sin_la_skill_tambien(self):
        dice = "🪫 Se ha acabado el cupo de Claude, vuelve a las 23:30. /ahora, /hoy y /espera no lo necesitan."
        _, hora, _, avisos = self.corre(dice, con_skill=False)
        self.assertRegex(hora[0], self.HORA)
        self.assertEqual(avisos, ["cierre"])

    def test_lo_demas_como_siempre(self):
        """Con otro fallo, sin nadie que la repita o después de tres veces: dos intentos, y apuntado."""
        for a in (dict(dice="Can't reach the API server"), dict(dice=self.LIMITE, motor=""), dict(dice=self.LIMITE, van="3")):
            veces, hora, dice, _ = self.corre(**a)
            self.assertEqual((veces, hora), (2, []), a)
            self.assertIn("falló 2 veces", dice)


class LoQueUsanDesdeFuera(unittest.TestCase):
    """Nombres del panel que usan los scripts de otras carpetas. Al repartir `datos.py` se perdió uno, y nadie se quejaba (25 dic)."""

    def test_datos_conserva_sus_nombres(self):
        import datos
        fuera = os.path.join(nucleo.DEV, "organizador", ".claude", "skills", "organizar", "scripts", "examenes-sin-plan.py")
        usa = {"examenes", "plazos", "leer"}
        if os.path.exists(fuera):
            usa |= set(re.findall(r"\bdatos\.([a-z_]+)\(", nucleo.leer(fuera)))
        self.assertEqual([x for x in sorted(usa) if not callable(getattr(datos, x, None))], [])


if __name__ == "__main__":
    unittest.main()
