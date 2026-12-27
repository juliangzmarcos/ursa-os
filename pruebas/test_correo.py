# -*- coding: utf-8 -*-
"""test_correo.py — la tarea del correo entera, con un Claude de mentira y sin red (26 dic): lo de la mañana y lo de la tarde se ven los dos."""
import os
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
import maquina   # noqa: E402
import nucleo   # noqa: E402

DICEN = {"claude": 'case "$*" in "auth status") echo \'{"loggedIn": true}\';; *) cat "$(dirname "$0")/contesta";; esac', "pmset": "echo Graphics", "curl": "printf 200",
         "osascript": "echo permitido", "security": "exit 1", "open": "exit 1"}


class Correo(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.t = t.name
        for n, hace in DICEN.items():
            with open(os.path.join(self.t, n), "w") as f:
                f.write("#!/bin/sh\n%s\n" % hace)
            os.chmod(f.name, 0o755)
        p = mock.patch.dict(nucleo.RUTAS, automaticas=os.path.join(self.t, "estado", "automaticas.json"))
        p.start()
        self.addCleanup(p.stop)

    def mira(self, contesta):
        with open(os.path.join(self.t, "contesta"), "w", encoding="utf-8") as f:
            f.write(contesta + "\n")
        env = {k: v for k, v in os.environ.items() if not k.startswith("URSA_")}
        env.update(PATH=self.t + ":/usr/bin:/bin:/usr/sbin:/sbin", HOME=self.t, URSA_ESTADO=os.path.join(self.t, "estado"), URSA_CONFIG=os.path.join(RAIZ, "pruebas", "ursaos.json"),
                   URSA_CLAUDE=os.path.join(self.t, "claude"), URSA_ESPERA="0")
        os.makedirs(os.path.join(self.t, "dev", "organizador"), exist_ok=True)
        subprocess.run(["/bin/zsh", os.path.join(RAIZ, "automaticas", "correo.sh")], env=env, capture_output=True, timeout=30)
        return [(c["asunto"], c["que"]) for c in maquina.automaticas()["correo"]]

    def test_lo_de_la_manana_sigue_por_la_tarde(self):
        aula, charla = ("Cambio de aula", "Óptica pasa a la 2.1.C05"), ("Charla del jueves", "se aplaza una semana")
        self.assertEqual(self.mira("NORMAL|%s|%s" % aula), [aula])
        self.assertEqual(self.mira("NADA"), [aula])
        self.assertEqual(self.mira("NORMAL|%s|%s\nNORMAL|%s|%s" % (charla + aula)), [charla, aula], "lo último, primero, y nada dos veces")

    def test_lo_de_otro_dia_ya_no(self):
        self.mira("NORMAL|Cambio de aula|Óptica pasa a la 2.1.C05")
        ruta = os.path.join(self.t, "estado", "correo-ultimo.md")
        with open(ruta, encoding="utf-8") as f:
            hoy = f.read()
        with open(ruta, "w", encoding="utf-8") as f:
            f.write(hoy.replace(datetime.now().strftime("%Y-%m-%d"), (datetime.now() - timedelta(days=2)).strftime("%Y-%m-%d")))
        self.assertEqual(maquina.automaticas()["correo"], [])
        self.assertEqual(self.mira("NORMAL|Tutoría|el lunes a las 12"), [("Tutoría", "el lunes a las 12")])

    def test_dura_hasta_las_cinco_de_la_madrugada(self):
        os.makedirs(os.path.join(self.t, "estado"))
        with open(os.path.join(self.t, "estado", "correo-ultimo.md"), "w", encoding="utf-8") as f:
            f.write("# Correo · 2026-12-26 09:05\n\n- NORMAL|Beca|abre el plazo\n")
        for hora, salen in (("2026-12-26 23:50", 1), ("2026-12-27 00:35", 1), ("2026-12-27 05:01", 0)):
            with mock.patch.dict(os.environ, URSA_AHORA=hora):
                self.assertEqual(len(maquina.automaticas()["correo"]), salen, hora)

    def test_lo_urgente_no_sale_aqui(self):
        os.makedirs(os.path.join(self.t, "estado"))
        with open(os.path.join(self.t, "estado", "correo-ultimo.md"), "w", encoding="utf-8") as f:
            f.write("# Correo · %s\n\n- URGENTE|Examen|mañana en otra aula\n- NORMAL|Beca|abre el plazo\n- esto no es nada\n" % datetime.now().strftime("%Y-%m-%d %H:%M"))
        self.assertEqual(maquina.automaticas()["correo"], [{"asunto": "Beca", "que": "abre el plazo"}])


if __name__ == "__main__":
    unittest.main()
