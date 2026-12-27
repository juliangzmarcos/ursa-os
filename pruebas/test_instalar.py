# test_instalar.py — el instalador (24 dic), siempre en una carpeta de usuario inventada: que enseñe lo que va a hacer, que no pise nada y que lo que
# deja funcione de verdad.
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile
import threading
import types
import unittest
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "instalar"), os.path.join(RAIZ, "panel")]
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import instalar   # noqa: E402
import mirar   # noqa: E402
import poner   # noqa: E402
import estudios   # noqa: E402
import nucleo   # noqa: E402

ADA = {"nombre": " Ada  Byron ", "sobre": "2.º de Historia", "raiz": "~/dev", "app": False, "temas": ["arqueología", "x"], "calendarios": {"Clases": "clase", "Mío": "personal", "Raro": "nada"}, "cambiar": ["Mío", "Clases", "No existe"],
       "areas": [{"nombre": "uni", "letrero": "La uni", "carpeta": "uni", "sala": "biblioteca", "emoji": "🎓", "palabras": ["estudi", "exam"]}, {"nombre": "dinero", "carpeta": "personal/dinero", "privacidad": "privada"}],
       "estudios": "uni", "asignaturas": ["Historia del Arte", "Historia del Arte", "  "], "tiempo": {"ciudad": "Soria", "lat": 41.76401, "lon": -2.46883, "zona": "Europe/Madrid"}}


