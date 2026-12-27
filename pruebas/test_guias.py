#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
test_guias.py — que las guías no hablen de ficheros que ya no están (25 dic 2026).

Al mover código de sitio, lo primero que se queda viejo es lo que se escribió sobre él. Esto lee las guías y los comentarios de cabecera, y pide
que exista todo lo que nombran con extensión de código («hoy.swift», `panel/rutas.py`, un enlace a otra guía…).
"""
import ast
import glob
import io
import os
import re
import sys
import tokenize
import unittest

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PUBLICO = os.path.join(URSA, "publicar", "publico")
GUIAS = [os.path.join(URSA, f) for f in ("README.md", "GUIA.md", "CLAUDE.md", "CONTRIBUIR.md", "AGENTS.md", "app/README.md")]
EXTENSIONES = r"py|swift|sh|js|command|plist"
# Lo que se nombra sin que esté aquí: lo de otras carpetas, lo que se escribe al usarlo y los ejemplos
DE_FUERA = {"app.js", "settings.js", "curso.py", "estado-asignaturas.py", "estado-clases.sh", "clases.js", "hoy.sh", "tu-prueba.py", "examenes-sin-plan.py", "notas.js", "foto-universidad.sh", "cuenta.py", "info.plist", "ursaos.ejemplo.json"}


def ficheros():
    r = set()
    for d, dirs, fs in os.walk(URSA):
        dirs[:] = [x for x in dirs if x not in (".git", "hecha.noindex", "tandas", "cache", "__pycache__", "estado")]
        r.update(os.path.relpath(os.path.join(d, f), URSA) for f in fs)
    return r


def nombrados(texto, md=True):
    """[(línea, lo que nombra)]: lo que va entre `comillas` en una guía; en un comentario, cualquier palabra con extensión de código."""
    r = []
    for i, l in enumerate(texto.split("\n"), 1):
        trozos = re.findall(r"`([^`]+)`", l) if md else [l]
        for t in trozos:
            r += [(i, m) for m in re.findall(r"(?<![\w./*{,<…-])(?:[\w.-]+/)*[\w-]+\.(?:%s)\b(?![\w/(])" % EXTENSIONES, t)]
        if md:
            r += [(i, m.split("#")[0]) for m in re.findall(r"\]\((?!https?:|mailto:|#|\.\./\.\./)([^)\s]+)\)", l) if m.split("#")[0]]
    return r


def comentarios(f, t):
    """Solo los comentarios, cada uno en su línea. En Python, también lo que explica cada función."""
    r = [""] * (t.count("\n") + 2)
    if f.endswith(".py"):
        for x in tokenize.generate_tokens(io.StringIO(t).readline):
            if x.type == tokenize.COMMENT:
                r[x.start[0] - 1] += x.string
        for n in ast.walk(ast.parse(t)):
            if isinstance(n, (ast.Module, ast.FunctionDef, ast.ClassDef)) and ast.get_docstring(n):
                d = n.body[0]
                for i, l in enumerate(t.split("\n")[d.lineno - 1:d.end_lineno]):
                    r[d.lineno - 1 + i] += l
        return "\n".join(r)
    marca = re.compile(r"(?<![:\w])//.*$") if f.endswith(".swift") else re.compile(r"(?:^|\s)#(?!\{).*$")
    return "\n".join((marca.search(l) or [""])[0] for l in t.split("\n"))


class Guias(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.hay = ficheros()
        cls.nombres = {os.path.basename(f) for f in cls.hay}

    def existe(self, que, desde):
        if os.path.basename(que) in DE_FUERA:
            return True
        if "/" not in que and que in self.nombres:
            return True
        return any(os.path.exists(os.path.join(b, que)) for b in (os.path.dirname(desde), URSA, PUBLICO, os.path.join(URSA, "app"), os.path.join(URSA, "app", "fuentes"),
                                                                 os.path.join(URSA, "app", "fuentes", "paginas"), os.path.join(URSA, "app", "fuentes", "mundos")))

    def test_las_guias(self):
        mal = []
        for g in [g for g in GUIAS if os.path.exists(g)] + glob.glob(os.path.join(PUBLICO, "**", "*.md"), recursive=True):
            with open(g, encoding="utf-8") as f:
                mal += ["%s:%d nombra %s" % (os.path.relpath(g, URSA), i, q) for i, q in nombrados(f.read()) if not self.existe(q, g)]
        self.assertEqual(mal, [])

    def test_los_comentarios(self):
        mal = []
        for f in sorted(self.hay):
            if not re.search(r"^(panel|automaticas|instalar|publicar|app)/.*\.(py|swift|sh)$", f):
                continue
            with open(os.path.join(URSA, f), encoding="utf-8") as h:
                t = h.read()
            mal += ["%s:%d nombra %s" % (f, i, q) for i, q in nombrados(comentarios(f, t), md=False) if not self.existe(q, os.path.join(URSA, f))]
        self.assertEqual(mal, [])


if __name__ == "__main__":
    unittest.main(verbosity=1 if "-v" in sys.argv else 0)
