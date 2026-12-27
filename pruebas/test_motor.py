# -*- coding: utf-8 -*-
"""Pruebas del motor (motor.py): a qué hora toca cada cosa, qué arranca y qué para. Con programas de mentira."""
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from datetime import datetime, timedelta
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "automaticas"))
import motor      # noqa: E402


def hasta(f, tope=8):
    fin = time.time() + tope
    while time.time() < fin:
        if f():
            return True
        time.sleep(0.05)
    return False


def vivo(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


class Base(unittest.TestCase):
    def setUp(self):
        self.d = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.d, True)
        r = lambda *x: os.path.join(self.d, *x)      # noqa: E731
        self.r = r
        for c in ("automaticas", "panel/cache", "estado"):
            os.makedirs(r(c))
        for f in ("motor.py", "lanzar.py", "ursaos-bot"):
            shutil.copy(os.path.join(RAIZ, "automaticas", f), r("automaticas", f))
        # El panel y el bot apuntan que viven y se quedan; las tareas apuntan y acaban
        for f in ("panel/servidor.py", "automaticas/bot.py"):
            self.pon(f, "import os, time\nopen(%r, 'a').write('%%s\\n' %% os.getpid())\ntime.sleep(60)\n" % r(os.path.basename(f) + ".vivo"))
        self.pon("automaticas/resumen.sh", "echo $$ >> '%s'\n" % r("resumen.vivo"))
        self.pon("automaticas/correo.sh", "echo $$ >> '%s'\nsleep 60 & wait\n" % r("correo.vivo"))
        self.pon("abrir", "#!/bin/sh\necho 1 >> '%s'\n" % r("abierta.vivo"))
        os.chmod(r("abrir"), 0o755)
        self.env = dict(os.environ, URSA_ESTADO=r("estado"), URSA_OPEN=r("abrir"))
        self.env.pop("URSA_REABRIR", None)
        for k, v in dict(AQUI=r("automaticas"), URSA=self.d, ESTADO=r("estado"), CONFIG=r("estado", "motor.json"), VA=r("estado", "motor-va.json"),
                         HORAS=r("estado", "motor-horas.json")).items():
            m = mock.patch.object(motor, k, v)
            m.start()
            self.addCleanup(m.stop)

    def pon(self, f, texto):
        with open(self.r(f), "w", encoding="utf-8") as h:
            h.write(texto)

    def veces(self, quien):
        try:
            with open(self.r(quien + ".vivo")) as f:
                return [int(x) for x in f.read().split()]
        except OSError:
            return []


class Horas(unittest.TestCase):
    def pieza(self, id):
        return next(p for p in motor.PIEZAS if p.id == id)

    def test_la_ultima_y_la_proxima(self):
        c, t = self.pieza("correo"), datetime(2027, 5, 12, 11, 0)
        self.assertEqual((c.tocaba(t), c.toca(t)), (datetime(2027, 5, 12, 9, 5), datetime(2027, 5, 12, 15, 30)))
        t = datetime(2027, 5, 12, 7, 0)
        self.assertEqual((c.tocaba(t), c.toca(t)), (datetime(2027, 5, 11, 20, 0), datetime(2027, 5, 12, 9, 5)))
        self.assertEqual(c.tocaba(datetime(2027, 5, 12, 9, 5)), datetime(2027, 5, 12, 9, 5))      # en punto, ya

    def test_los_domingos(self):
        r = self.pieza("revision")
        self.assertEqual((r.tocaba(datetime(2027, 5, 12, 11, 0)), r.toca(datetime(2027, 5, 12, 11, 0))), (datetime(2027, 5, 9, 20, 0), datetime(2027, 5, 16, 20, 0)))
        self.assertEqual(r.toca(datetime(2027, 5, 16, 20, 0)), datetime(2027, 5, 23, 20, 0))

    def test_cada_cinco_minutos(self):
        r, t = self.pieza("resumen"), datetime(2027, 5, 12, 6, 58, 31)
        self.assertEqual((r.tocaba(t), r.toca(t)), (datetime(2027, 5, 12, 6, 55), datetime(2027, 5, 12, 7, 0)))


