# test_config.py — ursaos.json (24 dic): que lo suyo salga de ahí, que uno mal escrito no pare nada y que valga para alguien que no es él.
import json
import os
import subprocess
import sys
import tempfile
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
import config   # noqa: E402


class Leer(unittest.TestCase):
    def lee(self, d):
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
            f.write(d if isinstance(d, str) else json.dumps(d))
        self.addCleanup(os.unlink, f.name)
        antes = list(config.AVISOS)
        self.addCleanup(lambda: config.AVISOS.__setitem__(slice(None), antes))
        c = config.leer(f.name)
        return c, list(config.AVISOS)

    def test_vacio_o_roto_arranca_igual(self):
        for malo in ("", "{", "[]", '"hola"', "{}"):
            c, avisos = self.lee(malo)
            self.assertEqual([a["nombre"] for a in c["areas"]], ["organizador"])
            self.assertTrue(c["raiz"].endswith("/dev"))
            self.assertEqual(bool(avisos), malo != "{}")
        config.leer("/no/existe.json")
        self.assertIn("va con lo de por defecto", config.AVISOS[0])

    def test_un_campo_mal_no_estropea_los_demas(self):
        c, avisos = self.lee({"nombre": "Ada", "raiz": 3, "areas": [{"nombre": "coche", "palabras": ["ITV", "taller"]}, 7, {"emoji": "x"}], "tiempo": {"ciudad": "Soria"}, "repositorio": "javascript:alert(1)"})
        self.assertEqual((c["nombre"], [a["nombre"] for a in c["areas"]], c["tiempo"], c["repositorio"]), ("Ada", ["coche"], {}, ""))
        self.assertEqual((c["areas"][0]["carpeta"], c["areas"][0]["letrero"], c["areas"][0]["palabras"]), ("coche", "Coche", "itv|taller"))
        self.assertEqual(len(avisos), 5)

    def test_nadie_se_sale_de_la_raiz(self):
        c, avisos = self.lee({"personal": "../../etc", "diario": "/etc/passwd", "proyectos": "~/x", "areas": [{"nombre": "a", "carpeta": "../a"}, {"nombre": "b", "carpeta": "x/../../b"}, {"nombre": "c", "carpeta": "uno/./dos/"}]})
        self.assertEqual((c["personal"], c["diario"], c["proyectos"]), ("", "", ""))
        self.assertEqual([a["carpeta"] for a in c["areas"]], ["uno/dos"])

    def test_ante_la_duda_lo_mas_privado(self):
        c, _ = self.lee({"areas": [{"nombre": "a", "privacidad": "secretísima"}, {"nombre": "b", "privacidad": "privada", "telegram": True}, {"nombre": "c", "privacidad": "discreta", "telegram": False}]})
        self.assertEqual([(a["privacidad"], a["telegram"]) for a in c["areas"]], [("privada", False), ("privada", False), ("discreta", False)])

    def test_palabras_mal_escritas(self):
        c, avisos = self.lee({"areas": [{"nombre": "a", "palabras": "coche|("}], "fuera": "(", "asignaturas": [["mates", "Mates", ["MATEMÁTICAS"]], "x", ["y"]], "calendarios": {"Curro": "cosa", "Clases": "clase"}})
        self.assertEqual((c["areas"][0]["palabras"], c["fuera"]), ("coche\\|\\(", "\\("))
        self.assertEqual((c["asignaturas"], c["calendarios"]), ([("mates", "Mates", ("matematicas",))], {"Curro": "personal", "Clases": "clase"}))
        self.assertEqual(len(avisos), 2)

    def test_los_que_hay_estan_bien(self):
        hay = [f for f in ("ursaos.json", "ursaos.ejemplo.json") if os.path.exists(os.path.join(RAIZ, f))]
        self.assertTrue(hay)
        for f in hay:
            c = config.leer(os.path.join(RAIZ, f))
            self.assertEqual(config.AVISOS, [], f)
            with open(os.path.join(RAIZ, f), encoding="utf-8") as h:
                self.assertEqual(set(json.load(h)) - set(config.DEFECTO), set(), "campos que nadie lee")
            self.assertIn(c["organizador"], [a["carpeta"] for a in c["areas"]])


