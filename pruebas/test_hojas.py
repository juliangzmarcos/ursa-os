# -*- coding: utf-8 -*-
"""Lo que hay que saberse de cada tema (hojas.py): qué apartados coge, cómo parte el texto y qué tarjetas salen."""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import hojas  # noqa: E402
import nucleo  # noqa: E402

APUNTE = """# Tema 3 — Óptica

## 0. 🎯 Resumen para el examen *(12 may 2027)*

**Todo es una idea:** la luz se dobla.
Y sigue aquí, en la misma frase.

| Te preguntan | Miras | Dónde |
|---|---|---|
| ¿Se refleja? | el ángulo, `θ₁ = θ₂` | § 2 |
| `|r|` | lo que vale \\| entre barras | § 3 |

1. 🔑 **Ley de Snell**: `n₁ sen θ₁ = n₂ sen θ₂`
   con los ángulos desde la normal.
- Un punto normal, con [un enlace](../otro.md).

```
## esto es código, no un título
n = c / v
```

> Ojo con los grados.
> Y con los radianes.

---

## 1. Hash: las funciones resumen

No es un resumen.

## Lo que hay que saberse
| Página del PDF | De qué va |
|---|---|
| 12, 15 | Huygens |
| part-1 · 3 | Newton |
"""


class Hojas(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.TemporaryDirectory()
        self.antes = nucleo.CUATRI, nucleo.ASIGNATURAS, nucleo.DEV
        nucleo.CUATRI, nucleo.ASIGNATURAS, nucleo.DEV = self.d.name, {"optica": "Óptica"}, self.d.name
        for f, t in {"apuntes/tema-3-la-luz.md": APUNTE, "apuntes/tema-12-ai-optics.md": "## Fórmulas\n\nf = 1/d\n", "apuntes/vocabulario.md": "## Resumen\nno",
                     "apuntes/tema-1-nada.md": "## Otra cosa\n\nhola", "apuntes/lab-2-lentes.md": "## Key points\n\n- **Lens**: bends light\n",
                     "chuleta-final.pdf": "", "chuleta-final.html": "", "plan-final-soluciones.pdf": "", "material/propio/esquema-lentes-2027-05-02.jpg": "",
                     "material/propio/apuntes-de-otro.pdf": ""}.items():
            r = os.path.join(self.d.name, "optica", f)
            os.makedirs(os.path.dirname(r), exist_ok=True)
            with open(r, "w", encoding="utf-8") as g:
                g.write(t)

    def tearDown(self):
        nucleo.CUATRI, nucleo.ASIGNATURAS, nucleo.DEV = self.antes
        self.d.cleanup()

    def test_que_apartados(self):
        self.assertEqual([n for n, _ in hojas.apartados(APUNTE)], ["Resumen para el examen", "Lo que hay que saberse"])
        self.assertIn("## esto es código", hojas.apartados(APUNTE)[0][1])      # lo de dentro de ``` no corta el apartado
        self.assertEqual(hojas.apartados("## Resumen\n\n---\n"), [])
        self.assertEqual(hojas.apartados(""), [])

    def test_en_bloques(self):
        b = hojas.bloques(hojas.apartados(APUNTE)[0][1])
        self.assertEqual([x["t"] for x in b], ["texto", "tabla", "punto", "punto", "codigo", "cita"])
        self.assertTrue(b[0]["x"].endswith("la luz se dobla. Y sigue aquí, en la misma frase."))
        self.assertEqual(b[1]["cab"], ["Te preguntan", "Miras", "Dónde"])
        self.assertTrue(all(len(f) == 3 for f in b[1]["filas"]))
        self.assertEqual(b[1]["tapa"], [1])                                       # «Dónde» no es una respuesta
        self.assertEqual((b[2]["m"], b[2]["q"]), ("1.", "🔑 **Ley de Snell**:"))
        self.assertTrue(b[2]["a"].endswith("con los ángulos desde la normal."))   # la línea de debajo, dentro del mismo punto
        self.assertEqual((b[3]["x"], b[3].get("q")), ("Un punto normal, con un enlace.", None))
        self.assertEqual(b[4]["x"].splitlines()[-1], "n = c / v")
        self.assertEqual(b[5]["x"], "Ojo con los grados. Y con los radianes.")

    def test_lo_raro_no_rompe(self):
        for t in ("```\nsin cerrar", "| a |\n|---|", "| a | b |", "|", "> ", "1.", "- ", "#", "| a | b |\n|---|---|\n| solo una |", "***", "**a**: b"):
            hojas.bloques(t)
        self.assertEqual(hojas.bloques("| Clase | Minutos |\n|---|---|\n| mar 6 | 3:00 |"), [])
        b = hojas.bloques("| | Pregunta | Si es que sí |\n|---|---|---|\n| 1 | ¿Es par? | se dobla |\n| 2 | ¿Es impar? | nada |")[0]
        self.assertEqual((b["pre"], b["tapa"]), (1, [2]))                           # la primera columna solo numera
        self.assertEqual(hojas.bloques("| a | b |\n|---|---|\n| solo una |")[0]["filas"], [["solo una", ""]])

    def test_la_asignatura(self):
        d = hojas.de("optica")
        self.assertEqual([(h["num"], h["tema"]) for h in d["lista"]], [("3", "La luz"), ("12", "AI optics"), ("Lab 2", "Lentes")])      # por número, y los labs al final
        self.assertEqual(sorted((x["nombre"], x["foto"]) for x in d["a_mano"]), [("Chuleta final", False), ("Esquema lentes", True)])
        self.assertTrue(next(x for x in d["a_mano"] if not x["foto"])["ruta"].endswith(".pdf"))
        self.assertEqual(hojas.cuantas("optica"), 3)
        self.assertIn("error", hojas.de("../otra"))

    def test_el_nombre_del_tema(self):
        """Los ficheros van sin tildes; el título de dentro, con ellas."""
        for f, t, sale in (("tema-3-polarizacion.md", "# Tema 3 — Polarización", ("3", "Polarización")), ("tema-3-polarizacion.md", "", ("3", "Polarizacion")),
                           ("chapter-5-ai-methods.md", "# Chapter 5: AI Methods", ("5", "AI methods")), ("practica-2.md", "# Práctica 2", ("Pr. 2", "Práctica 2"))):
            self.assertEqual(hojas._tema(f, t), sale)
        for f, t, sale in (("modulo-1-hojas-de-calculo.md", "# Módulo 1 — Hojas de cálculo", "Módulo 1 · Hojas de cálculo"), ("units-2-4-computing.md", "", "Units 2–4 · Computing"),
                           ("practica-2.md", "# Práctica 2", "Práctica 2"), ("indice-final.md", "# 📇 Índice final", "Índice final")):
            self.assertEqual(hojas.nombre_tema(f, t), sale)
        self.assertEqual(sorted(["tema-10-z.md", "lab-1.md", "tema-2-a.md", "indice.md"], key=hojas.orden), ["tema-2-a.md", "tema-10-z.md", "indice.md", "lab-1.md"])

    def test_en_tarjetas(self):
        t = {x["q"]: x["a"] for x in hojas.tarjetas("optica")}
        self.assertEqual(t["¿Se refleja?"], "el ángulo, θ₁ = θ₂")
        self.assertIn("Ley de Snell", t)
        self.assertEqual(t["Lens"], "bends light")
        self.assertFalse([q for q in t if "12" in q or "part" in q])              # números de página, no preguntas


if __name__ == "__main__":
    unittest.main()