class EnMarcha(Base):
    def setUp(self):
        super().setUp()
        motor.configurar(True, {"bot", "resumen", "correo"})
        self.m = motor.Motor()
        self.addCleanup(lambda: self.m.apaga(list(self.m.van), 1))

    def test_enciende_lo_que_esta_siempre_y_lo_demas_a_su_hora(self):
        t = datetime(2027, 5, 12, 9, 1)
        self.m.vuelta(t)
        self.assertEqual(sorted(self.m.van), ["bot", "panel"])                        # recién encendido no recupera lo de antes
        self.m.vuelta(t + timedelta(minutes=5))
        self.assertEqual(sorted(self.m.van), ["bot", "correo", "panel", "resumen"])
        self.assertTrue(hasta(lambda: self.veces("correo") and self.veces("resumen")))
        self.m.van["resumen"].wait(5)
        self.m.vuelta(t + timedelta(minutes=5, seconds=2))
        self.assertEqual((len(self.veces("correo")), "resumen" in self.m.van), (1, False))      # una vez, y la que acaba se recoge

    def test_lo_que_se_paso_con_el_mac_dormido(self):
        self.m.vuelta(datetime(2027, 5, 12, 8, 0))
        self.m.vuelta(datetime(2027, 5, 12, 12, 0))                                   # vuelve a mediodía: el correo de las 9:05 aún sirve
        self.assertIn("correo", self.m.van)
        self.m.apaga(["correo"], 1)
        self.m.vuelta(datetime(2027, 5, 13, 7, 0))                                    # el de las 20:00 de ayer, ya no
        self.assertNotIn("correo", self.m.van)
        self.assertEqual(motor.Motor().horas["correo"], datetime(2027, 5, 12, 20, 0))      # y si se apaga y se enciende, se acuerda de lo ya hecho

    def test_lo_que_se_corta_al_cerrar_la_app_vuelve_a_salir(self):
        """El 26 dic cerró la app con el latido a medias, y no volvió a salir hasta el día siguiente."""
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        self.m.vuelta(datetime(2027, 5, 12, 9, 5))
        self.assertTrue(hasta(lambda: self.veces("correo")))
        self.m.van["resumen"].wait(5)
        self.m.vuelta(datetime(2027, 5, 12, 9, 6))
        self.m.apaga(list(self.m.van), 1)
        self.m = motor.Motor()
        self.assertEqual((self.m.horas["correo"], self.m.horas["resumen"]), (datetime(2027, 5, 11, 20, 0), datetime(2027, 5, 12, 9, 5)))     # la que acabó, no
        self.m.vuelta(datetime(2027, 5, 12, 9, 40))
        self.assertIn("correo", self.m.van)
        self.m.van["correo"].terminate()
        self.m.van["correo"].wait(5)
        self.m.vuelta(datetime(2027, 5, 12, 9, 41))
        self.assertEqual(motor.Motor().horas["correo"], datetime(2027, 5, 12, 9, 5))                                                        # y una vez hecha, hecha está

    def test_sin_cupo_de_claude_se_repite_cuando_vuelve(self):
        """El 26 dic el borrador de las 22:30 pilló a Claude sin cupo hasta las 23:30: lo intentó dos veces en cinco minutos, y ya."""
        dejar = "echo $URSA_OTRA_VEZ >> '%s'\n[ $URSA_OTRA_VEZ = 1 ] || echo '2027-05-12 23:31' > '%s'\n"
        self.pon("automaticas/borrador-manana.sh", dejar % (self.r("borrador.vivo"), self.r("estado", "otra-vez-borrador.txt")))
        motor.configurar(True, {"panel", "borrador"})
        h = lambda dia, hora, minuto: datetime(2027, 5, dia, hora, minuto)      # noqa: E731
        va = lambda t: (self.m.vuelta(t), "borrador" in self.m.van and self.m.van["borrador"].wait(5))      # noqa: E731
        va(h(12, 22, 29)), va(h(12, 22, 30)), va(h(12, 22, 31))
        self.assertEqual((self.veces("borrador"), self.m.otras), ([0], {"borrador": (h(12, 23, 31), 1)}))
        self.assertEqual(motor.Motor().otras, self.m.otras)                           # si se cierra la app, se acuerda
        self.assertIn("lo repite a las 23:31", next(x["cuando"] for x in motor.lista()["piezas"] if x["id"] == "borrador"))
        va(h(12, 23, 30))
        self.assertEqual(self.veces("borrador"), [0])
        va(h(12, 23, 31)), va(h(12, 23, 32)), va(h(12, 23, 40))
        self.assertEqual((self.veces("borrador"), self.m.otras, "otra_vez" in motor.lee(motor.HORAS)), ([0, 1], {}, False))      # una vez, y listo
        self.m.otras["borrador"] = (h(13, 11, 0), 1)                                  # vuelve cuando ya no sirve: se dice que falló
        va(h(13, 11, 0))
        with open(self.r("estado", "automaticas.log"), encoding="utf-8") as f:
            self.assertIn("[borrador] falló: Claude no tenía cupo", f.read())
        self.m.otras["borrador"] = (h(13, 23, 0), 1)                                  # y si antes le toca otra vez, vale por las dos
        va(h(13, 22, 30))
        self.assertEqual((len(self.veces("borrador")), self.veces("borrador")[-1], self.m.otras), (3, 0, {}))

    def test_apagar_una_la_para_y_las_demas_siguen(self):
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        bot, panel = self.m.van["bot"].pid, self.m.van["panel"].pid
        self.assertTrue(motor.poner("bot", False)["ok"])
        self.m.vuelta(datetime(2027, 5, 12, 9, 1))
        self.assertEqual((vivo(bot), vivo(panel), sorted(self.m.van)), (False, True, ["panel"]))
        self.assertFalse(motor.poner("panel", False)["ok"])                          # sin el panel no hay app
        self.assertFalse(motor.poner("inventada", True)["ok"])

    def test_al_parar_una_tarea_se_va_tambien_lo_que_abrio(self):
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        self.m.vuelta(datetime(2027, 5, 12, 9, 5))
        grupo = self.m.van["correo"].pid
        de_ella = lambda: subprocess.run(["/usr/bin/pgrep", "-g", str(grupo)], capture_output=True, text=True).stdout.split()      # noqa: E731
        self.assertTrue(hasta(lambda: len(de_ella()) == 2))                          # el script y su «sleep», como con Claude
        self.m.apaga(["correo"], 1)
        self.assertTrue(hasta(lambda: not de_ella()))

    def test_si_se_cae_vuelve_y_si_no_arranca_se_dice(self):
        self.pon("automaticas/bot.py", "import sys\nsys.exit(1)\n")
        for _ in range(3):
            self.m.recoge()
            self.m.espera.clear()
            self.m.vuelta(datetime(2027, 5, 12, 9, 0))
            self.m.van["bot"].wait(10)
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        self.assertNotIn("bot", self.m.van)                                          # espera un rato antes de volver a probar
        self.assertEqual(next(p["fallo"] for p in motor.lista()["piezas"] if p["id"] == "bot"), "No consigue arrancar")
        self.pon("automaticas/bot.py", "import sys\nsys.exit(75)\n")
        self.m.espera.clear()
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        self.m.van["bot"].wait(10)
        self.m.vuelta(datetime(2027, 5, 12, 9, 0))
        self.assertIn("bot", self.m.van)                                             # «otra vez»: sin esperar


