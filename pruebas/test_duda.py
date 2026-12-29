# test_duda.py — «¿Qué no te sale?» (26 dic): encuentra el apartado con sus palabras, en los dos idiomas; lo tapado sigue tapado; y ni por aquí ni por
# ⌘K sale nada de lo privado, de las copias viejas ni de un simulacro.
import os
import shutil
import sys
import tempfile
import unittest

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, "panel"))
os.environ["URSA_CONFIG"] = os.path.join(RAIZ, "pruebas", "ursaos.json")
import buscador   # noqa: E402
import config     # noqa: E402
import duda       # noqa: E402
import hojas      # noqa: E402
import nucleo     # noqa: E402

LENTES = """# Tema 5 — Lentes

## 1. ✍️ La hoja de lentes

### 1.1 Dos lentes juntas

La distancia focal de una, la distancia focal de la otra y la distancia focal de las dos: tres distancias focales.

### 1.2 Una lente rota

La distancia focal no cambia: cada trozo tiene la misma distancia focal. *Focal length*, otra vez.

## 2. 🔑 *Focal length* (FL)

*(jue 6 may, `10:20–14:00`)* Lo que más cayó.

### 2.1 La definición

$$f = \\\\frac{d}{2} \\\\quad \\\\text{distancia focal}$$

Es lo que hay de la lente al punto donde se juntan los rayos.

> 💡 **Esto te costó — 7 may.** Pensabas que la distancia focal era el tamaño de la lente.

## 3. `__foco__`: cómo se llama en el programa

Se pone una vez, al empezar.
"""
VOZ = "| Inglés | Español |\n|---|---|\n| fringe | franja |\n| grating | red de difracción |\n| eigenvalue | autovalor, valor propio |\n"