OTRA = {"nombre": "Ada", "sobre": "enfermera", "raiz": None, "personal": "vida", "proyectos": "cosas", "dudas": "", "diario": "",
        "areas": [{"nombre": "organizador", "sala": "recepcion"}, {"nombre": "guardias", "carpeta": "trabajo/guardias", "emoji": "🏥", "palabras": ["guardia", "turno"], "sala": "enfermeria"},
                  {"nombre": "cuentas", "carpeta": "vida/cuentas", "privacidad": "privada"}]}
MAC_LIMPIO = r"""
import json, sys
sys.path[:0] = ["panel", "automaticas"]
import datos, nucleo
nucleo.ejecutar = lambda a, *b, **k: "[]" if "calendario.js" in str(a) else ""           # ni Calendario, ni Notas, ni git
import acciones, al_dia, buscador, servidor, bot, conversacion, resumen, organizador, noticias, sesiones
noticias.al_dia = lambda *a, **k: None
d = datos.todo()
errores = {k: v["error"] for k, v in d.items() if isinstance(v, dict) and v.get("error")}
al_dia.estado["datos"] = d
import os
os.environ["URSA_NO_LANZAR"] = "1"
print(json.dumps({"persona": d["persona"], "errores": errores, "mesas": [(m["nombre"], m["estado"], m["sala"], m["disfraz"]) for m in sesiones.oficina().get("mesas", [])],
    "area": acciones.lanzar("area", {"area": "guardias"}), "otra": acciones.lanzar("area", {"area": "../.."}), "organizar": acciones.lanzar("organizar", {}), "uni": acciones.lanzar("estudiar", {}),
    "yo": conversacion.INSTRUCCIONES[:60], "crear": any(h in conversacion.INSTRUCCIONES for h in ("«QUIEN»", "«CAL»", "«OTROS»")), "privada": buscador.es_privada("vida/cuentas/x.md"), "resumen": str(resumen.texto(nucleo.ahora()))}, ensure_ascii=False))
"""


SIETE_DIAS = r"""
import json, os, sys
from datetime import date, timedelta
sys.path[:0] = ["panel", "automaticas"]
import agenda, datos, noticias, nucleo
nucleo.ejecutar = lambda a, *b, **k: ""
noticias.al_dia = lambda *a, **k: None
agenda.calendario = lambda desde, hasta: [dict(inicio="%s 10:00" % d, fin="%s 11:00" % d, todoElDia=False, festivo=False, repite=False, titulo="Dentista", titulo_corto="Dentista", lugar="", notas="",
    calendario="", tipo="personal", asignatura=None) for d in (desde + timedelta(days=i) for i in range((hasta - desde).days + 1))]
sale = []
for i in range(7):
    hoy = date(2027, 5, 10) + timedelta(days=i)
    os.environ["URSA_AHORA"] = "%s 09:00" % hoy
    s = datos.todo()["semana"]
    de = lambda l, d: sum(e["inicio"][:10] == d.isoformat() for e in l)
    sale.append([s["lunes"], de(s["eventos"], hoy), de(s["eventos"] + s["siguiente"], hoy + timedelta(days=1)), len(s["eventos"])])
print(json.dumps(sale))
"""


