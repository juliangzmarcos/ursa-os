#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
simulacros.py — los simulacros que ya están preparados para los finales (25 dic 2026), para hacerlos en la sala de examen de la app
(app/fuentes/paginas/sala.swift). Aquí solo se buscan: cuál es, cuánto dura y dónde está. Cero tokens.

Cuál y cuánto dura lo dice el plan del examen, en su apartado «## Simulacro…»: la primera carpeta enlazada que exista y el primer tiempo
(«3 h y 1 h 30 de corrección» → 3 h). Si no hay enlace, vale la última carpeta «examenes/AAAA-MM-DD-simulacro…» de esa asignatura.

Nunca se lee por dentro ni el enunciado ni las soluciones: solo sus nombres. De LEEME.md salen sobre cuánto es y el reparto del tiempo.

  de(asig, ruta_del_plan, texto, bloques)   → {id, asig, nombre, fecha, hora, min, enunciado, soluciones, sobre, ritmo, apuntes, hecho, bloque} o None
"""
import os
import re

import config
import nucleo

APARTADO = re.compile(r"^##\s+[^\n]*simulacro[^\n]*\n(.*?)(?=^##\s|\Z)", re.I | re.M | re.S)
ENLACE = re.compile(r"\]\((examenes/[^)#\s]+)")
TIEMPO = re.compile(r"\b(\d{1,2})\s*h\b(?:\s*(\d{1,2})\b)?|\b(\d{2,3})\s*min\b")
SOLUCION = re.compile(r"soluc|solution|resuelt|answer|clave", re.I)


def duracion(texto):
    """El primer tiempo que se nombra, en minutos. 0 si no hay."""
    m = TIEMPO.search(texto or "")
    return 0 if not m else int(m.group(3)) if m.group(3) else int(m.group(1)) * 60 + int(m.group(2) or 0)


def _ficheros(carpeta):
    """(enunciado, soluciones) por el nombre. Con un solo PDF, ese es el enunciado."""
    try:
        fs = sorted(f for f in os.listdir(carpeta) if f.lower().endswith((".pdf", ".md")) and f != "LEEME.md" and f != "README.md")
    except OSError:
        return None, None
    fs.sort(key=lambda f: not f.lower().endswith(".pdf"))
    sol = [f for f in fs if SOLUCION.search(f)]
    enun = [f for f in fs if f not in sol]
    dice = [f for f in enun if re.search(r"enunciado|exam", f, re.I)]
    return (dice or enun or [None])[0] if dice or len([f for f in enun if f.lower().endswith(".pdf")]) == 1 or len(enun) == 1 else None, (sol or [None])[0]


def _leeme(carpeta):
    """(sobre cuánto es, [[parte, minutos]]) de su LEEME.md."""
    t = nucleo.leer(os.path.join(carpeta, "LEEME.md")) or ""
    m = re.search(r"\b(\d{1,3}) (?:puntos|preguntas)\b", t)
    r = re.search(r"reparto del tiempo:\W*(.+?)(?:\.\s|\.$|\n\s*\n|\n\d+\.|\Z)", t, re.I | re.S)
    ritmo = [[a.strip(), int(b)] for a, b in re.findall(r"([^·\n]+?)\s+(\d{1,3})(?:\s*min)?\s*(?=·|$)", " ".join(r.group(1).split()))] if r else []
    return int(m.group(1)) if m else 10, ritmo if len(ritmo) > 1 else []


def _carpeta(asig, apartado):
    base = os.path.join(nucleo.CUATRI, asig)
    for e in ENLACE.findall(apartado):
        c = os.path.normpath(os.path.join(base, e if not e.lower().endswith((".md", ".pdf")) else os.path.dirname(e)))
        if c.startswith(base + os.sep) and os.path.isdir(c) and _ficheros(c)[0]:
            return c
    try:
        hay = sorted(d for d in os.listdir(os.path.join(base, "examenes")) if re.match(r"\d{4}-\d\d-\d\d-simulacro.*final", d))
    except OSError:
        return None
    return next((os.path.join(base, "examenes", d) for d in reversed(hay) if _ficheros(os.path.join(base, "examenes", d))[0]), None)


def de(asig, texto, bloques):
    """El simulacro del plan de esa asignatura, o None si no hay ninguno preparado."""
    m = APARTADO.search(texto or "")
    apartado = m.group(1) if m else ""
    carpeta = _carpeta(asig, apartado)
    if not carpeta:
        return None
    b = next((x for x in bloques if "simulacro" in nucleo.normal(x["que"])), None)
    leeme = nucleo.leer(os.path.join(carpeta, "LEEME.md")) or ""
    mins = duracion(apartado) or duracion(leeme) or 120
    enun, sol = _ficheros(carpeta)
    sobre, ritmo = _leeme(carpeta)
    rel = lambda f: os.path.relpath(os.path.join(carpeta, f), config.RAIZ) if f else ""
    return {"id": "simulacro-" + asig, "asig": asig, "nombre": nucleo.ASIGNATURAS.get(asig, asig), "fecha": b["fecha"] if b else "", "hora": b["hora"] if b else "", "min": min(mins, 300),
            "enunciado": rel(enun), "soluciones": rel(sol), "sobre": sobre, "ritmo": ritmo, "apuntes": bool(re.search(r"\bcon (?:los |tus |sus )?apuntes\b", nucleo.normal(apartado))), "hecho": bool(b and b["hecho"]), "bloque": b["id"] if b else ""}