class Dudas(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.casa = tempfile.mkdtemp(prefix="ursa-duda-")
        cls.antes = nucleo.DEV, nucleo.CUATRI, dict(nucleo.ASIGNATURAS), config.en, buscador.es_privada
        uni = os.path.join(cls.casa, "universidad")
        nucleo.DEV, nucleo.CUATRI = cls.casa, uni
        nucleo.ASIGNATURAS.clear()
        nucleo.ASIGNATURAS.update(optica="Óptica", termodinamica="Termodinámica")
        config.en = lambda que, *mas: os.path.join(uni, *mas)
        buscador.es_privada = lambda rel: (rel + "/").startswith("universidad/diario/")
        for asig in nucleo.ASIGNATURAS:
            shutil.copytree(os.path.join(RAIZ, "pruebas", "ada", asig), os.path.join(uni, asig, "apuntes"))
        cls.pon("universidad/optica/apuntes/vocabulario.md", VOZ)
        secreto = "# Tema\n\n## Las franjas secretas\n\nLa franja sale cada 4,5 mm: palabrasecreta.\n"
        for d in ("universidad/00-general/copias/2026-10-01/apuntes", "universidad/optica/examenes/2027-05-09-simulacro-final/apuntes", "universidad/diario/apuntes",
                  "universidad/optica/examenes/banco-de-preguntas/apuntes", "universidad/.oculta/apuntes", "universidad/suelta/apuntes"):
            cls.pon(d + "/tema.md", secreto)
        cls.pon("universidad/suelta/.privado", "")

    @classmethod
    def tearDownClass(cls):
        nucleo.DEV, nucleo.CUATRI, asigs, config.en, buscador.es_privada = cls.antes
        nucleo.ASIGNATURAS.clear()
        nucleo.ASIGNATURAS.update(asigs)
        duda._indice["de"] = None
        shutil.rmtree(cls.casa)

    @classmethod
    def pon(cls, rel, texto):
        r = os.path.join(cls.casa, rel)
        os.makedirs(os.path.dirname(r), exist_ok=True)
        with open(r, "w", encoding="utf-8") as f:
            f.write(texto)

    def primero(self, q, **k):
        x = duda.buscar(q, **k)
        return x["lista"][0]["titulo"].split(" (")[0] if x["lista"] else None

    def test_con_sus_palabras(self):
        for q, t in (("¿Por qué se juntan las franjas si separo las rendijas?", "Cada cuánto sale una franja"),
                     ("por qué dos bombillas no hacen interferencias", "Por qué dos bombillas no hacen franjas"),
                     ("tres polarizadores", "La ley de Malus"), ("gafas de sol", "El ángulo de Brewster: por qué unas gafas quitan los reflejos"),
                     ("qué signo tiene el trabajo si comprimo un gas", "El primer principio y sus signos"), ("cuánto rinde una máquina de carnot", "El rendimiento de Carnot"),
                     ("expansión en el vacío", "La expansión libre"), ("qué es la entropía", "Qué mide la entropía")):
            self.assertEqual(self.primero(q), t, q)

    def test_lo_que_es_va_antes(self):
        """El apartado que trata justo de eso va antes que los que lo nombran sin parar; y uno sin título propio va de lo que diga el de arriba."""
        self.pon("universidad/optica/apuntes/tema-5-lentes.md", LENTES)
        try:
            for q in ("qué es la distancia focal", "no entiendo lo de la focal length", "qué es la distancia focal en óptica", "óptica: distancia focal"):
                x = duda.buscar(q)["lista"]
                self.assertEqual((x[0]["titulo"], x[0]["costo"]), ("La definición", True), q)
                self.assertNotIn("$$", x[0]["trozo"], "una fórmula en bruto no se lee")
                self.assertNotIn(True, [y["costo"] for y in x[1:]])
            self.assertEqual(self.primero("qué es FL"), "La definición", "lo del paréntesis es otro nombre")
            self.assertEqual(self.primero("ejercicio de dos lentes juntas, distancia focal"), "Dos lentes juntas", "si pide un ejercicio, el ejercicio")
            self.assertEqual(self.primero("para qué sirve foco"), "__foco__: cómo se llama en el programa")
        finally:
            os.remove(os.path.join(self.casa, "universidad/optica/apuntes/tema-5-lentes.md"))

    def test_en_los_dos_idiomas(self):
        for q, t in (("resolving power", "Separar dos colores: el poder de resolución"), ("fringe spacing", "Cada cuánto sale una franja"), ("gratings", "Qué es una red"),
                     ("efficiency of a carnot cycle", "El rendimiento de Carnot"), ("polarization", "Luz natural y luz polarizada")):
            self.assertEqual(self.primero(q), t, q)
        for a, b in (("matrices", "matrix"), ("función", "function"), ("teoremas", "theorem"), ("polinomio", "polynomial"), ("simétrica", "symmetric"), ("clases", "class"),
                     ("bases", "basis"), ("método", "methods"), ("límites", "limit")):
            self.assertEqual(duda.raices(a), duda.raices(b), (a, b))
        self.assertIn("integr_part", duda.senas("integrar por partes"))
        self.assertIn("integr_part", duda.senas("integration by parts"))

    def test_lo_que_ensena(self):
        x = duda.buscar("por qué se juntan las franjas si separo las rendijas")["lista"][0]
        self.assertEqual([x["asig"], x["nombre"], x["num"], x["tema"], x["ruta"]], ["optica", "Óptica", "1", "Ondas", "universidad/optica/apuntes/tema-1-ondas.md"])
        with open(os.path.join(self.casa, x["ruta"]), encoding="utf-8") as f:
            self.assertTrue(f.read().splitlines()[x["linea"] - 1].startswith("### 1.1 Cada cuánto"))
        self.assertIn("se juntan", x["trozo"])
        self.assertNotIn("**", x["trozo"])
        for y in duda.buscar("franja longitud de onda 600 nm d L")["lista"]:
            self.assertNotIn("4,5 mm", y["trozo"], "la solución tapada no se cuenta en la lista")
            self.assertLessEqual(len(y["trozo"]), 170)

    def test_cuando_no_esta(self):
        self.assertEqual(duda.buscar("agujeros negros supermasivos"), {"lista": [], "cerca": False})
        self.assertEqual(duda.buscar("de la que"), {"lista": [], "cerca": False})
        self.assertEqual(duda.buscar(""), {"lista": [], "cerca": False})
        x = duda.buscar("telescopio espejo parabólico foco rendija")
        self.assertTrue(x["cerca"], "solo se parece: se dice")

    def test_con_ayuda(self):
        self.assertIsNone(self.primero("deslumbra en la playa"))
        self.assertEqual(self.primero("deslumbra en la playa", mas="ángulo de Brewster, polarizado, agua"), "El ángulo de Brewster: por qué unas gafas quitan los reflejos")
        self.assertIsNone(self.primero("agujeros negros", mas="singularidad, event horizon, Hawking"), "una palabra suelta de la IA es casualidad")
        # desde una asignatura, lo suyo va delante; y si no está ahí, sale igual
        self.assertEqual(duda.buscar("qué fallo es el de siempre", asig="termodinamica")["lista"][0]["asig"], "termodinamica")
        self.assertEqual(duda.buscar("qué fallo es el de siempre", asig="optica")["lista"][0]["asig"], "optica")
        self.assertEqual(duda.buscar("ley de malus", asig="termodinamica")["lista"][0]["asig"], "optica")

    def test_nunca_sale(self):
        self.assertNotIn("palabrasecreta", repr(duda.buscar("franjas secretas palabrasecreta")))
        self.assertEqual({t["ruta"].split("/")[1] for t in duda._indice["trozos"]}, {"optica", "termodinamica"})
        for r in ("universidad/diario/apuntes/tema.md", "../../etc/passwd", "/etc/passwd", "universidad/00-general/copias/2026-10-01/apuntes/tema.md", ""):
            self.assertIn("error", duda.apunte(r, 1))
        buscador._indice["hora"] = 0
        self.assertEqual(buscador.buscar("palabrasecreta"), [], "tampoco por ⌘K")
        self.assertTrue(buscador.buscar("bombillas"))
        # Un simulacro, ni en su carpeta ni suelto
        sueltos = "universidad/optica/simulacro-final.md", "universidad/optica/examenes/2026-10-01-simulacro/enunciado.md"
        for r in sueltos:
            self.pon(r, "# Final\n\nCalcula la preguntasorpresa.\n")
        buscador._indice["hora"] = 0
        try:
            self.assertEqual(buscador.buscar("preguntasorpresa"), [])
        finally:
            for r in sueltos:
                os.remove(os.path.join(self.casa, r))
        buscador._indice["hora"] = 0

    def test_el_apartado(self):
        x = duda.buscar("cada cuánto sale una franja")["lista"][0]
        h = duda.apunte(x["ruta"], x["linea"], "por qué se juntan las franjas")
        self.assertEqual([h["titulo"], h["nota"], h["cuelga"]], ["Cada cuánto sale una franja (fringe spacing)", "min 21:30–34:00", ["La doble rendija (Young's double slit)"]])
        self.assertEqual([h["antes"]["titulo"], h["despues"]["titulo"]], ["La doble rendija (Young's double slit)", "Por qué dos bombillas no hacen franjas"])
        self.assertIn("se juntan", h["bloques"][h["aqui"]]["x"])
        tapado = [b for b in h["bloques"] if b["t"] == "tapado"]
        self.assertEqual(len(tapado), 1)
        self.assertTrue(tapado[0]["x"].startswith("El problema de clase"))
        self.assertIn("4,5 mm", repr(tapado[0]["dentro"]))
        self.assertNotIn("4,5 mm", repr([b for b in h["bloques"] if b["t"] != "tapado"]))
        self.assertEqual(duda.apunte(x["ruta"], x["linea"] + 2)["linea"], x["linea"], "una línea de dentro lleva a su apartado")
        self.assertIsNone(duda.apunte(x["ruta"], 1)["antes"])

    def test_se_entera_de_lo_nuevo(self):
        self.assertIsNone(self.primero("holografía"))
        self.pon("universidad/optica/apuntes/tema-4-holografia.md", "# Tema 4 — Holografía\n\n## 1. Cómo se graba un holograma\n\nCon la interferencia de dos haces.\n")
        try:
            self.assertEqual(self.primero("holograma"), "Cómo se graba un holograma")
        finally:
            os.remove(os.path.join(self.casa, "universidad/optica/apuntes/tema-4-holografia.md"))
        self.assertIsNone(self.primero("holograma"))


class Titulos(unittest.TestCase):
    def test_sin_adornos(self):
        for t, n in (("0. 🎯 Resumen para el examen *(12 may 2027)*", "Resumen para el examen"), ("3. ✍️ `=` no copia una lista", "= no copia una lista"),
                     ("3.1 `∫ t sin t dt` — el clásico", "∫ t sin t dt — el clásico"), ("(a), (b) — con `n`", "(a), (b) — con n"), ("— ¿Qué?", "¿Qué?"),
                     ("4. ② 🔑 *Rolle's theorem*", "② Rolle's theorem"), ("los `__` de los *setters* y `__init__`", "los __ de los setters y __init__")):
            self.assertEqual(hojas._nombre(t), n)
        self.assertEqual(nucleo.sin_markdown("**a** `b*c*d` [x](http://y) *z* ~~t~~ `"), "a b*c*d x z t")


class Tapado(unittest.TestCase):
    def test_details(self):
        b = hojas.bloques("Antes\n\n<details>\n<summary>La <code>x</code> buena</summary>\n\n- uno\n- dos\n\n<details><summary>Más</summary>\nhondo\n</details>\n</details>\n\nDespués")
        self.assertEqual([x["t"] for x in b], ["texto", "tapado", "texto"])
        self.assertEqual([b[1]["x"], [x["t"] for x in b[1]["dentro"]]], ["La `x` buena", ["punto", "punto", "tapado"]])
        self.assertEqual(b[1]["dentro"][2]["dentro"][0]["x"], "hondo")
        b = hojas.bloques("Antes.\n<details><summary>Solución</summary>x = 2</details>\nDespués.")
        self.assertEqual([(x["t"], x["x"]) for x in b], [("texto", "Antes."), ("tapado", "Solución"), ("texto", "Después.")], "en una sola línea")
        self.assertEqual(hojas.bloques("<details>\nsin cerrar")[0]["dentro"][0]["x"], "sin cerrar")
        self.assertEqual(hojas.bloques("<details>\n<summary>nada</summary>\n</details>"), [])


if __name__ == "__main__":
    unittest.main()
