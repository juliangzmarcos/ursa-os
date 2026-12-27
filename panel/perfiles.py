# -*- coding: utf-8 -*-
"""
perfiles.py — para qué quiere alguien UrsaOS (25 dic 2026): estudiar, programar… Aquí solo se lee; quien pone las cosas es instalar/poner.py.

Cada perfil es una carpeta de instalar/perfiles/ con sus datos (perfil.json) y sus skills. PARA AÑADIR UNO: copia una de las que hay y cámbiala; sale
sola en el instalador, en la app y en la prueba que las repasa todas (pruebas/test_perfiles.py). Qué lleva perfil.json:

  nombre, emoji, frase     cómo se le presenta a quien instala
  areas                    qué carpetas de areas.json se proponen con él (las del de todo el mundo, a quien no elige ninguno)
  skills                   {nombre: para qué}, en el orden en que se enseñan. Cada una es una carpeta de skills/ con su SKILL.md
  skills_en                dónde van: "estudios", "organizador" o "siempre" (~/.claude/skills: valen en cualquier carpeta y en proyectos con su propio git)
  ficheros                 {ruta dentro de esa carpeta: [de qué fichero de skills/, para qué]}
  empezar                  los primeros pasos que enseña la app: {titulo, detalle, en (organizador, estudios o proyectos), dile}
  siempre                  true si va con todo el mundo, sin preguntar
"""
import json
import os

CARPETA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "instalar", "perfiles")
SITIOS = ("estudios", "organizador", "siempre")


def _json(ruta, si_no):
    try:
        with open(ruta, encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, type(si_no)) else si_no
    except (OSError, ValueError):
        return si_no


def todos():
    """{id: perfil}. El de todo el mundo, el primero; los demás, por su nombre."""
    try:
        ids = sorted(d for d in os.listdir(CARPETA) if os.path.isfile(os.path.join(CARPETA, d, "perfil.json")))
    except OSError:
        return {}
    por = {i: _json(os.path.join(CARPETA, i, "perfil.json"), {}) for i in ids}
    return {i: por[i] for i in sorted((i for i in ids if por[i].get("nombre")), key=lambda i: (not por[i].get("siempre"), por[i]["nombre"]))}


def de(ids):
    """[(id, perfil)] de los elegidos y, detrás, el de todo el mundo."""
    t = todos()
    return [(i, p) for i, p in t.items() if i in ids and not p.get("siempre")] + [(i, p) for i, p in t.items() if p.get("siempre")]


def skills(i):
    """[{nombre, titulo, para}] de un perfil. El título, con sus tildes, es el de la primera línea de la skill."""
    out = []
    for n, para in (todos().get(i, {}).get("skills") or {}).items():
        try:
            with open(os.path.join(CARPETA, i, "skills", n, "SKILL.md"), encoding="utf-8") as f:
                titulo = next((x[2:].strip() for x in f if x.startswith("# ")), n)
        except OSError:
            titulo = n
        out.append({"nombre": n, "titulo": titulo, "para": para})
    return out


def areas():
    """Las carpetas que se proponen a quien empieza de cero: [{carpeta, letrero, emoji, para, sala, privacidad, palabras}]."""
    return [dict({"privacidad": "normal"}, **a) for a in _json(os.path.join(CARPETA, "areas.json"), []) if isinstance(a, dict) and a.get("carpeta")]


def empezar(ids, donde):
    """Los primeros pasos, con su carpeta. `donde`: {sitio: carpeta}; lo de una carpeta que no tiene, no sale."""
    return [{"titulo": x["titulo"], "detalle": x.get("detalle", ""), "carpeta": donde[x["en"]], "dile": x.get("dile", "")}
            for _, p in de(ids) for x in p.get("empezar") or [] if donde.get(x.get("en"))]
