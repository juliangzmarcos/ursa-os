#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
test_nombres.py — que ningún trozo de código use un nombre que no existe (25 dic 2026).

En Python, un nombre mal escrito no falla hasta que se pasa por esa línea: quizá un domingo a las ocho, con nadie delante. Esto lo mira todo
de golpe, sin ejecutar nada, y hace cómodo mover código de un fichero a otro:
  · todo nombre que se usa está definido en su fichero, o es de Python;
  · todo lo que se importa se usa (si se importa por otra cosa, se dice con # noqa: F401 y el porqué);
  · si se escribe modulo.cosa, y el módulo es de aquí, esa cosa existe.
"""
import ast
import builtins
import glob
import os
import re
import symtable
import sys
import unittest

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETAS = ("panel", "automaticas", "instalar", "publicar", "pruebas", "app", "app/iphone", "mapas")
DE_PYTHON = set(dir(builtins)) | {"__file__", "__doc__", "__name__"}
COMPRENSION = {ast.ListComp: "listcomp", ast.SetComp: "setcomp", ast.GeneratorExp: "genexpr", ast.DictComp: "dictcomp"}


def los_usos(fuente):
    """[(línea, nombre, se está leyendo)] de los nombres que se buscan en el módulo, y no en la función donde salen."""
    vistos, sale = set(), []

    def del_modulo(nombre, pila):
        for t in reversed(pila[1:]):
            try:
                s = t.lookup(nombre)
            except KeyError:
                continue
            if s.is_global():
                return True
            if s.is_local() or s.is_parameter() or s.is_free():
                return False
        return True

    def anda(n, pila):
        if isinstance(n, ast.Name):
            if del_modulo(n.id, pila):
                sale.append((n.lineno, n.id, isinstance(n.ctx, ast.Load)))
            return

        def entra(nombre, dentro, fuera):
            for x in fuera:
                anda(x, pila)
            t = next((h for h in pila[-1].get_children() if h.get_name() == nombre and h.get_lineno() == n.lineno and h.get_id() not in vistos), None)
            if t is not None:
                vistos.add(t.get_id())
            for x in dentro:
                anda(x, pila + ([t] if t else []))

        if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef)):
            entra(n.name, n.body, n.decorator_list + n.args.defaults + [d for d in n.args.kw_defaults if d])
        elif isinstance(n, ast.ClassDef):
            entra(n.name, n.body, n.bases + n.decorator_list)
        elif isinstance(n, ast.Lambda):
            entra("lambda", [n.body], n.args.defaults + [d for d in n.args.kw_defaults if d])
        elif type(n) in COMPRENSION:
            g, valor = n.generators, [n.key, n.value] if isinstance(n, ast.DictComp) else [n.elt]
            entra(COMPRENSION[type(n)], valor + [x for k in g for x in [k.target] + k.ifs] + [k.iter for k in g[1:]], [g[0].iter])
        else:
            for x in ast.iter_child_nodes(n):
                anda(x, pila)

    anda(ast.parse(fuente), [symtable.symtable(fuente, "x", "exec")])
    return sale


def lo_que_tiene(arbol):
    """Los nombres de un módulo: lo que define, lo que importa y lo que pone una función con `global`."""
    r = set()
    for n in ast.walk(arbol):
        if isinstance(n, ast.Global):
            r.update(n.names)
    pendientes = list(arbol.body)
    while pendientes:
        n = pendientes.pop()
        if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            r.add(n.name)
        elif isinstance(n, (ast.Import, ast.ImportFrom)):
            r.update((a.asname or a.name).split(".")[0] for a in n.names)
        else:
            r.update(x.id for x in ast.walk(n) if isinstance(x, ast.Name) and isinstance(x.ctx, ast.Store))
            if isinstance(n, ast.ExceptHandler) and n.name:
                r.add(n.name)
            pendientes += [x for x in ast.iter_child_nodes(n) if isinstance(x, (ast.stmt, ast.ExceptHandler))]
    return r


def modulos():
    r = {}
    for c in CARPETAS:
        for f in sorted(glob.glob(os.path.join(URSA, c, "*.py"))):
            with open(f, encoding="utf-8") as h:
                fuente = h.read()
            r[os.path.relpath(f, URSA)] = (fuente, ast.parse(fuente))
    return r


class Nombres(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.todos = modulos()
        cls.tienen = {}
        for f, (_, a) in cls.todos.items():
            cls.tienen.setdefault(os.path.basename(f)[:-3], set()).update(lo_que_tiene(a))
        cls.usos = {f: los_usos(fuente) for f, (fuente, _) in cls.todos.items()}

    def test_existen(self):
        mal = []
        for f, (_, arbol) in self.todos.items():
            hay = lo_que_tiene(arbol) | DE_PYTHON
            mal += ["%s:%d usa «%s», que no existe" % (f, l, n) for l, n, lee in self.usos[f] if lee and n not in hay]
        self.assertEqual(mal, [])

    def test_lo_que_se_importa_se_usa(self):
        mal, prestados = [], {}
        for _, arbol in self.todos.values():          # lo que otro fichero toma prestado («from test_conversacion import bot») también cuenta
            for n in ast.walk(arbol):
                if isinstance(n, ast.ImportFrom):
                    prestados.setdefault(n.module, set()).update(a.name for a in n.names)
        for f, (fuente, arbol) in self.todos.items():
            usados, lineas = {n for _, n, _ in self.usos[f]} | prestados.get(os.path.basename(f)[:-3], set()), fuente.split("\n")
            for n in arbol.body:
                if isinstance(n, (ast.Import, ast.ImportFrom)) and "F401" not in lineas[n.lineno - 1]:
                    mal += ["%s:%d importa «%s» y no lo usa" % (f, n.lineno, a.asname or a.name) for a in n.names if (a.asname or a.name).split(".")[0] not in usados]
        self.assertEqual(mal, [])

    def test_lo_de_otro_fichero_existe(self):
        mal = []
        for f, (_, arbol) in self.todos.items():
            mios = {a.asname or a.name: a.name for n in ast.walk(arbol) if isinstance(n, ast.Import) for a in n.names if a.name in self.tienen}
            pisados = {x.id for x in ast.walk(arbol) if isinstance(x, ast.Name) and isinstance(x.ctx, ast.Store)} | {a.arg for a in ast.walk(arbol) if isinstance(a, ast.arg)}
            for n in ast.walk(arbol):
                if isinstance(n, ast.Attribute) and isinstance(n.value, ast.Name) and n.value.id in mios and n.value.id not in pisados:
                    if isinstance(n.ctx, ast.Load) and n.attr not in self.tienen[mios[n.value.id]] and not n.attr.startswith("__"):
                        mal.append("%s:%d pide %s.%s, que no existe" % (f, n.lineno, n.value.id, n.attr))
                if isinstance(n, ast.ImportFrom) and n.module in self.tienen:
                    mal += ["%s:%d toma «%s» de %s, que no lo tiene" % (f, n.lineno, a.name, n.module) for a in n.names if a.name not in self.tienen[n.module]]
        self.assertEqual(mal, [])

    def test_la_propia_prueba_pilla_los_fallos(self):
        fuente = "import os\ndef f(a):\n    b = [x for x in a]\n    return b, zeta, (lambda q: q + omega)(1)\n"
        faltan = [n for _, n, lee in los_usos(fuente) if lee and n not in lo_que_tiene(ast.parse(fuente)) | DE_PYTHON]
        self.assertEqual(faltan, ["zeta", "omega"])


class LaApp(unittest.TestCase):
    def test_lo_que_se_mueve_descansa(self):
        """Una animación suelta gasta un procesador entero con la ventana tapada: todas, en EnMarcha (app/fuentes/piezas/en-marcha.swift)."""
        mal = []
        for f in glob.glob(os.path.join(URSA, "app", "fuentes", "**", "*.swift"), recursive=True):
            if os.path.basename(f) != "en-marcha.swift":
                with open(f, encoding="utf-8") as h:
                    mal += ["%s:%d" % (os.path.relpath(f, URSA), i) for i, l in enumerate(h, 1) if any(x in l for x in ("TimelineView(", "repeatForever", "phaseAnimator("))]
        self.assertEqual(mal, [])

    def test_se_hace_sin_xcode(self):
        """Estas macros solo vienen con Xcode entero: con las herramientas básicas de Apple, la app no se podría construir."""
        mal = []
        for f in glob.glob(os.path.join(URSA, "app", "**", "*.swift"), recursive=True):
            with open(f, encoding="utf-8") as h:
                mal += ["%s:%d" % (os.path.relpath(f, URSA), i) for i, l in enumerate(h, 1) if any(x in l.split("//")[0] for x in ("@Entry", "#Preview", "@Previewable"))]
        self.assertEqual(mal, [])

    def test_cada_emoji_tiene_su_simbolo(self):
        """En la app no se ven emojis sueltos, salvo los que ponga cada uno: el que se escriba en el código, a la lista de mundos/dibujo.swift.
        Los del edificio no cuentan, que son parte del dibujo (el café, las galletas…)."""
        emoji = re.compile("[\U0001F300-\U0001FAFF\u2600-\u2604\u2606-\u26FF\u2705\u2708-\u270F\u2728\u231A-\u231B\u23F0-\u23F3]")
        with open(os.path.join(URSA, "app", "fuentes", "mundos", "dibujo.swift"), encoding="utf-8") as h:
            hay = set(re.findall(r'"([^"a-zA-Z.]+)":\s*"[a-z0-9.]+"', h.read()))
        self.assertGreater(len(hay), 100)
        mal = []
        for f in glob.glob(os.path.join(URSA, "app", "fuentes", "**", "*.swift"), recursive=True):
            corto = os.path.relpath(f, os.path.join(URSA, "app", "fuentes"))
            if corto.startswith(("edificio", "pruebas")):
                continue
            with open(f, encoding="utf-8") as h:
                for i, l in enumerate(h, 1):
                    if not l.strip().startswith("//"):
                        mal += ["%s:%d %s" % (corto, i, s) for s in re.findall(r'"((?:[^"\\]|\\.)*)"', l)
                                if emoji.match(s) and not any(s.replace("\ufe0f", "").startswith(e) for e in hay)]
        self.assertEqual(mal, [])


if __name__ == "__main__":
    unittest.main(verbosity=1 if "-v" in sys.argv else 0)
