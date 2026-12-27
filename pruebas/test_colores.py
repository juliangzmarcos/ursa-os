#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
test_colores.py — que los colores de cada mundo se lean y se distingan, también con daltonismo (25 dic 2026).

Los lee de app/fuentes/mundos/estilo.swift: al añadir un mundo o cambiar un color, esto lo mide. Para ver los números: test_colores.py --tabla
  · la letra sobre su carta: contraste de 7 o más; el color elegido, 4,5; los del día, 3;
  · las asignaturas (cinco colores): todas entre sí, a 15 o más de distancia con vista normal y a 8 con cada daltonismo (OKLab × 100).
"""
import itertools
import os
import re
import sys
import unittest

FICHA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "app", "fuentes", "mundos", "estilo.swift")
VISTA = {"normal": ((1, 0, 0), (0, 1, 0), (0, 0, 1)),
         "sin rojo": ((0.152286, 1.052583, -0.204868), (0.114503, 0.786281, 0.099216), (-0.003882, -0.048116, 1.051998)),
         "sin verde": ((0.367322, 0.860646, -0.227968), (0.280085, 0.672501, 0.047413), (-0.011820, 0.042940, 0.968881)),
         "sin azul": ((1.255528, -0.076749, -0.178779), (-0.078411, 0.930809, 0.147602), (0.004733, 0.691367, 0.303900))}


def lineal(c):
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in ((c >> 16 & 255) / 255, (c >> 8 & 255) / 255, (c & 255) / 255)]


def oklab(r):
    l, m, s = (max(0, a * r[0] + b * r[1] + c * r[2]) ** (1 / 3) for a, b, c in
               ((0.4122214708, 0.5363325363, 0.0514459929), (0.2119034982, 0.6806995451, 0.1073969566), (0.0883024619, 0.2817188376, 0.6299787005)))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def visto(c, ojos):
    r = lineal(c)
    return oklab([min(1, max(0, sum(f[j] * r[j] for j in range(3)))) for f in VISTA[ojos]])


def distancia(a, b, ojos="normal"):
    return 100 * sum((x - y) ** 2 for x, y in zip(visto(a, ojos), visto(b, ojos))) ** 0.5


def contraste(a, b):
    x, y = sorted((0.2126 * r + 0.7152 * g + 0.0722 * z for r, g, z in (lineal(a), lineal(b))), reverse=True)
    return (x + 0.05) / (y + 0.05)


def mundos():
    """{mundo: {"carta": (claro, oscuro), "tinta": …, "variantes": {nombre: …}, "tipos": {…}, "series": […]}}"""
    with open(FICHA, encoding="utf-8") as f:
        s = f.read()
    s, par, r = s[s.index("static let de: ["):], r"(?:k|Color)\(0x(\w{6}), 0x(\w{6})", {}
    trozos = re.split(r"\n        \.(\w+): FichaDelMundo\(", s)
    dos = lambda m: (int(m[0], 16), int(m[1], 16))
    for nombre, t in zip(trozos[1::2], trozos[2::2]):
        uno = lambda q: dos(re.search(r"\b%s: %s" % (q, par), t).groups())
        va = t[t.index("variantes: ["):t.index("tipos: [")]
        r[nombre] = {"carta": uno("carta"), "fondo": uno("fondo"), "tinta": uno("tinta"),
                     "variantes": {m[0]: dos(m[1:]) for m in re.findall(r'v\("([^"]+)", 0x(\w{6}), 0x(\w{6})', va) + re.findall(r'init\("([^"]+)", %s' % par, va)},
                     "papeles": {m[0]: dos(m[3:]) for m in re.findall(r'init\("([^"]+)", %s\), papel: %s' % (par, par), va)},       # la variante que trae su fondo
                     "tipos": {m[0]: dos(m[1:]) for m in re.findall(r'"(\w+)": %s' % par, t[t.index("tipos: ["):t.index("series: [")])},
                     "series": [dos(m) for m in re.findall(par, t[t.index("series: ["):].split("]")[0])]}
    return r


def medidas(d):
    """[(qué, de claro o de oscuro, lo que da, lo mínimo)]"""
    r = []
    for i, luz in enumerate(("claro", "oscuro")):
        c = d["carta"][i]
        r.append(("la letra", luz, contraste(d["tinta"][i], c), 7))
        r += [("«%s»" % n, luz, contraste(v[i], d["papeles"].get(n, d["carta"])[i]), 4.5) for n, v in d["variantes"].items()]
        r += [("la letra en «%s»" % n, luz, contraste(d["tinta"][i], p[i]), 7) for n, p in d["papeles"].items()]
        r += [("lo de %s" % n, luz, contraste(v[i], c), 3) for n, v in d["tipos"].items()]
        r += [("asignatura %d" % (k + 1), luz, contraste(v[i], c), 2) for k, v in enumerate(d["series"])]
        for ojos in VISTA:
            for (a, x), (b, y) in itertools.combinations(enumerate(d["series"], 1), 2):
                r.append(("asignaturas %d y %d, %s" % (a, b, ojos), luz, distancia(x[i], y[i], ojos), 15 if ojos == "normal" else 8))
    return r


class Colores(unittest.TestCase):
    def test_estan_todos(self):
        ms = mundos()
        self.assertGreaterEqual(len(ms), 6)
        for n, d in ms.items():
            self.assertGreaterEqual(len(d["variantes"]), 3, n)
            self.assertEqual(len(d["series"]), 5, n)
            self.assertLessEqual({"examen", "otro"}, set(d["tipos"]), n)          # lo demás puede ir todo del mismo color

    def test_se_leen_y_se_distinguen(self):
        mal = ["%s · %s (de %s): %.1f, y pide %s" % (n, q, luz, v, tope) for n, d in mundos().items() for q, luz, v, tope in medidas(d) if v < tope]
        self.assertEqual(mal, [])

    def test_la_medida_mide(self):
        self.assertAlmostEqual(contraste(0x000000, 0xffffff), 21, places=1)
        self.assertGreater(distancia(0xd03a2a, 0x3a8a2a), 20)
        self.assertLess(distancia(0xb5651d, 0x7a7a1d, "sin verde"), distancia(0xb5651d, 0x7a7a1d))


if __name__ == "__main__":
    if "--tabla" in sys.argv:
        for n, d in mundos().items():
            peor = sorted(medidas(d), key=lambda m: m[2] / m[3])[:4]
            print("%-10s" % n, " · ".join("%s (%s) %.1f/%s" % (q, luz, v, t) for q, luz, v, t in peor))
    else:
        unittest.main(verbosity=0)
