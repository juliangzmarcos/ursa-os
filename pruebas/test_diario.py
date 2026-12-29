# -*- coding: utf-8 -*-
"""
El diario es suyo (29 dic 2026): UrsaOS no lo abre. Hasta ese día el panel lo leía entero y dejaba lo último en cache/estado.json, y las tareas de
Claude lo tenían a mano. Aquí se apunta cada fichero que se abre de verdad, con un diario de mentira que lleva una palabra que no puede salir.

La única excepción es la que cuenta docs/PRIVACIDAD.md: el Cierre del día mira el fichero de ese día y escribe en él su línea.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SECRETO = "ornitorrinco"
VIGILA = r"""
import builtins, io, json, os, sys
sys.path[:0] = ["panel", "automaticas"]
abiertos, de_verdad = [], builtins.open
def abre(f, *a, **k):
    if isinstance(f, (str, bytes, os.PathLike)) and "/diario/" in os.path.abspath(os.fsdecode(f)):
        abiertos.append(os.path.basename(os.fsdecode(f)))
    return de_verdad(f, *a, **k)
builtins.open = io.open = abre
import datos, noticias, nucleo
nucleo.ejecutar = lambda a, *b, **k: "[]" if "calendario.js" in str(a) else ""           # ni Calendario, ni Notas, ni git
noticias.al_dia = lambda *a, **k: None
from datetime import date, datetime
"""
AL_DIA = "import al_dia\nal_dia.CACHE = os.environ['URSA_CACHE']\n"


class ElDiario(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.t = os.path.realpath(t.name)
        for c in ("organizador", "casa/diario", "casa/cuentas", "estado", "cache"):
            os.makedirs(os.path.join(self.t, c))
        for d in ("2027-05-09", "2027-05-10", "2027-05-11"):
            with open(os.path.join(self.t, "casa", "diario", d + ".md"), "w", encoding="utf-8") as f:
                f.write("# Diario · %s\n\n## Bitácora\n- 20:00 · %s\n\n## Cierre del día\n**Bien:** %s\n**Costó:** %s\n**Mejorar:** %s\n" % ((d,) + (SECRETO,) * 4))
        with open(os.path.join(self.t, "ursaos.json"), "w", encoding="utf-8") as f:
            json.dump({"nombre": "Ada", "raiz": self.t, "personal": "casa", "diario": "casa/diario", "areas": [
                {"nombre": "organizador", "sala": "recepcion"}, {"nombre": "cuentas", "carpeta": "casa/cuentas", "privacidad": "privada"}]}, f)
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("URSA_")}
        self.env.update(URSA_CONFIG=self.en("ursaos.json"), URSA_ESTADO=self.en("estado"), URSA_CACHE=self.en("cache"), URSA_TELEGRAM=self.en("telegram.json"), URSA_FICHAS=self.en("no"),
                        URSA_TRANSCRIPCIONES=self.en("no"), URSA_INDICE=self.en("actividad.json"), URSA_HECHOS=self.en("hechos.json"), URSA_CLAUDE="/usr/bin/false",
                        URSA_NO_LANZAR="1", URSA_AHORA="2027-05-11 21:00")

    def en(self, *p):
        return os.path.join(self.t, *p)

    def corre(self, programa):
        r = subprocess.run([sys.executable, "-c", VIGILA + programa], cwd=RAIZ, env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr[-1500:])
        return json.loads(r.stdout.strip().splitlines()[-1])

    def cache(self):
        with open(self.en("cache", "estado.json"), encoding="utf-8") as f:
            return f.read()

    def test_el_panel_ni_lo_abre_ni_guarda_nada(self):
        self.assertEqual(self.corre(AL_DIA + "al_dia.recalcular(caros_tambien=True)\nal_dia.al_momento()\nprint(json.dumps(abiertos))"), [])
        self.assertNotIn(SECRETO, self.cache())
        self.assertNotIn("diario", json.loads(self.cache()))

    def test_lo_que_ya_estaba_guardado_se_va_al_arrancar(self):
        self.corre(AL_DIA + "al_dia.recalcular(caros_tambien=True)\nprint(1)")
        d = json.loads(self.cache())
        with open(self.en("cache", "estado.json"), "w", encoding="utf-8") as f:
            json.dump(dict(d, diario={"ultima": {"mejorar": SECRETO}}), f)
        self.assertIn(SECRETO, self.cache())
        self.corre(AL_DIA + "al_dia.primer_calculo()\nprint(1)")
        self.assertNotIn(SECRETO, self.cache())

    def test_el_resumen_sabe_si_hubo_algo_sin_abrirlo(self):
        p = "import resumen\nresumen.SESIONES = %r\nprint(json.dumps([resumen.ayer_vacio(date(2027, 5, d)) for d in (12, 20)] + abiertos))" % self.en("no")
        self.assertEqual(self.corre(p), [False, True])

    def test_el_cierre_solo_mira_el_de_ese_dia(self):
        self.assertEqual(self.corre("import cierre\ncierre.sesiones.oficina = lambda t: {'hoy': []}\ncierre.mira(nucleo.ahora(), {})\ncierre.apunta_bien(date(2027, 5, 11), 'Pan')\n"
                                    "print(json.dumps(sorted({x[:13] for x in abiertos})))"), ["2027-05-11.md"])

    def test_claude_no_puede_abrirlo_en_las_tareas(self):
        """Lo que se le pasa de verdad a `claude -p`, con el trozo de lib.sh que lo prepara."""
        lib, falso = os.path.join(RAIZ, "automaticas", "lib.sh"), self.en("claude")
        with open(falso, "w") as f:
            f.write('#!/bin/zsh\nprint -rl -- "$@"\n')
        os.chmod(falso, 0o755)
        with open(lib, encoding="utf-8") as f:
            s = f.read()
        trozo = s[s.index("SOLO_LEER="):s.index("NUNCA_APPLE=(")] + "NUNCA_APPLE=()\n" + re.search(r"^claude_solo_lee\(\) \{.*?^\}", s, re.M | re.S).group(0)
        r = subprocess.run(["/bin/zsh", "-c", 'eval "$(%s panel/config.py --tareas)"\nCLAUDE=%s URSA=/x LOG=/dev/null\nesperar_despierto() { :; }; esperar_api() { :; }; token_de_reserva() { :; }\n%s\n'
                            'claude_solo_lee "$ORGANIZADOR" "Hola"' % (sys.executable, falso, trozo)], cwd=RAIZ, env=self.env, capture_output=True, text=True, timeout=30)
        dice = r.stdout.splitlines()
        self.assertIn("Hola", dice, r.stderr)
        veda = dice.index("--disallowedTools")
        for c in ("casa/diario", "casa/cuentas"):
            self.assertIn("Read(/%s/**)" % self.en(c), dice[veda:])
        self.assertEqual([x for x in dice[:veda] if "diario" in x or "cuentas" in x], [])

    def test_ningun_encargo_dice_donde_esta(self):
        """En los .sh, de la carpeta del diario solo se pregunta si hay fichero de hoy."""
        for f in sorted(os.listdir(os.path.join(RAIZ, "automaticas"))):
            if f.endswith(".sh"):
                with open(os.path.join(RAIZ, "automaticas", f), encoding="utf-8") as h:
                    s = h.read().replace('DIARIO=""', "").replace("${DIARIO:+", "")
                self.assertEqual(re.findall(r'.{0,6}\$\{?DIARIO', s), ['\n[ -f "$DIARIO'.lstrip("\n")] if f == "borrador-manana.sh" else [], f)


if __name__ == "__main__":
    unittest.main()