class ConCasa(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.casa = os.path.realpath(t.name)
        for obj, k, v in ((mirar, "CASA", self.casa), (poner, "APP", os.path.join(self.casa, "Applications", "UrsaOS.app")),
                          (poner, "PRUEBA", True), (poner.config, "FICHERO", os.path.join(self.casa, "ursaos.json")), (poner, "ESTADO", os.path.join(self.casa, "estado"))):
            self.addCleanup(setattr, obj, k, getattr(obj, k))
            setattr(obj, k, v)
        antes, avisos = os.environ["HOME"], list(poner.config.AVISOS)
        os.environ["HOME"] = self.casa
        self.addCleanup(os.environ.__setitem__, "HOME", antes)
        self.addCleanup(lambda: poner.config.AVISOS.__setitem__(slice(None), avisos))

    def pon(self, rel, texto=""):
        r = os.path.join(self.casa, rel)
        os.makedirs(os.path.dirname(r), exist_ok=True)
        with open(r, "w", encoding="utf-8") as f:
            f.write(texto)
        return r

    def lee(self, rel):
        with open(os.path.join(self.casa, rel), encoding="utf-8") as f:
            return f.read()

    def arbol(self):
        return sorted(os.path.relpath(os.path.join(d, f), self.casa) for d, _, fs in os.walk(self.casa) for f in fs)


class Mirar(ConCasa):
    def test_lo_que_falta_dice_como_se_pone(self):
        with mock.patch.object(mirar.config, "claude", lambda: "claude"), mock.patch.object(mirar, "_corre", lambda *a, **k: ""):
            por = {r["id"]: r for r in mirar.requisitos()}
        self.assertNotIn("cuenta", por, "sin Claude Code no se pregunta por la cuenta")
        self.assertEqual([(i, por[i]["hace_falta"], por[i]["orden"]) for i in ("claude", "swift")], [("claude", True, "curl -fsSL https://claude.ai/install.sh | bash"), ("swift", False, "xcode-select --install")])
        self.assertIn("plan de pago", por["claude"]["que"])
        self.assertTrue(all(r["que"] for r in por.values() if not r["bien"]) and not any(r["orden"] or r["web"] or r["que"] for r in por.values() if r["bien"]))

    def test_la_cuenta(self):
        for dice, vale in (('{"loggedIn": true, "email": "a@b.c"}', True), ('{"loggedIn": false}', False), ("Unknown command: auth", True), ("[]", True)):
            p = os.path.join(self.casa, "claude-de-prueba")
            with open(p, "w") as f:
                f.write("#!/bin/sh\ncat <<'X'\n%s\nX\n" % dice)
            os.chmod(p, 0o755)
            self.assertEqual(mirar.con_cuenta(p), vale, dice)
        self.assertTrue(mirar.con_cuenta("/no/existe"))

    def test_no_abre_nada_y_adivina_por_el_nombre(self):
        for d in ("dev/universidad/apuntes", "dev/personal/salud", "dev/personal/Diario", "dev/personal/banjo", "dev/proyectos/web", "dev/proyectos/otra", "dev/.oculta", "dev/node_modules/x", "dev/tmp/y", "dev/suelta"):
            os.makedirs(os.path.join(self.casa, d))
        self.pon("dev/proyectos/web/CLAUDE.md")
        os.symlink("/etc", os.path.join(self.casa, "dev", "enlace"))
        l = mirar.proponer(mirar.carpetas(os.path.join(self.casa, "dev")))
        si = {a["carpeta"]: (a["sala"], a["privacidad"]) for a in l if a["si"]}
        self.assertEqual(si, {"universidad": ("biblioteca", "normal"), "personal/salud": ("enfermeria", "discreta"), "personal/Diario": ("salon", "privada"), "personal/banjo": ("", "normal"), "proyectos/web": ("", "normal")})
        self.assertFalse({"enlace", ".oculta", "node_modules"} & {a["carpeta"] for a in l})

    def test_donde_no_puede_ir(self):
        os.makedirs(os.path.join(self.casa, "dev"))
        self.pon("fichero")
        os.symlink("/etc", os.path.join(self.casa, "trampa"))
        for r in ("", "~", "/etc", "~/../x", "~/Documents/a", "~/Library/a", "~/.ssh", "~/fichero", "~/trampa", "~/dev/../.."):
            self.assertEqual(mirar.raiz_valida(r)[0], "", r)
        for r in ("~/dev", "dev", self.casa + "/dev/", "~/nueva/dentro"):
            self.assertTrue(mirar.raiz_valida(r)[0].startswith(self.casa + os.sep), r)

    def test_la_ruta_como_la_escriba_cada_uno(self):
        os.makedirs(os.path.join(self.casa, "Mis cosas"))
        yo = os.path.basename(self.casa)
        with mock.patch.object(mirar, "CASA", self.casa):
            for r in (yo + "/Mis cosas", yo.upper() + "/Mis cosas/", "Mis cosas", "'~/Mis cosas'", "~/Mis\\ cosas", "file://" + self.casa + "/Mis%20cosas", "«Mis cosas»", self.casa + "/Mis cosas"):
                self.assertEqual(mirar.raiz_valida(r), (os.path.join(self.casa, "Mis cosas"), ""), r)
            self.assertEqual(mirar._escrita("/Usuarios/ada/dev"), "/Users/ada/dev")
            self.assertEqual(mirar._escrita("Users/ada/dev"), "/Users/ada/dev")
            os.makedirs(os.path.join(self.casa, yo, "dev"))       # si de verdad hay una que se llama como él, es esa
            self.assertEqual(mirar.raiz_valida(yo + "/dev")[0], os.path.join(self.casa, yo, "dev"))

    def test_elegirla_tocando(self):
        """Salen las suyas y la que más lo parece, la primera. En las que macOS protege no se entra: preguntaría."""
        for d in ("Mis cosas/Universidad/Historia", "Mis cosas/Gimnasio", "Mis cosas/a", "Mis cosas/b", "Mis cosas/c", "Fotos de 2019", "Documents/Universidad", "Documents/Salud", "Desktop/x", "Library/x", ".oculta/x"):
            os.makedirs(os.path.join(self.casa, d))
        entra, de_verdad = [], os.scandir
        with mock.patch.object(mirar.os, "scandir", lambda r: entra.append(os.path.basename(r)) or de_verdad(r)):
            d, mal = mirar.donde()
        self.assertEqual((mal, d["sitio"], d["encima"]), ("", "~", ""))
        self.assertEqual([(x["nombre"], x["ruta"], x["parece"], x["cuantas"]) for x in d["lista"]], [("Mis cosas", "~/Mis cosas", True, 5), ("Fotos de 2019", "~/Fotos de 2019", False, 0)])
        self.assertEqual(len(d["lista"][0]["dentro"]), 4)
        self.assertFalse({"Documents", "Desktop", "Library"} & set(entra))
        d, _ = mirar.donde("~/Mis cosas")
        self.assertEqual((d["sitio"], d["encima"], [x["ruta"] for x in d["lista"]][-1]), ("~/Mis cosas", "~", "~/Mis cosas/Universidad"))
        for r in ("/etc", "~/Documents", "~/no-esta", "~/.oculta"):
            self.assertTrue(mirar.donde(r)[1], r)

    def test_lo_que_diga_claude_se_comprueba(self):
        l = [{"carpeta": c, "dentro": 1, "git": False, "cajon": False, "claude": False} for c in ("dinero", "huerto", "fotos")]
        visto = {}

        def corre(cmd, **k):
            visto.update(cmd=cmd, dice=k["input"])
            return types.SimpleNamespace(returncode=0, stdout='Aquí va: [{"carpeta": "huerto", "letrero": "El  huerto", "emoji": "🥕", "palabras": ["TOMÁTE", 7, "ri(ego"], "sala": "marte", "privacidad": "discreta", "ejemplos": ["¿Riego hoy?"]},'
                                         '{"carpeta": "dinero", "privacidad": "normal"}, {"carpeta": "/etc", "letrero": "x"}, "nada"]', stderr="")
        a, mal = mirar.con_claude(l, corre)
        self.assertEqual(mal, "")
        por = {x["carpeta"]: x for x in a}
        self.assertEqual((por["huerto"]["letrero"], por["huerto"]["palabras"], por["huerto"]["sala"], por["huerto"]["privacidad"], por["huerto"]["si"]), ("El huerto", "tomate|ri\\(ego", "", "discreta", True))
        self.assertEqual((por["dinero"]["privacidad"], por["fotos"]["si"], set(por)), ("privada", False, {"dinero", "huerto", "fotos"}))
        self.assertEqual(visto["cmd"][visto["cmd"].index("--tools") + 1], "", "Claude, sin herramientas")
        l = [{"carpeta": c, "dentro": 1, "git": False, "cajon": c == "personal", "claude": False} for c in ("personal", "personal/huerto")]
        a, _ = mirar.con_claude(l, lambda c, **k: types.SimpleNamespace(returncode=0, stderr="", stdout='[{"carpeta": "personal", "sala": "recepcion"}, {"carpeta": "personal/huerto", "sala": "recepcion"}]'))
        self.assertEqual([(x["carpeta"], x["si"], x["sala"]) for x in a], [("personal", False, ""), ("personal/huerto", True, "")])
        for malo in ("no sé", "[1, 2]", '{"a": 1}', "["):
            self.assertIsNone(mirar.con_claude(l, lambda c, **k: types.SimpleNamespace(returncode=0, stdout=malo, stderr=""))[0])


class Poner(ConCasa):
    def test_el_plan_no_escribe(self):
        pasos, s = poner.plan(ADA)
        self.assertEqual(self.arbol(), [])
        self.assertFalse(os.path.exists(os.path.join(self.casa, "dev")))
        self.assertTrue(all(p["nuevo"] for p in pasos))
        self.assertEqual((s["nombre"], [a["nombre"] for a in s["areas"]], s["cambiar"]), ("Ada Byron", ["organizador", "uni", "dinero"], ["Mío"]))

    def test_la_duda_suelta_se_mira_en_los_apuntes(self):
        """Solo en la carpeta de estudios, y en el fichero que Claude lee siempre."""
        f = {ruta: texto for ruta, texto, _ in poner.ficheros(poner.plan(ADA)[1])}
        self.assertIn('duda "sus palabras"', f["uni/CLAUDE.md"])
        self.assertNotIn("{{", "".join(f.values()))
        self.assertEqual([r for r in f if r.endswith("CLAUDE.md") and "**Una duda**" in f[r]], ["uni/CLAUDE.md"])

    def test_instala_y_dos_veces_no_pisa_nada(self):
        self.pon("dev/uni/CLAUDE.md", "lo mío")
        self.pon("dev/TAREAS.md", "mis tareas")
        r = poner.hacer(ADA)
        self.assertEqual((r["bien"], r["avisos"]), (True, []))
        self.assertEqual((self.lee("dev/uni/CLAUDE.md"), self.lee("dev/TAREAS.md")), ("lo mío", "mis tareas"))
        c = json.loads(self.lee("ursaos.json"))
        self.assertEqual((c["raiz"], c["estudios"], c["asignaturas"], c["calendarios"], c["calendarios_cambiar"]), ("~/dev", "uni", [["historia-del-arte", "Historia del Arte", ["historia", "arte"]]], {"Clases": "clase", "Mío": "personal", "Raro": "personal"}, ["Mío"]))
        self.assertEqual((c["noticias"]["temas"][0][0], len(c["noticias"]["temas"]) > 4, c["tiempo"]["lat"]), ("arqueología", True, 41.764))
        self.assertIn("**Privada.**", self.lee("dev/personal/dinero/CLAUDE.md"))
        self.assertNotIn("{{", "".join(self.lee(f) for f in self.arbol() if f.endswith((".md", ".json"))))
        gancho = json.loads(self.lee("dev/organizador/.claude/settings.json"))["hooks"]["UserPromptSubmit"][0]["hooks"][0]["command"]
        self.assertIn(os.path.join(RAIZ, "panel", "organizador.py"), gancho)
        # Otra vez, con algo cambiado a mano en medio: se respeta, y del ursaos.json queda copia
        antes = {f: self.lee(f) for f in self.arbol() if f.startswith("dev/")}
        c["deporte"] = ["yoga"]
        c["areas"][2]["ejemplos"] = ["¿Cuánto llevo?"]
        self.pon("ursaos.json", json.dumps(c))
        self.assertTrue(all(not p["nuevo"] for p in poner.plan(ADA)[0] if p["que"] in ("carpeta", "fichero")))
        self.assertTrue(poner.hacer(dict(ADA, nombre="Ada L."))["bien"])
        self.assertEqual({f: self.lee(f) for f in self.arbol() if f.startswith("dev/")}, antes)
        c2 = json.loads(self.lee("ursaos.json"))
        self.assertEqual((c2["nombre"], c2["deporte"]), ("Ada L.", ["yoga"]))
        self.assertEqual(sum(f.startswith("ursaos.json.antes-") for f in self.arbol()), 1)

    def test_lo_que_deja_funciona(self):
        """Con lo recién instalado, el panel calcula el día entero, el bot sabe quién es y la oficina tiene sus habitaciones."""
        poner.hacer(ADA)
        self.pon("dev/uni/00-general/RECORDATORIOS.md", self.lee("dev/uni/00-general/RECORDATORIOS.md") + "| [ ] | 2027-06-10 | 09:00 | EXAMEN de Historia del Arte | Aula 3 | |\n")
        self.pon("dev/TAREAS.md", self.lee("dev/TAREAS.md") + "| [ ] | 2027-01-04 | — | Dinero: mirar el alquiler | casa |\n")
        dentro = ("import sys, json\nsys.path[:0] = ['panel', 'automaticas']\nimport datos\nimport nucleo\nnucleo.ejecutar = lambda a, *b, **k: '[]' if 'calendario.js' in str(a) else ''\nimport noticias, sesiones, bot, conversacion, buscador, servidor\nnoticias.al_dia = lambda *a, **k: None\n"
                  "d = datos.todo()\nprint(json.dumps({'errores': {k: v['error'] for k, v in d.items() if isinstance(v, dict) and v.get('error')}, 'examenes': [(e['titulo'], e['asignatura']) for e in d['examenes']], "
                  "'tareas': [(t['titulo'], t['carpeta'], t['privada']) for t in d['tareas']['lista']], 'asig': [a['nombre'] for a in d['asignaturas']], 'yo': conversacion.INSTRUCCIONES[:70], 'salas': [s for s in sesiones.SALAS.items()], 'priv': buscador.PRIVADAS}, ensure_ascii=False))")
        env = {k: v for k, v in os.environ.items() if not k.startswith("URSA_")}
        env.update(HOME=self.casa, URSA_CONFIG=os.path.join(self.casa, "ursaos.json"), URSA_ESTADO=os.path.join(self.casa, "estado"), URSA_TELEGRAM=os.path.join(self.casa, "t.json"), URSA_INDICE=os.path.join(self.casa, "act.json"), URSA_CLAUDE="/usr/bin/false")
        r = subprocess.run([sys.executable, "-c", dentro], cwd=RAIZ, env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr[-1500:])
        d = json.loads(r.stdout.strip().splitlines()[-1])
        self.assertEqual(set(d["errores"]) - {"bandeja"}, set(), d["errores"])
        self.assertEqual(len(d["examenes"]), 1)
        self.assertEqual(d["examenes"][0][1], "historia-del-arte")
        self.assertEqual(d["tareas"], [["Dinero: mirar el alquiler", "", True]])
        self.assertEqual((d["asig"], d["priv"]), (["Historia del Arte"], ["personal/dinero"]))
        self.assertIn("Ada Byron (2.º de Historia)", d["yo"])

    def test_las_skills_de_estudio(self):
        """Van a la carpeta de los estudios, con su nombre dentro, y no pisan las que ya hubiera."""
        self.pon("dev/uni/.claude/skills/estudiar/SKILL.md", "la mía")
        poner.hacer(ADA)
        self.assertEqual(self.lee("dev/uni/.claude/skills/estudiar/SKILL.md"), "la mía")
        for n in ("apuntes-de-clase", "preparar-examen"):
            t = self.lee("dev/uni/.claude/skills/%s/SKILL.md" % n)
            self.assertTrue(t.startswith("---\nname: %s\ndescription: " % n), n)
            self.assertIn(os.path.join(RAIZ, "ursa") + " novedad", t)
        self.assertIn("### El botón", self.lee("dev/uni/.claude/skills/apuntes-de-clase/SKILL.md"))      # lo nombra panel/clases.py
        self.assertTrue(self.lee("dev/uni/00-general/formatos.md").startswith("# Los ficheros de estudio"))
        self.assertTrue(os.access(os.path.join(RAIZ, "ursa"), os.X_OK))
        poner.hacer(dict(ADA, estudios="", asignaturas=[], areas=ADA["areas"][1:]))

    def test_los_formatos_del_manual_los_lee_la_app(self):
        """Los ejemplos de formatos.md, tal cual, dentro de una asignatura: si alguien cambia un lector o el manual, esto lo dice."""
        import re
        from datetime import date
        with open(os.path.join(RAIZ, "instalar", "perfiles", "estudiante", "skills", "montar-el-curso", "formatos.md"), encoding="utf-8") as f:
            b = re.findall(r"(?ms)^```markdown\n(.*?)^```", f.read())
        mapa, fechas, plan, leeme, hoja, tarjetas, vocabulario, notas = b
        for rel, t in (("estudio.md", mapa), ("plan-final.md", plan), ("examenes/2027-01-09-simulacro-final/LEEME.md", leeme), ("examenes/2027-01-09-simulacro-final/enunciado.md", "x"),
                       ("examenes/2027-01-09-simulacro-final/soluciones.md", "x"), ("apuntes/tema-1-ondas.md", hoja), ("apuntes/tarjetas.md", tarjetas), ("apuntes/vocabulario.md", vocabulario), ("README.md", notas)):
            self.pon("c/optica/" + rel, t)
        import camino
        import repasar
        import simulacros
        hoy, antes = date(2026, 12, 25), nucleo.CUATRI
        self.addCleanup(setattr, nucleo, "CUATRI", antes)
        nucleo.CUATRI = os.path.join(self.casa, "c")
        bs = camino.leer_plan("optica", plan, hoy)
        self.assertEqual([(x["fecha"], x["hora"], x["n"], x["que"], x["min"], x["hecho"]) for x in bs], [
            ("2026-12-26", "11:00", 1, "Interferencia de dos rendijas", 90, False), ("2026-12-28", "", 2, "Red de difracción", 90, False),
            ("2026-12-28", "", 3, "Polarización", 60, False), ("2027-01-09", "10:00", 0, "Simulacro", 120, False)])
        self.assertEqual(repasar.del_plan("optica", hoy), {"que": "Interferencia de dos rendijas (bloque 1)", "fecha": date(2026, 12, 26)})
        self.assertEqual(sorted((x["que"], x["estado"], x["peso"] > 0.5) for x in repasar.tipos(mapa, hoy)), [("Interferencia de dos rendijas", "🟡", True), ("Red de difracción", "⬜", True)])
        self.assertEqual([estudios.estudio()["por_asignatura"]["optica"][k] for k in ("amarillo", "gris", "total")], [1, 1, 2])
        s = simulacros.de("optica", plan, bs)
        self.assertEqual((s["min"], s["sobre"], s["ritmo"][0], len(s["ritmo"]), bool(s["soluciones"])), (120, 10, ["Test", 20], 5, True))
        import hojas
        self.addCleanup(setattr, nucleo, "ASIGNATURAS", nucleo.ASIGNATURAS)
        nucleo.ASIGNATURAS = {"optica": "Óptica"}
        self.assertEqual([(h["num"], h["tema"], h["partes"][0]["titulo"], [b["t"] for b in h["partes"][0]["bloques"]]) for h in hojas.de("optica")["lista"]],
                         [("1", "Ondas", "En una hoja", ["tabla", "punto"])])
        self.assertEqual([t["q"] for t in hojas.tarjetas("optica")], ["Δ = d·sen θ", "Coherente"])
        self.assertEqual(len(estudios.tarjetas_propias("optica")), 1)
        self.assertEqual(estudios.vocabulario("optica"), [{"en": "diffraction grating", "es": "red de difracción"}])
        self.assertEqual(len(estudios.notas_asignatura("optica")), 2)
        import agenda
        self.addCleanup(setattr, nucleo, "CLAVES_ASIG", nucleo.CLAVES_ASIG)
        nucleo.CLAVES_ASIG = [("optica", ("optica",))]
        with mock.patch.dict(nucleo.RUTAS, {"recordatorios": os.path.join(self.casa, "c", "R.md")}):
            self.pon("c/R.md", fechas)
            pl = agenda.plazos(hoy)
        self.assertEqual([(x["titulo"], x["examen"], x["asignatura"]) for x in pl["lista"] if x["dias"] >= 0], [("Examen final de Óptica", True, "optica")])

    def test_la_app_de_otro_ursaos_no_se_pisa(self):
        suya = os.path.join(self.casa, "otro")
        os.makedirs(os.path.join(poner.APP, "Contents"))
        os.makedirs(os.path.join(suya, "estado"))
        with open(os.path.join(poner.APP, "Contents", "Info.plist"), "wb") as f:
            plistlib.dump({"UrsaRaiz": suya}, f)
        self.assertEqual(poner.otro(), "")                              # está, pero no lleva nada en marcha
        with open(os.path.join(suya, "estado", "motor.json"), "w") as f:
            f.write('{"dentro": true}')
        r = poner.hacer(dict(ADA, app=True))
        self.assertEqual((poner.otro(), r["bien"], suya in r["avisos"][-1]), (suya, False, True))
        self.assertEqual(poner.quitar(), [])
        self.assertTrue(os.path.isdir(poner.APP))

    def test_quitar_deja_lo_suyo(self):
        poner.hacer(ADA)
        antes = self.arbol()
        self.assertEqual(poner.quitar(), [])                             # sin la app no hay nada en marcha
        os.makedirs(os.path.join(poner.APP, "Contents"))
        with open(os.path.join(poner.APP, "Contents", "Info.plist"), "wb") as f:
            plistlib.dump({"UrsaRaiz": RAIZ}, f)
        self.assertEqual((poner.otro(), poner.quitar()), ("", ["la app"]))
        self.assertEqual([f for f in self.arbol() if not f.startswith(".Trash/")], antes)
        self.assertEqual(sum(f.startswith(".Trash/UrsaOS-") for f in self.arbol()), 1)

    def test_respuestas_raras(self):
        for r in (None, {}, {"raiz": "/etc"}, dict(ADA, areas=[{"nombre": "x", "carpeta": "../../fuera"}])):
            self.assertRaises(poner.No, poner.plan, r)
        self.assertEqual(self.arbol(), [])
        _, s = poner.plan({"raiz": "~/dev", "areas": [{"nombre": "casa", "sala": "recepcion"}, {"nombre": "organizador"}]})
        self.assertEqual([(a["nombre"], a["sala"]) for a in s["areas"]], [("organizador", "recepcion"), ("casa", "oficina")])
        _, s = poner.plan({"raiz": "~/dev", "areas": "x"[:0], "estudios": "no-esta"})
        self.assertEqual(([a["nombre"] for a in s["areas"]], s["estudios"]), (["organizador"], ""))


class Pagina(ConCasa):
    def test_solo_con_la_clave_y_desde_aqui(self):
        srv = instalar.ThreadingHTTPServer(("127.0.0.1", 0), instalar.Pide)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(lambda: (srv.shutdown(), srv.server_close()))
        base = "http://127.0.0.1:%d" % srv.server_port

        def pide(ruta, cuerpo=None, **cab):
            try:
                with urllib.request.urlopen(urllib.request.Request(base + ruta, data=None if cuerpo is None else json.dumps(cuerpo).encode(), headers=cab), timeout=10) as r:
                    return r.status, r.read().decode("utf-8", "replace")
            except urllib.error.HTTPError as e:
                with e:
                    return e.code, ""
        bien = {"X-Clave": instalar.CLAVE}
        self.assertEqual(pide("/")[0], 200)
        self.assertIn(instalar.CLAVE, pide("/")[1])
        self.assertEqual([pide("/", Host="malo.com")[0], pide("/../ursaos.json")[0], pide("/api/plan", ADA)[0], pide("/api/plan", ADA, **{"X-Clave": "x"})[0], pide("/api/plan", ADA, Host="malo.com", **bien)[0], pide("/api/nada", {}, **bien)[0]], [404, 404, 403, 403, 403, 403])
        self.assertEqual(json.loads(pide("/api/plan", ADA, **bien)[1])["pasos"][0]["ruta"], "~/dev")
        self.assertIn("mal", json.loads(pide("/api/plan", {"raiz": "/"}, **bien)[1]))
        self.assertEqual((pide("/api/donde", {})[0], json.loads(pide("/api/donde", {}, **bien)[1])["sitio"], "mal" in json.loads(pide("/api/donde", {"dentro": "/etc"}, **bien)[1])), (403, "~", True))
        self.assertNotIn("Esto es un ensayo", pide("/")[1])
        with mock.patch.dict(os.environ, URSA_INSTALAR_ENSAYO="1"):
            self.assertIn("Esto es un ensayo", pide("/")[1])
        self.assertEqual(self.arbol(), [])
        # Las fotos de los mundos, y ninguna otra cosa de app/muestras ni de fuera
        self.assertEqual([pide("/mundos/papel.jpg")[0], pide("/mundos/papel.jpg", Host="malo.com")[0], pide("/mundos/otra.jpg")[0], pide("/mundos/../../ursaos.json")[0]], [200, 404, 404, 404])
        with mock.patch.object(mirar, "con_cuenta", lambda c: True):
            r = json.loads(pide("/api/requisitos", {}, **bien)[1])
        self.assertEqual(([p["id"] for p in r["perfiles"]], len(r["mundos"]), len(r["areas"])), (["estudiante", "desarrollador"], 7, 9))
        self.assertEqual(r["perfiles"][0]["skills"][0][0], "Montar el curso")
        self.assertEqual([json.loads(pide("/api/mundo", {"nombre": m}, **bien)[1])["ok"] for m in ("Marciano", "Consola")], [False, True])
        self.assertEqual(self.arbol(), ["estado/estilo.json"])

    def test_la_pagina_solo_pide_lo_que_hay(self):
        """Cada pide('x') de web.html es una dirección del servidor, y cada sala que dibuja es una de las de verdad."""
        with open(os.path.join(poner.AQUI, "web.html"), encoding="utf-8") as f:
            t = f.read()
        self.assertEqual({"/api/" + x for x in re.findall(r"pide\('([a-z]+)'", t)} | {"/api/herramientas"}, set(instalar.PIDEN))
        self.assertEqual(re.findall(r"(\w+): \['", re.search(r"const SALAS = \{(.*?)\};", t).group(1)), list(poner.config.SALAS))
        self.assertNotRegex(t, r"https?://(?!127\.0\.0\.1)[^'\"` ]+\.(js|css|woff2?|png|jpg)", "nada de fuera")


class Construir(unittest.TestCase):
    def test_no_hereda_el_sdk_del_python_de_apple(self):
        """24 dic: desde el instalador, y con Xcode puesto, la app no compilaba: /usr/bin/python3 deja puesto SDKROOT."""
        for r in ("app/construir.sh", "app/iphone/construir.sh"):
            with open(os.path.join(RAIZ, r), encoding="utf-8") as f:
                t = f.read()
            self.assertLess(t.index("unset SDKROOT CPATH LIBRARY_PATH"), t.index("swiftc"), r)


class SinApp(ConCasa):
    """Un Mac que no puede con la app: las carpetas y las skills, y nada en marcha."""

    def test_las_carpetas_y_las_skills_y_ya(self):
        pasos, _ = poner.plan(ADA)
        self.assertEqual({p["que"] for p in pasos}, {"carpeta", "fichero", "skills", "ajustes"})
        self.assertEqual([p["que"] for p in poner.plan(dict(ADA, app=True))[0]][-2:], ["app", "marcha"])
        with mock.patch.object(poner, "encender", side_effect=AssertionError("no hay nada que encender")):
            self.assertTrue(poner.hacer(ADA)["bien"])
        self.assertIn("dev/uni/.claude/skills/estudiar/SKILL.md", self.arbol())

    def test_y_al_comprobarlo_no_echa_de_menos_la_app(self):
        poner.hacer(ADA)
        with mock.patch.object(poner.motor, "CONFIG", os.path.join(self.casa, "motor.json")), mock.patch.object(instalar.mirar, "con_cuenta", lambda c: True):
            que = [q for _, q, _ in instalar.comprobar()]
        self.assertEqual((que[-1], "Está en marcha" in que), ("Sin la app: solo las carpetas y las skills", False))

    def test_si_la_app_no_sale_se_dice_y_no_se_enciende_nada(self):
        with mock.patch.object(poner, "construir_app", lambda di: (False, "error: no compila.")), mock.patch.object(poner, "encender", side_effect=AssertionError("sin app, no")):
            fin = poner.hacer(dict(ADA, app=True))
        self.assertEqual((fin["bien"], fin["avisos"]), (False, ["error: no compila."]))


class Puerto(unittest.TestCase):
    def mira(self, codigo, cuerpo):
        class Otro(BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(codigo)
                self.end_headers()
                self.wfile.write(cuerpo)

            def log_message(self, *a):
                pass
        srv = HTTPServer(("127.0.0.1", 0), Otro)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        with mock.patch.dict(os.environ, URSA_PUERTO=str(srv.server_port)):
            return mirar.puerto_ajeno()

    def test_el_mio_el_de_otra_persona_y_el_de_otro_programa(self):
        self.assertEqual([self.mira(200, b'{"clave": "x"}'), self.mira(403, b"{}"), self.mira(200, b"<html>"), self.mira(200, b"[]")], [False, True, True, True])

    def test_libre(self):
        with mock.patch.dict(os.environ, URSA_PUERTO="9"):
            self.assertFalse(mirar.puerto_ajeno())


class Actualizar(ConCasa):
    def git(self, donde, *a):
        subprocess.run(["git", "-c", "user.name=Ada", "-c", "user.email=ada@example.com", "-c", "commit.gpgsign=false", *a], cwd=donde, check=True, capture_output=True)

    def setUp(self):
        super().setUp()
        self.fuera, self.aqui, self.dice = os.path.join(self.casa, "github"), os.path.join(self.casa, "mi ursa"), []
        self.pon("github/panel/x.py", "uno\n")
        self.git(self.fuera, "init", "-q", "-b", "main")
        self.git(self.fuera, "add", "-A")
        self.git(self.fuera, "commit", "-qm", "Primera")
        self.git(self.casa, "clone", "-q", self.fuera, self.aqui)
        self.addCleanup(setattr, poner, "URSA", poner.URSA)
        poner.URSA = self.aqui

    def test_trae_lo_nuevo_y_respeta_lo_mio(self):
        self.pon("mi ursa/ursaos.json", "{}")
        self.assertTrue(poner.actualizar(self.dice.append))
        self.assertIn("Ya tenías lo último", self.dice[-1])
        self.pon("github/panel/x.py", "dos\n")
        self.git(self.fuera, "commit", "-qam", "Un oso más")
        self.assertTrue(poner.actualizar(self.dice.append))
        self.assertIn("Un oso más", self.dice[-1])
        self.assertEqual((self.lee("mi ursa/panel/x.py"), self.lee("mi ursa/ursaos.json")), ("dos\n", "{}"))

    def test_no_pisa_lo_cambiado(self):
        self.pon("mi ursa/panel/x.py", "lo mío\n")
        self.assertFalse(poner.actualizar(self.dice.append))
        self.assertIn("panel/x.py", self.dice[-1])
        self.assertEqual(self.lee("mi ursa/panel/x.py"), "lo mío\n")

    def test_sin_github(self):
        self.git(self.aqui, "remote", "remove", "origin")
        self.assertFalse(poner.actualizar(self.dice.append))
        self.assertIn("git clone", self.dice[-1])


    def test_dentro_del_repositorio_de_otra_cosa(self):
        """Descargado en un ZIP dentro de una carpeta que ya está en git: ese repositorio no se toca."""
        self.pon("github/panel/x.py", "dos\n")
        self.git(self.fuera, "commit", "-qam", "Algo nuevo")
        poner.URSA = os.path.join(self.aqui, "panel")
        self.assertFalse(poner.actualizar(self.dice.append))
        self.assertEqual(self.lee("mi ursa/panel/x.py"), "uno\n")


class FueraDelMac(unittest.TestCase):
    def test_en_windows_lo_dice_y_no_se_rompe(self):
        r = subprocess.run([sys.executable, "-c", "import sys, runpy; sys.platform = 'win32'; runpy.run_path(sys.argv[1], run_name='__main__')", os.path.join(RAIZ, "instalar", "instalar.py")],
                           capture_output=True, text=True)
        self.assertEqual(r.returncode, 1)
        self.assertIn("solo funciona en Mac", r.stderr)
        self.assertNotIn("Traceback", r.stderr)


class UnaLinea(unittest.TestCase):
    """instalar.sh, lo que se pega en la Terminal: con un repositorio de mentira y una carpeta de prueba."""
    GUION = next(r for r in (os.path.join(RAIZ, "publicar", "publico", "instalar.sh"), os.path.join(RAIZ, "instalar.sh")) if os.path.exists(r))

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.t = os.path.realpath(t.name)
        self.repo, self.va = os.path.join(self.t, "repo"), os.path.join(self.t, "casa", "ursa os")
        os.makedirs(os.path.join(self.repo, "instalar"))
        with open(os.path.join(self.repo, "instalar", "instalar.py"), "w", encoding="utf-8") as f:
            f.write("import sys\nprint('ABIERTO', sys.argv[1:])\n")
        for c in (["init", "-q", "-b", "main"], ["add", "."], ["-c", "user.name=x", "-c", "user.email=x@x", "commit", "-q", "-m", "x"]):
            subprocess.run(["/usr/bin/git", "-C", self.repo] + c, check=True, capture_output=True)

    def corre(self, texto=None, *a):
        with open(self.GUION, encoding="utf-8") as f:
            texto = f.read() if texto is None else texto
        return subprocess.run(["/bin/sh", "-s", "--"] + list(a), input=texto, capture_output=True, text=True, errors="replace", env=dict(os.environ, URSA_REPO="file://" + self.repo, URSA_CARPETA=self.va, GIT_TERMINAL_PROMPT="0"))

    def test_baja_y_abre(self):
        r = self.corre(None, "--mirar", "~/mis cosas")
        self.assertEqual((r.returncode, r.stdout.splitlines()[-1]), (0, "ABIERTO ['--mirar', '~/mis cosas']"), r.stderr)
        self.assertIn("ya está en", self.corre().stdout, "la segunda vez no lo baja otra vez")

    def test_las_variables_no_se_comen_las_tildes(self):
        """En el sh del Mac, «$carpeta…» es la variable «carpeta» con media «…» pegada, y no existe. Con llaves, no pasa."""
        for g in [self.GUION] + [os.path.join(d, f) for d, _, l in os.walk(RAIZ) for f in l if f.endswith((".sh", ".command")) and "/." not in d[len(RAIZ):] and "/hecha" not in d]:
            with open(g, encoding="utf-8") as f:
                self.assertEqual(re.findall(r"\$\w+[^\x00-\x7f]", f.read()), [], g)

    def test_no_pisa_lo_que_haya(self):
        os.makedirs(self.va)
        with open(os.path.join(self.va, "mio.txt"), "w") as f:
            f.write("x")
        r = self.corre()
        self.assertEqual((r.returncode, "no es UrsaOS" in r.stderr, os.listdir(self.va)), (1, True, ["mio.txt"]))

    def test_cortado_a_medias_no_hace_nada(self):
        with open(self.GUION, encoding="utf-8") as f:
            t = f.read()
        for parte in (.4, .7, .97):
            r = self.corre(t[:int(len(t) * parte)])
            self.assertFalse(os.path.exists(self.va), "%s\n%s" % (r.stdout, r.stderr))

    def test_sin_conexion(self):
        with mock.patch.object(self, "repo", "/no-existe"):
            r = self.corre()
        self.assertEqual((r.returncode, "No se ha podido bajar" in r.stderr), (1, True))


if __name__ == "__main__":
    unittest.main()