class Entero(Base):
    """El programa de verdad, en otro proceso."""

    def abre(self, *a, **env):
        p = subprocess.Popen([sys.executable, self.r("automaticas", "motor.py"), *a], env=dict(self.env, **env), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        def cierra():
            if p.poll() is None:
                p.terminate()
                p.wait(10)
        self.addCleanup(cierra)
        return p

    def test_al_cerrarlo_no_queda_nada(self):
        motor.configurar(True, {"bot"})
        p = self.abre()
        self.assertTrue(hasta(lambda: self.veces("bot.py") and self.veces("servidor.py")))
        self.assertTrue(hasta(lambda: motor.lista()["vivo"]))
        p.send_signal(signal.SIGTERM)
        self.assertEqual(p.wait(10), 0)
        self.assertFalse(any(vivo(x) for x in self.veces("bot.py") + self.veces("servidor.py")))
        self.assertFalse(motor.lista()["vivo"])

    def test_si_la_app_se_cae_se_apaga_solo(self):
        motor.configurar(True, {"bot"})
        for n in (1, 2):
            app = subprocess.Popen([sys.executable, "-c", "import os,subprocess,sys,time; subprocess.Popen([sys.executable, %r, '--padre', str(os.getpid())]); time.sleep(60)"
                                    % self.r("automaticas", "motor.py")], env=dict(self.env, URSA_REABRIR="/una.app"))
            self.assertTrue(hasta(lambda: len(self.veces("bot.py")) == n and len(self.veces("servidor.py")) == n))
            app.kill()
            app.wait()
            self.assertTrue(hasta(lambda: not motor.lista()["vivo"]))
            self.assertFalse(any(vivo(x) for x in self.veces("bot.py") + self.veces("servidor.py")))
        self.assertEqual(self.veces("abierta"), [1])                                 # se vuelve a abrir una vez, no en bucle

    def test_si_lo_paran_nada_mas_empezar_recoge_igual(self):
        motor.configurar(True, {"bot"})
        p = self.abre()
        self.assertTrue(hasta(lambda: (motor.lee(motor.VA).get("piezas") or {}).get("bot") and self.veces("bot.py")))
        p.kill()
        p.wait()
        q = self.abre()
        time.sleep(0.25)
        q.terminate()
        q.wait(15)
        self.assertFalse(any(vivo(x) for x in self.veces("bot.py") + self.veces("servidor.py")))

    def test_nunca_hay_dos_y_lo_que_quedo_suelto_se_recoge(self):
        motor.configurar(True, {"bot"})
        p = self.abre()
        self.assertTrue(hasta(lambda: (motor.lee(motor.VA).get("piezas") or {}).get("bot") and self.veces("bot.py")))
        p.kill()                                                                      # de golpe: el bot se queda solo
        p.wait()
        viejo = self.veces("bot.py")[0]
        self.assertTrue(vivo(viejo))
        self.abre()
        self.assertTrue(hasta(lambda: len(self.veces("bot.py")) == 2 and not vivo(viejo)))


if __name__ == "__main__":
    unittest.main()
