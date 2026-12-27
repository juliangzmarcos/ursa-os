# -*- coding: utf-8 -*-
"""
buscador.py — buscar en todas las notas de ~/dev y abrir una. Solo texto (.md y .txt), y nunca lo privado.
"""
import os
import re
import subprocess
import threading
import time

import config
import entrada
import nucleo

EXCLUIR = {".git", ".venv", "node_modules", "__pycache__", "material", "fotos", "cache", "audios",
           "transcripciones", "procesado", "backups", "copias"}
# De un simulacro no se enseña ni una pregunta antes de hacerlo (26 dic): aquí tampoco
SIN_VER = re.compile(r"simulacro|banco-de-preguntas")
# Lo privado, por su ruta (20 dic): las áreas privadas y las discretas de ursaos.json. Y cualquier carpeta con un
# fichero `.privado` dentro, sin tocar nada más.
PRIVADAS = config.privadas() + config.discretas()
_indice = {"hora": 0, "lineas": []}
_cerrojo_indice = threading.Lock()


def es_privada(rel):
    """¿Está `rel` (relativa a ~/dev) en una carpeta privada? Por la lista o por un `.privado` en ella o más arriba."""
    rel = os.path.normpath(rel).replace(os.sep, "/")
    if any(rel == p or rel.startswith(p + "/") for p in PRIVADAS):
        return True
    partes = rel.split("/")
    return any(os.path.exists(os.path.join(nucleo.DEV, *partes[:i], ".privado")) for i in range(1, len(partes) + 1))


def se_mira(base, carpeta):
    """¿Se busca dentro de `carpeta`, que está en `base`? Ni lo privado, ni lo que no son notas, ni copias viejas, ni simulacros."""
    if carpeta.startswith(".") and carpeta != ".claude":
        return False
    rel = os.path.normpath(os.path.join(base, carpeta))
    return carpeta not in EXCLUIR and not SIN_VER.search(carpeta) and not es_privada(rel) and not os.path.exists(os.path.join(nucleo.DEV, rel, ".privado"))


def tipo_de(rel):
    r = rel.lower()
    if "/apuntes/" in r and r.endswith("vocabulario.md"):
        return "Vocabulario"
    if "/apuntes/" in r:
        return "Apuntes"
    if r.endswith("recordatorios.md"):
        return "Plazo"
    if r.endswith("historial.md"):
        return "Historial"
    if r.endswith("readme.md"):
        return "README"
    if "proyectos-ideas" in r:
        return "Idea"
    if r.endswith("tareas.md") or r.endswith("captura.md"):
        return "Tarea"
    if r.endswith("claude.md") or r.endswith("skill.md"):
        return "Sistema"
    if "/diario/" in r:
        return "Diario"
    return "Nota"


def indexar():
    lineas = []
    for raiz, carpetas, ficheros in os.walk(nucleo.DEV):
        if ".privado" in ficheros:          # una carpeta privada: ni ella ni lo de dentro
            carpetas[:] = []
            continue
        base = os.path.relpath(raiz, nucleo.DEV)
        carpetas[:] = [c for c in carpetas if se_mira(base, c)]
        for f in ficheros:
            if not f.endswith((".md", ".txt")) or SIN_VER.search(f):
                continue
            ruta = os.path.join(raiz, f)
            rel = os.path.relpath(ruta, nucleo.DEV)
            tipo = tipo_de(rel)
            for n, l in enumerate(nucleo.leer(ruta).splitlines(), 1):
                t = l.strip()
                if len(t) < 3 or set(t) <= set("|-: #"):
                    continue
                limpio = nucleo.sin_markdown(t.lstrip("#>|- ").replace(" | ", " · ").strip("| "))
                if limpio:
                    lineas.append((nucleo.normal(limpio + " " + f), limpio[:180], rel, n, tipo, t.startswith("#")))
    _indice["lineas"], _indice["hora"] = lineas, time.time()


def buscar(q):
    with _cerrojo_indice:                 # dos búsquedas a la vez no recorren ~/dev dos veces
        if time.time() - _indice["hora"] > 600:
            indexar()
    palabras = [p for p in nucleo.normal(q).split() if p]
    if not palabras:
        return []
    res = []
    for norm, texto, rel, n, tipo, titulo in _indice["lineas"]:
        if all(p in norm for p in palabras):
            puntos = (3 if titulo else 0) + (2 if all(p in nucleo.normal(rel) for p in palabras) else 0) \
                + (1 if tipo in ("Apuntes", "Plazo", "README") else 0) - len(texto) / 400.0
            res.append((puntos, {"tipo": tipo, "texto": texto, "ruta": rel, "linea": n}))
    res.sort(key=lambda x: -x[0])
    vistos, out = set(), []
    for _, r in res:
        k = (r["ruta"], r["texto"])
        if k not in vistos:
            vistos.add(k)
            out.append(r)
        if len(out) >= 12:
            break
    return out


# Lo que se puede abrir desde el panel (20 dic): lo mismo que da el buscador, texto. Antes valía cualquier fichero de
# ~/dev, y `open` EJECUTA algunos (un .command de panel/cache/lanzadores, o algo subido por la carpetita de entrada).
ABRIBLES = (".md", ".txt")


def abrir_fichero(rel):
    ruta = os.path.realpath(os.path.join(nucleo.DEV, rel or ""))
    if not ruta.startswith(os.path.realpath(nucleo.DEV) + os.sep) or not os.path.isfile(ruta):
        return False, "fuera de ~/dev o no existe"
    rel_real = os.path.relpath(ruta, os.path.realpath(nucleo.DEV))
    if not ruta.lower().endswith(ABRIBLES) or es_privada(rel_real) or ruta.startswith(os.path.realpath(entrada.ENTRADA) + os.sep) \
            or ruta.startswith(os.path.realpath(nucleo.CACHE) + os.sep):
        return False, "desde el panel solo se abren notas de texto (.md, .txt)"
    if os.environ.get("URSA_NO_LANZAR"):
        return True, ruta
    r = subprocess.run(["open", ruta], capture_output=True, text=True)
    return r.returncode == 0, r.stderr.strip() or rel
