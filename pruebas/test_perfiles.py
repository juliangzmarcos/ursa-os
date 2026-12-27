# test_perfiles.py — los perfiles del instalador y sus skills (25 dic): que cada carpeta de instalar/perfiles esté entera, que las skills solo nombren
# órdenes y skills que existen, que lleguen a su sitio, y que añadir una asignatura o una carpeta más tarde no rompa nada.
import json
import os
import re
import subprocess
import sys
import threading
import unittest
from datetime import date, datetime, timezone
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "pruebas"), os.path.join(RAIZ, "instalar"), os.path.join(RAIZ, "panel"), os.path.join(RAIZ, "instalar", "perfiles", "estudiante", "skills", "montar-el-curso")]
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))
import ampliar    # noqa: E402
import config     # noqa: E402
import estudios   # noqa: E402
import horario    # noqa: E402
import nucleo     # noqa: E402
import orden      # noqa: E402
import perfiles   # noqa: E402
import poner      # noqa: E402
from test_instalar import ADA, ConCasa    # noqa: E402

LOS_DOS = dict(ADA, perfiles=["desarrollador", "estudiante"])


def lee(*p):
    with open(os.path.join(*p), encoding="utf-8") as f:
        return f.read()


def skills():
    """[(perfil, nombre, texto)] de todas las que hay en las carpetas."""
    return [(i, n, lee(perfiles.CARPETA, i, "skills", n, "SKILL.md")) for i in perfiles.todos() for n in sorted(os.listdir(os.path.join(perfiles.CARPETA, i, "skills")))]


