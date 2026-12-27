# -*- coding: utf-8 -*-
"""
constelacion.py — lo que Claude sabe de ti, dibujado como estrellas (25 dic 2026), como el grafo de Obsidian.

Cada carpeta es una constelación. Sus estrellas son lo que Claude recuerda (la memoria automática de esa carpeta, y `memoria/` de la raíz) y lo que
sabe hacer (sus skills); los hilos, las veces que una nombra a otra. Solo lee, y solo lo enseña en este Mac. Las carpetas privadas y las discretas
(dinero, salud) no se miran: ni salen ni se cuentan.
"""
import os
import re
from datetime import datetime

import buscador
import config
import nucleo

PROYECTOS = os.path.expanduser("~/.claude/projects")         # donde guarda Claude Code la memoria de cada carpeta
GENERAL = "memory"                                           # y la que vale para todas, en la raíz (si la hay)
CABEN, GRUPOS = 40, 12


def _apodo(ruta):
    """Cómo llama Claude Code a esa carpeta: la ruta, con un guion por cada signo."""
    return re.sub(r"[^A-Za-z0-9]", "-", ruta)


def _sin_comillas(s):
    """Un valor de la cabecera, sin las comillas que lo envuelven y con las de dentro como se leen."""
    if len(s) > 1 and s[0] == s[-1] and s[0] in "\"'":
        return s[1:-1].replace('\\"', '"') if s[0] == '"' else s[1:-1].replace("''", "'")
    return s


def _cabecera(texto):
    """({name, description…}, el resto). La cabecera de una memoria o de una skill, entre dos «---»."""
    m = re.match(r"---\n(.*?)\n---\n?", texto, re.S)
    if not m:
        return {}, texto
    d, clave = {}, None
    for l in m.group(1).split("\n"):
        k = re.match(r"([A-Za-z_-]+):\s*(.*)$", l)
        if k:
            clave = k.group(1)
            d[clave] = "" if k.group(2) in (">", "|", ">-", "|-") else _sin_comillas(k.group(2).strip())
        elif clave and l.startswith("  ") and not re.match(r"\s+[A-Za-z_]+:\s", l):
            d[clave] = (d[clave] + " " + l.strip()).strip()
    return d, texto[m.end():]


def _primer_parrafo(texto):
    for p in re.split(r"\n\s*\n", texto):
        p = p.strip()
        if p and not re.match(r"[#|`<]|---", p):
            return p
    return ""


def _titulo(nombre, cuerpo):
    m = re.search(r"^# (.+)$", cuerpo, re.M)
    t = nucleo.sin_markdown(m.group(1)) if m and len(m.group(1)) < 60 else nombre.replace("-", " ").replace("_", " ")
    return t[:1].upper() + t[1:]


def _estrella(ruta, tipo, nombre):
    texto = nucleo.leer(ruta)
    if not texto.strip():
        return None
    cab, cuerpo = _cabecera(texto)
    temas = [re.sub(r"\s*\(.*?\)\s*$", "", nucleo.sin_markdown(t)).strip(" .:") for t in re.findall(r"^##\s+(.+)$", cuerpo, re.M)]
    que = nucleo.sin_markdown(cab.get("description") or ("About " + " · ".join(temas[:9]) if len(temas) > 1 else _primer_parrafo(cuerpo)))
    return {"id": ruta, "clave": nombre, "nombre": _titulo(nombre, "" if tipo == "hace" else cuerpo), "tipo": tipo, "que": nucleo.recorta(re.sub(r"\s+", " ", que[:1].upper() + que[1:]), 420),
            "palabras": len(cuerpo.split()), "cuando": datetime.fromtimestamp(os.path.getmtime(ruta)).strftime("%Y-%m-%d"), "_texto": cuerpo}


def _ficheros(carpeta):
    try:
        return sorted(f for f in os.listdir(carpeta) if f.endswith(".md") and f not in ("MEMORY.md", "README.md", "README.md") and not f.startswith("."))
    except OSError:
        return []


def _de_carpeta(ruta):
    """Lo que recuerda y lo que sabe hacer Claude al abrirse ahí."""
    m = os.path.join(PROYECTOS, _apodo(ruta), "memory")
    out = [_estrella(os.path.join(m, f), "sabe", f[:-3]) for f in _ficheros(m)]
    s = os.path.join(ruta, ".claude", "skills")
    try:
        out += [_estrella(os.path.join(s, d, "SKILL.md"), "hace", d) for d in sorted(os.listdir(s)) if os.path.isfile(os.path.join(s, d, "SKILL.md"))]
    except OSError:
        pass
    return [x for x in out if x][:CABEN]


def _carpetas():
    """[(nombre, emoji, carpeta)]: sus áreas y, detrás, las demás que tengan memoria. Sin las privadas ni las discretas."""
    fuera = {a["carpeta"] for a in config.AREAS if a["privacidad"] != "normal"}
    si = lambda c: not buscador.es_privada(c) and not any(c == f or c.startswith(f + "/") for f in fuera)      # noqa: E731
    out = [(a["letrero"], a["emoji"], a["carpeta"]) for a in config.AREAS if si(a["carpeta"])]
    vistas = {c for _, _, c in out}
    for uno in sorted(os.listdir(nucleo.DEV)) if os.path.isdir(nucleo.DEV) else []:
        d = os.path.join(nucleo.DEV, uno)
        if uno.startswith(".") or not os.path.isdir(d):
            continue
        for c in [uno] + [uno + "/" + x for x in sorted(os.listdir(d)) if not x.startswith(".") and os.path.isdir(os.path.join(d, x))]:
            if c not in vistas and si(c) and _ficheros(os.path.join(PROYECTOS, _apodo(os.path.join(nucleo.DEV, c)), "memory")):
                out.append((c.split("/")[-1].replace("-", " ").capitalize(), config.C["emojis"].get(c.split("/")[-1], "📁"), c))
    return out


def _hilos(estrellas):
    """Quién nombra a quién: «[[otra]]», «(otra.md)» o «memoria/otra.md». Si hay dos con el mismo nombre, la de su constelación."""
    por = {}
    for e in estrellas:
        por.setdefault(e["clave"], []).append(e)
    out = set()
    for e in estrellas:
        for n in set(re.findall(r"\[\[([\w-]+)\]\]|([\w-]+)\.md\b", e["_texto"])):
            suyas = [x for x in por.get(n[0] or n[1], []) if x is not e]
            otra = next((x for x in suyas if x["grupo"] == e["grupo"]), suyas[0] if suyas else None)
            if otra:
                out.add(tuple(sorted((e["id"], otra["id"]))))
    return sorted(out)


def mira():
    g = [{"nombre": "Everything", "emoji": "✨", "carpeta": "", "estrellas": [x for x in (
        _estrella(os.path.join(nucleo.DEV, GENERAL, f), "sabe", f[:-3]) for f in _ficheros(os.path.join(nucleo.DEV, GENERAL))) if x] + _de_carpeta(nucleo.DEV)}]
    g += [{"nombre": n, "emoji": e, "carpeta": c, "estrellas": _de_carpeta(os.path.join(nucleo.DEV, c))} for n, e, c in _carpetas()]
    g = [x for x in g if x["estrellas"]]
    g = g[:1] + sorted(g[1:], key=lambda x: -len(x["estrellas"]))[:GRUPOS - 1]
    todas = []
    for i, x in enumerate(g):
        for e in x["estrellas"]:
            e["grupo"] = i
            todas.append(e)
    hilos = _hilos(todas)
    for e in todas:
        del e["_texto"]
    return {"grupos": g, "hilos": [list(h) for h in hilos]}
