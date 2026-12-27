# -*- coding: utf-8 -*-
"""Lo que UrsaOS avisa (avisos.py, 23 dic): poco, entendible y una sola vez."""
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import unittest
from datetime import date, datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "automaticas"))
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import avisos    # noqa: E402
import sesion    # noqa: E402

HOY = date(2026, 12, 23)
SESION = "Claude de la terminal: sin sesión (las tareas fallarán) · en la terminal: claude auth login"
CORREO = "correo: la última vez falló (2026-12-21 20:00:09): sin Gmail · mira ~/dev/proyectos/ursa-os/estado/automaticas.log"
# De los que no hay quien entienda: al registro, y al móvil no
RUIDO = ["3 nombres fuera de la norma: universidad/curso-1/optica/ESTADO-final.md",
         "panel: corre con código viejo · reinícialo: launchctl kickstart -k gui/$(id -u)/local.ursaos.panel",
         "deporte: cambios sin guardar en git desde hace más de 7 días (3)", "permisos: aún no los ha pedido ninguna tarea",
         "datos: bloques con error: {'estado_clases': 'estado-clases.sh no respondió en 15 s, dos veces seguidas'}"]


class Avisos(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.addCleanup(self.t.cleanup)
        self.enviado = []
        for p in (mock.patch.object(avisos, "ESTADO", self.t.name),
                  mock.patch.object(avisos.telegram, "enviar", self.enviado.append),
                  mock.patch.object(avisos, "en_el_mac", lambda *a: self.fail("no tenía que salir en el Mac"))):
            p.start()
            self.addCleanup(p.stop)

    def test_lo_tecnico_no_le_llega(self):
        self.assertEqual(avisos.del_latido(RUIDO, HOY, {})[0], [])

    def test_lo_suyo_una_sola_vez(self):
        decir, vistos = avisos.del_latido([SESION] + RUIDO, HOY, {})
        self.assertEqual([t for t, _ in decir], ["🔑 Claude se ha desconectado"])
        self.assertEqual(avisos.del_latido([SESION], HOY + timedelta(days=1), vistos)[0], [])
        _, vistos = avisos.del_latido([], HOY + timedelta(days=2), vistos)          # arreglado: se olvida
        self.assertEqual(vistos, {})
        self.assertEqual(len(avisos.del_latido([SESION], HOY + timedelta(days=30), vistos)[0]), 1)

    def test_si_ya_lo_dijo_la_tarea_no_se_repite(self):
        self.assertEqual(avisos.del_latido([SESION], HOY, {}, sesion_avisada=True)[0], [])

    def test_un_fallo_suelto_se_espera_y_si_sigue_se_dice(self):
        vistos = {}
        for d, n in ((0, 0), (1, 0), (2, 1), (3, 0)):
            decir, vistos = avisos.del_latido([CORREO], HOY + timedelta(days=d), vistos)
            self.assertEqual(len(decir), n, d)

    def test_como_mucho_dos_y_el_resto_no_se_pierde(self):
        lista = [SESION, "permisos: Calendario: denegado · Recordatorios: permitido", "¡ojo! con otro Host responde 200 (debería ser 403)"]
        decir, vistos = avisos.del_latido(lista, HOY, {})
        self.assertEqual(len(decir), 2)
        self.assertEqual([t for t, _ in avisos.del_latido(lista, HOY + timedelta(days=1), vistos)[0]], ["🚨 Tu panel se podría ver desde fuera del Mac"])

    def test_ninguno_habla_en_tecnico(self):
        for _, _, titulo, texto in avisos.REGLAS:
            self.assertIsNone(re.search(r"\.py|\.sh|\.json|estado/|launchctl|\{|kickstart|log\b", titulo + texto), titulo)
            self.assertLess(len(avisos.plano(titulo + texto)), 220, titulo)

    def test_va_a_telegram_y_a_la_lista_de_la_app(self):
        with open(os.path.join(self.t.name, "l.json"), "w", encoding="utf-8") as f:
            json.dump({"avisos": [SESION] + RUIDO}, f)
        self.assertEqual(avisos.latido(f.name), "1 para él, de 6")
        self.assertEqual(avisos.latido(f.name), "0 para él, de 6")
        self.assertEqual(len(self.enviado), 1)
        a, = avisos.leer("avisos.json", [])
        self.assertEqual((a["id"], a["tipo"], a["titulo"]), (1, "roto", "🔑 Claude se ha desconectado"))
        self.assertNotIn("<", a["texto"])

    def test_sin_telegram_no_se_pierde(self):
        visto = []
        with mock.patch.object(avisos.telegram, "enviar", side_effect=avisos.telegram.ErrorTelegram("sin conexión")), \
                mock.patch.object(avisos, "en_el_mac", lambda *a: visto.append(a)):
            with mock.patch.object(avisos, "app_abierta", return_value=False):
                self.assertIn("solo en el Mac", avisos.mandar("cierre", "🌙 Cierre del día", "Cinco minutos."))
            with mock.patch.object(avisos, "app_abierta", return_value=True):
                self.assertIn("solo en la app", avisos.mandar("cierre", "🌙 Cierre del día", "Cinco minutos."))
        self.assertEqual(len(visto), 1)
        self.assertEqual([x["id"] for x in avisos.leer("avisos.json", [])], [1, 2])


class LaApp(unittest.TestCase):
    """Si está abierta, el aviso lo da ella. Las tareas las lanza la app, y pgrep no cuenta a quien te ha lanzado: decía que no (26 dic)."""

    def test_la_ve_quien_cuelga_de_ella(self):
        yo = subprocess.run(["ps", "-o", "command=", "-p", str(os.getpid())], capture_output=True, text=True).stdout.split(" ")[0].strip()
        with mock.patch.object(avisos, "APP", yo):                                    # este proceso hace de app: el que pregunta cuelga de él
            self.assertTrue(avisos.app_abierta())

    def test_otra_que_se_llame_igual_no_es_la_suya(self):
        with tempfile.TemporaryDirectory() as t:                                      # como la del simulador del iPhone o la de la demostración
            otra = os.path.join(t, "UrsaOS.app", "UrsaOS")
            p = subprocess.Popen(["/bin/bash", "-c", "exec -a '%s' /bin/sleep 20" % otra])
            try:
                with mock.patch.object(avisos, "APP", os.path.join(t, "Applications", "UrsaOS.app", "UrsaOS")):
                    self.assertFalse(avisos.app_abierta())
                with mock.patch.object(avisos, "APP", otra):
                    for _ in range(50):
                        if avisos.app_abierta():
                            break
                        time.sleep(0.05)
                    self.assertTrue(avisos.app_abierta())
            finally:
                p.kill()
                p.wait()


class SesionDeClaude(unittest.TestCase):
    """Que se sepa antes de que caduque: con la sesión caen a la vez el correo, el plan de mañana y el chat (25 dic)."""

    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.addCleanup(self.t.cleanup)
        self.enviado, self.dice = [], {"loggedIn": True, "email": "ada@example.com", "orgName": "Cosas de Ada"}
        self.claude = os.path.join(self.t.name, "claude")
        for p in (mock.patch.object(avisos, "ESTADO", self.t.name), mock.patch.object(avisos.telegram, "enviar", self.enviado.append),
                  mock.patch.dict(os.environ, {"URSA_CLAUDE": self.claude})):
            p.start()
            self.addCleanup(p.stop)

    def mira(self, dia, avisar=True):
        with open(self.claude, "w", encoding="utf-8") as f:
            f.write("#!/bin/sh\ncat <<'X'\n%s\nX\n" % (self.dice if isinstance(self.dice, str) else json.dumps(self.dice)))
        os.chmod(self.claude, 0o755)
        return sesion.mirar(date.fromisoformat(dia), avisar)

    def fallo(self, dia):
        with open(os.path.join(self.t.name, "aviso-sesion.txt"), "w", encoding="utf-8") as f:
            f.write(dia + "\n")

    def test_la_fecha_venga_como_venga(self):
        mediodia = datetime(2027, 1, 19, 12, 0)
        for x in ("2027-01-19T11:04:11.482Z", "2027-01-19T12:04:11+01:00", "2027-01-19", mediodia.timestamp(), int(mediodia.timestamp() * 1000), str(int(mediodia.timestamp()))):
            self.assertEqual(sesion.fecha(x), date(2027, 1, 19), x)
        for x in (None, "", "pronto", True, "2027-99-01", {}, 12):
            self.assertIsNone(sesion.fecha(x), x)

    def test_avisa_una_vez_y_unos_dias_antes(self):
        self.dice["loginExpiresAt"] = "2027-01-19T12:00:00Z"
        self.assertEqual(self.mira("2027-01-15"), "dentro, hasta el 2027-01-19")
        self.assertEqual(self.enviado, [])
        self.mira("2027-01-16")
        self.mira("2027-01-17")
        self.assertEqual(len(self.enviado), 1)
        self.assertIn("Dentro de 3 días Claude te pedirá entrar otra vez", self.enviado[0])
        self.dice["loginExpiresAt"] = "2027-02-16T12:00:00Z"      # ha vuelto a entrar: la cuenta empieza de nuevo
        self.mira("2027-01-18")
        self.mira("2027-02-15")
        self.assertEqual(len(self.enviado), 2)
        self.assertIn("Mañana Claude", self.enviado[1])

    def test_en_una_version_vieja_se_calcula(self):
        """Sin `loginExpiresAt`: treinta días desde el último fallo, y sin asegurarlo."""
        self.assertEqual(self.mira("2026-12-25"), "dentro")          # no se sabe desde cuándo: no se inventa
        self.fallo("2026-12-21")
        self.assertEqual(self.mira("2026-12-26"), "dentro, más o menos hasta el 2027-01-20")
        self.mira("2027-01-18")
        self.assertIn("Dentro de unos 2 días", self.enviado[0])
        self.assertEqual(self.mira("2027-01-25"), "dentro")          # duró más de lo calculado: ni se asegura ni se repite
        self.assertEqual(len(self.enviado), 1)
        self.fallo("2027-01-27")
        self.assertEqual(self.mira("2027-01-28"), "dentro, más o menos hasta el 2027-02-26")

    def test_fuera_y_otra_vez_dentro(self):
        self.dice = {"loggedIn": False}
        self.assertEqual(self.mira("2027-01-20"), "fuera")
        self.assertEqual(self.enviado, [])                          # de eso ya avisa el latido
        self.dice = {"loggedIn": True}
        self.assertEqual(self.mira("2027-01-21"), "dentro, más o menos hasta el 2027-02-20")

    def test_si_no_contesta_no_se_toca_nada(self):
        for x in ("Unknown command: auth", "[]", '{"otra": 1}'):
            self.dice = x
            self.assertEqual(self.mira("2027-01-18"), "no contesta")
        self.assertFalse(os.path.exists(os.path.join(self.t.name, "sesion.json")))

    def test_solo_mirar_no_apunta_ni_avisa(self):
        self.dice["loginExpiresAt"] = "2027-01-19T12:00:00Z"
        self.mira("2027-01-18", avisar=False)
        self.assertEqual(self.enviado, [])
        self.assertFalse(os.path.exists(os.path.join(self.t.name, "sesion.json")))

    def test_la_cuenta_de_nadie_se_guarda(self):
        self.dice["loginExpiresAt"] = "2027-01-19T12:00:00Z"
        sale = self.mira("2027-01-18")
        with open(os.path.join(self.t.name, "sesion.json"), encoding="utf-8") as f:
            todo = f.read() + sale + "".join(self.enviado)
        self.assertNotRegex(todo, "ada@|Cosas de Ada")


if __name__ == "__main__":
    unittest.main()