class Datos(unittest.TestCase):
    def test_cada_perfil_esta_entero(self):
        areas = {a["carpeta"] for a in perfiles.areas()}
        self.assertTrue(all(a["sala"] in config.SALAS and a["privacidad"] in config.PRIVACIDAD and a["palabras"] for a in perfiles.areas()))
        todos = perfiles.todos()
        self.assertEqual((next(iter(todos)), sum(bool(p.get("siempre")) for p in todos.values())), ("base", 1))
        for i, p in todos.items():
            with self.subTest(perfil=i):
                self.assertTrue(p["emoji"] and p["frase"] and p["empezar"])
                self.assertIn(p["skills_en"], perfiles.SITIOS)
                self.assertEqual(set(p.get("areas", [])) - areas, set())
                self.assertEqual(sorted(p["skills"]), sorted(os.listdir(os.path.join(perfiles.CARPETA, i, "skills"))), "las de perfil.json y las carpetas")
                for de, para in (p.get("ficheros") or {}).values():
                    self.assertTrue(para and os.path.isfile(os.path.join(perfiles.CARPETA, i, "skills", de)), de)
                for x in p["empezar"]:
                    self.assertIn(x["en"], ("organizador", "estudios", "proyectos"))
                    self.assertTrue(set(re.findall(r"\(skill ([a-z-]+)\)", x["dile"])) <= set(p["skills"]), x["dile"])

    def test_cada_skill_se_entiende(self):
        """La cabecera es lo único que ve Claude hasta que la abre: su nombre, qué hace y cuándo usarla."""
        for i, n, t in skills():
            with self.subTest(skill=n):
                m = re.match(r"---\nname: ([a-z-]+)\ndescription: (.+)\n---\n\n# ", t)
                self.assertTrue(m, "la cabecera")
                self.assertEqual(m.group(1), n)
                self.assertIn("Úsala ", m.group(2))
                self.assertTrue(80 < len(m.group(2)) < 500, len(m.group(2)))
                self.assertNotRegex(m.group(2), r": ", "dos puntos y espacio rompen la cabecera")
                self.assertLess(t.count("\n"), 90, "corta")

    def test_solo_nombran_lo_que_existe(self):
        ordenes = set(re.findall(r"^  ursa ([a-z|]+)", orden.__doc__, re.M))
        ordenes = {x for o in ordenes for x in o.split("|")} | {"deshecho"}
        nombres = {n for _, n, _ in skills()}
        plantillas = [("plantillas", f, lee(poner.AQUI, "plantillas", f)) for f in os.listdir(os.path.join(poner.AQUI, "plantillas"))]
        for _, n, t in skills() + plantillas:
            with self.subTest(donde=n):
                self.assertEqual(set(re.findall(r"`(?:ursa|\{\{ORDEN\}\}) ([a-z]+)", t)) - ordenes, set())
                self.assertEqual(set(re.findall(r"skills? `([a-z-]+)`", t)) - nombres, set())
                self.assertEqual(set(re.findall(r"\{\{([A-Z]+)\}\}", t)) - {"URSA"} if n in nombres else set(), set())
        for o in ("asignatura", "area", "calendario"):
            self.assertIn(o, ordenes)

    def test_los_botones_citan_apartados_que_estan(self):
        """«skill preparar-examen § 4»: que el 4 siga siendo el simulacro si alguien reordena la skill."""
        import acciones
        citas = [(n, s, num) for n, (_, texto) in acciones.ACCIONES.items() if isinstance(texto, str) for s, num in re.findall(r"skill ([a-z-]+) § (\d+)", texto)]
        suyas = {n: t for _, n, t in skills()}
        self.assertTrue(citas)
        for n, s, num in citas:
            if s in suyas:
                self.assertRegex(suyas[s], r"(?m)^## %s\. " % num, n)
        self.assertIn("## 4. El simulacro", suyas["preparar-examen"])

    def test_sueltas_tambien_valen(self):
        """Las mismas carpetas son dos colecciones de Claude Code, para quien quiera las skills sin la app."""
        tienda = json.loads(lee(RAIZ, *(("publicar", "publico") if os.path.isdir(os.path.join(RAIZ, "publicar")) else ()), ".claude-plugin", "marketplace.json"))
        self.assertEqual({p["name"] for p in tienda["plugins"]}, {i for i, p in perfiles.todos().items() if not p.get("siempre")})
        for p in tienda["plugins"]:
            suyo = json.loads(lee(RAIZ, p["source"][2:], ".claude-plugin", "plugin.json"))
            self.assertEqual((suyo["name"], suyo["description"]), (p["name"], p["description"]))
            self.assertTrue(p["source"].startswith("./instalar/perfiles/"))

    def test_los_mundos_son_los_de_la_app(self):
        swift = lee(RAIZ, "app", "fuentes", "mundos", "estilo.swift")
        self.assertEqual(list(poner.MUNDOS), re.findall(r'^        case \w+ = "(\w+)"', swift, re.M))
        for m in poner.MUNDOS:
            self.assertTrue(os.path.isfile(os.path.join(RAIZ, "app", "muestras", config.sin_tildes(m) + ".jpg")), m)