class OtraPersona(unittest.TestCase):
    """Un Mac limpio: sin estudios, sin Telegram, sin la app de Claude y con otras carpetas."""
    def test_cada_dia_se_ve_lo_de_hoy_y_lo_de_manana(self):
        """El 27 dic, domingo, la app decía «Hoy no tienes nada con hora»: el panel daba ya la semana que empezaba al día siguiente."""
        with tempfile.TemporaryDirectory() as t:
            self.assertEqual(self.en_su_mac(os.path.realpath(t), SIETE_DIAS), [["2027-05-10", 1, 1, 7]] * 7)

    def en_su_mac(self, t, programa):
        for c in ("organizador", "trabajo/guardias", "vida/cuentas", "cosas", "estado"):
            os.makedirs(os.path.join(t, c))
        with open(os.path.join(t, "ursaos.json"), "w", encoding="utf-8") as f:
            json.dump(dict(OTRA, raiz=t), f)
        env = {k: v for k, v in os.environ.items() if not k.startswith("URSA_")}
        env.update(URSA_CONFIG=os.path.join(t, "ursaos.json"), URSA_ESTADO=os.path.join(t, "estado"), URSA_TELEGRAM=os.path.join(t, "telegram.json"), URSA_FICHAS=os.path.join(t, "no"),
                   URSA_TRANSCRIPCIONES=os.path.join(t, "no"), URSA_INDICE=os.path.join(t, "actividad.json"), URSA_HECHOS=os.path.join(t, "hechos.json"), URSA_CLAUDE="/usr/bin/false")
        r = subprocess.run([sys.executable, "-c", programa], cwd=RAIZ, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr[-1500:])
        return json.loads(r.stdout.strip().splitlines()[-1])

    def test_todo_arranca(self):
        with tempfile.TemporaryDirectory() as t:
            t = os.path.realpath(t)
            d = self.en_su_mac(t, MAC_LIMPIO)
            self.assertEqual((d["persona"]["nombre"], d["persona"]["estudios"], d["persona"]["raiz"]), ("Ada", "", t))
            self.assertEqual([a["texto"] for a in d["persona"]["accesos"]], ["Guardias", "Cuentas"])
            self.assertTrue(d["area"][0] and "guardias" in d["area"][1])
            self.assertEqual((d["otra"][0], d["uni"][0]), (False, False))
            self.assertTrue(d["organizar"][0] and "skill" not in d["organizar"][1], "no nombra una skill que no tiene")
            self.assertTrue({"estudiar", "inventario", "notas-de-voz"} <= set(d["persona"]["sin"]) and "organizar" not in d["persona"]["sin"], "los botones de estudiar, solo a quien estudia")
            self.assertIn("de Ada (enfermera)", d["yo"])
            self.assertFalse(d["crear"], "no queda ningún hueco por rellenar")
            self.assertTrue(d["privada"])
            self.assertEqual(set(d["errores"]) - {"bandeja"}, set())
            self.assertEqual(d["persona"]["nombre"], "Ada", "no quien lo tenga instalado aquí")
            self.assertIn("Buenos días, Ada", d["resumen"])


@unittest.skipUnless(os.path.isfile(os.path.join(RAIZ, "ursaos.json")), "UrsaOS sin instalar")
class ElDeEsteMac(unittest.TestCase):
    def test_se_lee_sin_avisos_y_las_carpetas_existen(self):
        r = subprocess.run([sys.executable, os.path.join(RAIZ, "panel", "config.py")], capture_output=True, text=True, env={k: v for k, v in os.environ.items() if k != "URSA_CONFIG"})
        self.assertEqual((r.returncode, r.stderr), (0, ""))
        with open(os.path.join(RAIZ, "ursaos.json"), encoding="utf-8") as f:
            d = json.load(f)
        for a in d["areas"]:
            self.assertTrue(os.path.isdir(os.path.join(os.path.expanduser(d["raiz"]), a["carpeta"])), a["carpeta"])


class CarpetaDePruebas(unittest.TestCase):
    def test_nada_se_escapa_a_la_de_verdad(self):
        """Con URSA_ESTADO, ni un módulo lee ni escribe en el estado/ de verdad (25 dic: los «hechos» sí, y habrían salido en una foto pública)."""
        import glob
        import re
        mal = []
        for r in glob.glob(os.path.join(RAIZ, "panel", "*.py")) + glob.glob(os.path.join(RAIZ, "automaticas", "*.py")):
            with open(r, encoding="utf-8") as f:
                mal += ["%s:%d" % (os.path.basename(r), n) for n, l in enumerate(f, 1) if re.search(r"""path\.join\([^()]*["']estado["']""", l) and "os.environ.get(" not in l]
        self.assertEqual(mal, [])


if __name__ == "__main__":
    unittest.main()
