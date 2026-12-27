# -*- coding: utf-8 -*-
"""
nuevo.py — lo que vence hoy y ha salido después de ordenar el día (25 dic 2026). Sin Claude: no gasta nada.

La lista de «Hoy, por orden» se hace la noche antes. Si por la mañana aparece un plazo para hoy, o se mueve a hoy un bloque de estudio, ella no lo sabe.
Aquí se apunta cuándo se vio por primera vez cada cosa con fecha; lo que es de después de la lista y vence hoy, se le añade al final. Lo que ya estaba y se dejó
fuera a propósito, no: eso lo decidió quien ordenó.
"""
import json
import os
from datetime import timedelta

import camino
import nucleo
import vida

RUTA = os.path.join(nucleo.ESTADO, "vistas.json")
TOPE = 3


def _clave(x):
    return "%s|%s" % (x["id"] if x["fichero"] == "camino" else nucleo.normal(x["titulo"]), x["fecha"])       # con la fecha: lo que se mueve a hoy, para hoy es nuevo


def _leer():
    try:
        with open(RUTA, encoding="utf-8") as f:
            j = json.load(f)
        return j if isinstance(j, dict) else None
    except (OSError, ValueError):
        return None


def bloques(evs):
    """Los bloques de los finales que están en el calendario: {id, asig, n, titulo, fecha, hora}."""
    out = []
    for e in evs if isinstance(evs, list) else []:
        n = camino.EN_CALENDARIO.search(e.get("titulo", ""))
        if e.get("tipo") == "estudio" and e.get("asignatura") and n:
            out.append({"id": "%s-%s" % (e["asignatura"], n.group(1)), "asig": e["asignatura"], "n": int(n.group(1)), "titulo": nucleo.titulo_de(e.get("titulo_corto") or e["titulo"])[1],
                        "fecha": e["inicio"][:10], "hora": e["inicio"][11:16], "fichero": "camino"})
    return out


def _filas(t, pl, evs):
    return [x for x in (pl.get("lista", []) if isinstance(pl, dict) else []) + vida.tareas(t.date())["lista"] + bloques(evs) if x["fecha"]]


def apunta(t, pl, evs=None):
    """Lo llama solo el panel, cada vez que relee: qué filas hay y desde cuándo. La primera vez, todas son de antes."""
    antes, hoy = _leer(), t.date()
    ahora = {k: v for k, v in (antes or {}).items() if k.rsplit("|", 1)[-1] >= (hoy - timedelta(days=1)).isoformat()}
    for x in _filas(t, pl, evs):
        if x["fecha"] >= hoy.isoformat():
            ahora.setdefault(_clave(x), "" if antes is None else t.strftime("%Y-%m-%d %H:%M:%S"))
    if ahora != antes:
        os.makedirs(os.path.dirname(RUTA), exist_ok=True)
        nucleo.escribir(RUTA, json.dumps(ahora, ensure_ascii=False, indent=0))


def es_bloque(i, b):
    """¿Es esa cosa de la lista este bloque? Por asignatura y número: el título lo escribe cada uno a su manera."""
    n = camino.EN_CALENDARIO.search(i["titulo"])
    return bool(n) and int(n.group(1)) == b["n"] and nucleo.asignatura_de(i["titulo"]) == b["asig"]


def es_esa(x, i):
    if x["fichero"] == "camino":
        return es_bloque(i, x)
    titulo = x["titulo"]
    a, b = nucleo.palabras(titulo), nucleo.palabras(i["titulo"])
    juntas = len(a & b)
    return nucleo.normal(titulo) == nucleo.normal(i["titulo"]) or juntas >= 2 and juntas * 2 >= min(len(a), len(b))


def desde(lista, t, pl, evs, cuando):
    """Las filas de hoy que han salido después de `cuando` (texto AAAA-MM-DD HH:MM:SS) y no están ya en la lista."""
    vistas, hoy = _leer() or {}, t.date().isoformat()
    ids = {(i.get("hecho") or {}).get("id") for i in lista}
    return [x for x in _filas(t, pl, evs) if x["fecha"] == hoy and vistas.get(_clave(x), "") > cuando
            and x["id"] not in ids and not any(es_esa(x, i) for i in lista)][:TOPE]