class Instalar(ConCasa):
    def test_cada_skill_a_su_sitio(self):
        pasos = [p for p in poner.plan(LOS_DOS)[0] if p["que"] == "skills"]
        self.assertEqual([(p["ruta"], p["nuevo"], len(p["lista"])) for p in pasos], [("~/dev/uni/.claude/skills", True, 5), ("~/.claude/skills", True, 5), ("~/dev/organizador/.claude/skills", True, 4)])
        self.assertEqual(self.arbol(), [], "el plan no escribe")
        self.pon(".claude/skills/antes-de-subir/SKILL.md", "la mía")
        self.assertTrue(poner.hacer(LOS_DOS)["bien"])
        self.assertEqual(self.lee(".claude/skills/antes-de-subir/SKILL.md"), "la mía")
        for r in (".claude/skills/nuevo-proyecto/SKILL.md", "dev/uni/.claude/skills/montar-el-curso/horario.py", "dev/uni/.claude/skills/montar-el-curso/formatos.md", "dev/uni/00-general/formatos.md",
                  "dev/organizador/.claude/skills/cierre-del-dia/SKILL.md"):
            self.assertTrue(os.path.isfile(os.path.join(self.casa, r)), r)
        t = self.lee("dev/uni/.claude/skills/montar-el-curso/SKILL.md")
        self.assertIn("`%s asignatura" % poner.orden(), t)
        self.assertNotIn("`ursa asignatura", t)
        self.assertIn(poner.URSA + "/estado/hoy.json", self.lee("dev/organizador/.claude/skills/cierre-del-dia/SKILL.md"))
        self.assertFalse(any(f.endswith(".pyc") or "perfil.json" in f or ".claude-plugin" in f for f in self.arbol()))
        c = json.loads(self.lee("ursaos.json"))
        self.assertEqual((c["perfiles"], bool(re.match(r"\d{4}-\d\d-\d\d \d\d:\d\d$", c["instalado"]))), (["estudiante", "desarrollador"], True))
        # Otra vez: ya están todas y no cambia ninguna
        self.assertTrue(all(not p["nuevo"] for p in poner.plan(LOS_DOS)[0] if p["que"] == "skills"))

    def test_sin_perfil_solo_lo_de_todos(self):
        poner.hacer(dict(ADA, perfiles=[], estudios="", asignaturas=[]))
        self.assertFalse(os.path.exists(os.path.join(self.casa, ".claude")))
        self.assertEqual(sorted(os.listdir(os.path.join(self.casa, "dev/organizador/.claude/skills"))), ["cierre-del-dia", "nueva-area", "nueva-skill", "organizar"])
        self.assertEqual([p["ruta"] for p in poner.plan(dict(ADA, perfiles=["estudiante"], estudios=""))[0] if p["que"] == "skills"], ["~/dev/organizador/.claude/skills"], "sin carpeta de estudios, no van")
        self.assertEqual(poner.revisar(dict(ADA, perfiles=["base", "marciano", 3]))["perfiles"], [])
        self.assertEqual(poner.revisar(ADA)["perfiles"], ["estudiante"], "unas respuestas de antes de los perfiles")

    def test_el_mundo_elegido(self):
        for m, va in (("Papel", True), ("Marciano", False), ("", False)):
            with mock.patch.object(poner, "ESTADO", os.path.join(self.casa, "estado-" + (m or "nada"))):
                poner.hacer(dict(ADA, mundo=m))
                r = os.path.join(poner.ESTADO, "estilo.json")
                self.assertEqual(os.path.exists(r), va, m)
                if va:
                    self.assertEqual(json.loads(lee(r)), {"tema": "Papel", "tinte": ""})

    def test_claves(self):
        self.assertEqual(config.claves("Historia del Arte"), ["historia", "arte"])
        self.assertEqual((config.claves("Cálculo I", ["Cálculo II"]), config.claves("Historia Moderna", ["Historia del Arte"])), (["calculo i"], ["moderna"]))
        with mock.patch.object(nucleo, "CLAVES_ASIG", [("c1", ("calculo i",)), ("c2", ("calculo ii",)), ("alg", ("algebra",))]):
            self.assertEqual([nucleo.asignatura_de(x) for x in ("Examen de Cálculo II", "Cálculo I, tema 3", "Álgebra", "Nada")], ["c2", "c1", "alg", None])
        with mock.patch.object(nucleo, "CLAVES_ASIG", [("alg", ("algebra",)), ("his", ("historia", "arte")), ("pro", ("programacion",))]):
            dice = {"Álgebra: clase extra (recupera la de Programación)": "alg", "Programación, antes de Álgebra": "pro", "Entrega de Arte": "his", "Artes y oficios": "his",
                    "Comprar carteles": None, "Feria de artesanía": None}
            self.assertEqual({k: nucleo.asignatura_de(k) for k in dice}, dice, "la primera que nombra, y las palabras cortas, enteras")

    def test_la_app_sabe_como_se_llama_cada_asignatura(self):
        with mock.patch.dict(config.C, {"asignaturas": [("alg", "Álgebra", ("algebra", "matrices"))]}):
            self.assertEqual(config.para_app()["claves"], {"alg": ("algebra", "matrices")}, "para saber de cuál habla un mensaje, sin preguntar al panel")

    def test_los_primeros_pasos(self):
        d = {"organizador": "org", "estudios": "uni", "proyectos": ""}
        self.assertEqual([(x["titulo"], x["carpeta"]) for x in perfiles.empezar(["desarrollador", "estudiante"], d)],
                         [("Monta tu curso", "uni"), ("Cuéntale a tu organizador qué tienes esta semana", "org")], "sin carpeta de proyectos, su paso no sale")
        with mock.patch.dict(config.C, {"instalado": ""}):
            self.assertEqual(config.para_app()["empezar"], [], "quien ya lo tenía de antes no los ve")
        with mock.patch.dict(config.C, {"instalado": "2027-05-12 10:00", "perfiles": ["estudiante"]}):
            self.assertEqual([x["carpeta"] for x in config.para_app()["empezar"]], [config.C["estudios"], config.C["organizador"]])


class Ampliar(ConCasa):
    """Con UrsaOS ya puesto, como lo llama Claude desde una skill."""
    def setUp(self):
        super().setUp()
        poner.hacer(dict(ADA, perfiles=["estudiante"]))
        for obj, k, v in ((nucleo, "CUATRI", os.path.join(self.casa, "dev", "uni")), (nucleo, "ORG", os.path.join(self.casa, "dev", "organizador", "scripts")), (config, "RAIZ", os.path.join(self.casa, "dev"))):
            self.addCleanup(setattr, obj, k, getattr(obj, k))
            setattr(obj, k, v)

    def test_una_carpeta_con_su_mapa_ya_es_una_asignatura(self):
        """Aunque nadie la haya apuntado en los ajustes: la creó la persona, o Claude sin lanzar `ursa`."""
        for c, f, t in (("topologia", "README.md", "# 🎲 Topología (2.º curso)\n"), ("topologia", "estudio.md", "# Otra cosa — mapa\n"), ("calculo-2", "estudio.md", "sin título\n"),
                        ("sueltos", "README.md", "# No es una asignatura\n")):
            self.pon("dev/uni/%s/%s" % (c, f), t)
        antes = nucleo.ASIGNATURAS, nucleo.CLAVES_ASIG
        self.addCleanup(lambda: (setattr(nucleo, "ASIGNATURAS", antes[0]), setattr(nucleo, "CLAVES_ASIG", antes[1])))
        with mock.patch.dict(config.C, {"estudios": "uni", "asignaturas": [("optica", "Óptica", ("optica",))]}):
            nucleo.refrescar_curso()
            self.assertEqual(nucleo.ASIGNATURAS, {"optica": "Óptica", "calculo-2": "Calculo 2", "topologia": "Topología"})
            self.assertEqual(nucleo.asignatura_de("Parcial de Topología"), "topologia")

    def test_las_notas_esten_en_la_seccion_que_esten(self):
        tabla = "| Parte | Peso | Nota | Mínimo |\n|---|---|---|---|\n| Parcial | 30 % | 7,5 | |\n| Final | 70 % | | 4 |\n"
        suelta = "| Día | Hora |\n|---|---|\n| lunes | 9 |\n\n"
        for cabeza in ("## Notas\n\n", "## Evaluación\n\n", suelta + "## Cómo se evalúa\n\n"):
            self.pon("dev/uni/optica/README.md", "# Óptica\n\n" + cabeza + tabla)
            self.assertEqual([(x["n"], x["peso"], x["nota"], x["minimo"]) for x in estudios.notas_asignatura("optica")], [("Parcial", 30.0, 7.5, None), ("Final", 70.0, None, 4.0)], cabeza)
        self.pon("dev/uni/optica/README.md", "# Óptica\n\n" + suelta)
        self.assertIsNone(estudios.notas_asignatura("optica"))

    def c(self):
        return json.loads(self.lee("ursaos.json"))

    def corre(self, *a):
        return orden.corre(list(a), datetime(2027, 5, 12, 16, 20))

    def test_una_asignatura(self):
        self.assertIn("queda montada en ~/dev/uni/calculo-i", self.corre("asignatura", "Cálculo", "I")[0])
        self.assertEqual(self.c()["asignaturas"][-1], ["calculo-i", "Cálculo I", ["calculo"]])
        self.assertEqual(sorted(os.listdir(os.path.join(self.casa, "dev/uni/calculo-i"))), ["README.md", "apuntes", "ejercicios", "examenes", "material"])
        self.assertIn("## Notas", self.lee("dev/uni/calculo-i/README.md"))
        # La segunda parte: ninguna de las dos se queda con «cálculo»
        self.corre("asignatura", "Cálculo II")
        self.assertEqual([x[2] for x in self.c()["asignaturas"]], [["historia", "arte"], ["calculo i"], ["calculo ii"]])
        self.pon("dev/uni/calculo-ii/README.md", "lo mío")
        self.assertIn("ya estaba", self.corre("asignatura", "Cálculo II")[0])
        self.assertEqual(self.lee("dev/uni/calculo-ii/README.md"), "lo mío")
        self.assertEqual(sum(f.startswith("ursaos.json.antes-") for f in self.arbol()), 1, "una copia al día, no una por asignatura")
        for malo in (("asignatura",), ("asignatura", "¿?")):
            self.assertRaises(orden.Mal, self.corre, *malo)
        self.pon("dev/organizador/scripts/curso.json", "{}")
        self.assertRaisesRegex(orden.Mal, "salen de ~/dev/organizador/scripts/curso.json", self.corre, "asignatura", "Física")

    def test_seis_a_la_vez(self):
        hs = [threading.Thread(target=ampliar.asignatura, args=("Materia %s" % n,)) for n in ("uno", "dos", "tres", "cuatro", "cinco", "seis")]
        with mock.patch.object(config, "leer", lambda *a: {}):      # AVISOS es de todos los hilos; de verdad, cada orden es un programa
            [h.start() for h in hs]
            [h.join() for h in hs]
        self.assertEqual(len(self.c()["asignaturas"]), 7)

    def test_una_carpeta(self):
        dice = self.corre("area", "El huerto", "plantar", "y regar", "--emoji", "🥕", "--palabras", "huerto, tomate", "--sala", "taller", "--carpeta", "personal/huerto", "--discreta")[0]
        self.assertIn("🥕 El huerto ya tiene su carpeta (~/dev/personal/huerto)", dice)
        a = self.c()["areas"][-1]
        self.assertEqual((a["nombre"], a["para"], a["palabras"], a["sala"], a["privacidad"], a["carpeta"]), ("el-huerto", "plantar y regar", ["huerto", "tomate"], "taller", "discreta", "personal/huerto"))
        t = self.lee("dev/personal/huerto/CLAUDE.md")
        self.assertTrue(t.startswith("# 🥕 El huerto") and "**Discreta.**" in t and "{{" not in t, t)
        antes = self.lee("ursaos.json")
        for malo in (("area", "El huerto", "otra vez"), ("area", "Sin para"), ("area", "x", "y", "--sala", "recepcion"), ("area", "x", "y", "--carpeta", "../fuera"), ("area", "x", "y", "--rara")):
            self.assertRaises(orden.Mal, self.corre, *malo)
        self.assertEqual(self.lee("ursaos.json"), antes)
        self.assertRaisesRegex(orden.Mal, "ya es uni", self.corre, "area", "Otra uni", "estudiar", "--estudios")

    def test_empezar_a_estudiar_mas_tarde(self):
        os.unlink(poner.config.FICHERO)
        poner.hacer(dict(ADA, perfiles=[], estudios="", asignaturas=[], areas=ADA["areas"][1:]))
        self.assertRaisesRegex(orden.Mal, "--estudios", self.corre, "asignatura", "Física")
        self.corre("area", "La carrera", "clases y exámenes", "--estudios")
        c = self.c()
        self.assertEqual((c["estudios"], c["perfiles"], c["areas"][-1]["sala"]), ("la-carrera", ["estudiante"], "biblioteca"))
        for r in ("00-general/RECORDATORIOS.md", "00-general/formatos.md", ".claude/skills/estudiar/SKILL.md"):
            self.assertTrue(os.path.isfile(os.path.join(self.casa, "dev/la-carrera", r)), r)
        self.assertIn('duda "sus palabras"', lee(self.casa, "dev/la-carrera/CLAUDE.md"))

    def test_un_calendario(self):
        self.corre("calendario", "Mis", "clases", "clase")
        self.corre("calendario", "Mío", "festivo")
        c = self.c()
        self.assertEqual((c["calendarios"]["Mis clases"], c["calendarios"]["Mío"], c["calendarios_cambiar"]), ("clase", "festivo", []), "en uno de festivos no se apunta")
        for malo in (("calendario", "Clases", "marciano"), ("calendario", "clase"), ("calendario",)):
            self.assertRaises(orden.Mal, self.corre, *malo)

    def test_mas_skills(self):
        self.assertEqual(ampliar.mas_skills([]), [])
        self.assertEqual([n for n, _ in ampliar.mas_skills(["desarrollador"])], list(perfiles.todos()["desarrollador"]["skills"]))
        self.assertEqual(self.c()["perfiles"], ["desarrollador", "estudiante"])
        import shutil
        shutil.rmtree(os.path.join(self.casa, "dev/uni/.claude/skills/estudiar"))
        self.assertEqual(ampliar.mas_skills([]), [("estudiar", os.path.join(self.casa, "dev/uni/.claude/skills"))], "una que faltaba")
        self.assertRaisesRegex(poner.No, "desarrollador, estudiante|estudiante, desarrollador", ampliar.mas_skills, ["marciano"])

    def test_sin_instalar(self):
        os.unlink(poner.config.FICHERO)
        self.assertRaisesRegex(orden.Mal, "instalar UrsaOS", self.corre, "asignatura", "Física")


BUENO = """# Horario

**Clases:** del 2026-09-07 al 2026-12-18
**Sin clase:** 2026-10-12 · del 2026-12-07 al 2026-12-08

| Día | De | A | Qué | Aula |
|---|---|---|---|---|
| Lunes | 09:00 | 10:45 | **Óptica**, grupo 2; tarde | 2.1 |
| martes y jueves | 9 | 10.30 | Historia | |
| 2027-01-12 | 16:00 | 18:00 | Examen de Óptica | 3.1 |
| 2026-12-20 | | | Entrega | |
"""


class Horario(unittest.TestCase):
    AHORA = datetime(2026, 9, 1, tzinfo=timezone.utc)

    def test_el_ejemplo_de_la_skill(self):
        t = lee(perfiles.CARPETA, "estudiante", "skills", "montar-el-curso", "SKILL.md")
        h = horario.leer(re.search(r"(?ms)^```markdown\n(.*?)^```", t).group(1))
        self.assertEqual((h["desde"], len(h["sin"]), len(h["filas"]), horario.avisos(h)), (date(2026, 9, 7), 3, 2, []))

    def test_lo_lee(self):
        h = horario.leer(BUENO)
        self.assertEqual([(f.get("dia"), f.get("fecha"), f["de"], f["a"], f["que"], f["aula"]) for f in h["filas"]], [
            (0, None, 540, 645, "Óptica, grupo 2; tarde", "2.1"), (1, None, 540, 630, "Historia", ""), (3, None, 540, 630, "Historia", ""),
            (None, date(2027, 1, 12), 960, 1080, "Examen de Óptica", "3.1"), (None, date(2026, 12, 20), None, None, "Entrega", "")])
        self.assertEqual([len(horario.dias_de(h, f)) for f in h["filas"][:3]], [13, 14, 15])
        self.assertEqual(horario.avisos(h), ["«Entrega» cae en domingo (2026-12-20). ¿Seguro?"])

    def test_el_calendario_repite_los_mismos_dias(self):
        """La regla del .ics (cuántas semanas y cuáles se saltan), desarrollada a mano, da los días de verdad."""
        h = horario.leer(BUENO)
        s = horario.ics(h, "Europe/Madrid", self.AHORA)
        self.assertEqual((s.count("\r\n"), max(len(x.encode("utf-8")) for x in s.split("\r\n")) <= 75), (s.count("\n"), True))
        s = s.replace("\r\n ", "")
        evs = re.findall(r"BEGIN:VEVENT\r\n(.*?)END:VEVENT", s, re.S)
        self.assertEqual((len(evs), len(set(re.findall(r"UID:(\S+)", s)))), (5, 5))
        for f, ev in zip(h["filas"][:3], evs):
            uno = datetime.strptime(re.search(r"DTSTART;TZID=Europe/Madrid:(\d{8})T090000", ev).group(1), "%Y%m%d").date()
            fuera = set(re.findall(r"EXDATE;TZID=Europe/Madrid:(\d{8})", ev))
            n = int(re.search(r"COUNT=(\d+)", ev).group(1))
            dias = [date.fromordinal(uno.toordinal() + 7 * i) for i in range(n)]
            self.assertEqual([d for d in dias if d.strftime("%Y%m%d") not in fuera], horario.dias_de(h, f))
        self.assertIn("SUMMARY:Óptica\\, grupo 2\\; tarde", evs[0])
        self.assertIn("DTSTART;VALUE=DATE:20261220\r\nDTEND;VALUE=DATE:20261221", evs[4])
        self.assertIn("DTSTART:20261025T030000\r\nTZOFFSETFROM:+0200\r\nTZOFFSETTO:+0100", s, "el cambio de hora de octubre")
        self.assertEqual(re.findall(r"UID:\S+", s), re.findall(r"UID:\S+", horario.ics(h, "Europe/Madrid", datetime(2026, 9, 2, tzinfo=timezone.utc))), "corregido y abierto otra vez, no se repite")

    def test_lo_que_no_se_entiende(self):
        cab = "**Clases:** del 2026-09-07 al 2026-12-18\n| Día | De | A | Qué |\n|---|---|---|---|\n"
        for fila, dice in (("| Lunez | 9 | 10 | x |", "no es un día"), ("| Lunes | 10 | 9 | x |", "antes de empezar"), ("| Lunes | 25:00 | 26 | x |", "no es una hora"), ("| Lunes | 9 | 10 | |", "Falta qué"),
                           ("| 2026-02-30 | 9 | 10 | x |", "no es una fecha"), ("", "ninguna fila")):
            self.assertRaisesRegex(horario.Mal, dice, horario.leer, cab + fila)
        self.assertRaisesRegex(horario.Mal, "de qué día a qué día", horario.leer, "| Lunes | 9 | 10 | x |")
        self.assertEqual(horario.avisos(horario.leer(cab + "| Lunes | 9 | 11 | A |\n| L | 10:30 | 12 | B |\n| M | 9 | 11 | C |")), ["Lunes: «A» y «B» son a la vez."])

    def test_la_orden_entera(self):
        import tempfile
        with tempfile.TemporaryDirectory() as t:
            r = os.path.join(t, "horario.md")
            with open(r, "w", encoding="utf-8") as f:
                f.write(BUENO)
            p = subprocess.run([sys.executable, horario.__file__, r, "--zona", "America/Bogota"], capture_output=True, text=True)
            self.assertEqual(p.returncode, 0, p.stderr)
            self.assertIn("3 clases por semana y 2 días sueltos", p.stdout)
            self.assertIn("TZID:America/Bogota", lee(t, "horario.ics"))
            p = subprocess.run([sys.executable, horario.__file__, os.path.join(t, "no-esta.md")], capture_output=True, text=True)
            self.assertEqual((p.returncode, "✗" in p.stderr), (1, True))


if __name__ == "__main__":
    unittest.main()
