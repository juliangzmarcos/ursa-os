# -*- coding: utf-8 -*-
"""
parte.py — lo que has hecho hoy, ayer o esta semana, en un texto para mandar (25 dic 2026). Cero tokens: sale de git, de tus listas y de
la hora de tus mensajes a Claude (nunca de lo que dicen).

Es para enseñárselo a otros (el grupo de prácticas, un jefe, el tutor), así que lo privado no sale ni contado: ni las áreas privadas y
discretas de ursaos.json, ni una tarea que suene a médicos o a dinero.
"""
import json
import os
import re
from concurrent.futures import ThreadPoolExecutor
from datetime import timedelta

import buscador
import config
import nucleo
import sesiones
import vida

CUANDO = ("hoy", "ayer", "semana")
CABEN = {"hoy": 6, "ayer": 6, "semana": 4}        # cambios que se cuentan de cada proyecto; del resto, cuántos son
ESTUDIO = os.path.join(os.environ.get("URSA_ESTADO", os.path.join(config.URSA, "estado")), "estudio-app.json")


def dias(cuando, t):
    """(primer día, último día). El día acaba a las 5 de la madrugada, como en el resto del panel."""
    hoy = sesiones.hoy_suyo(t)
    if cuando == "ayer":
        return hoy - timedelta(days=1), hoy - timedelta(days=1)
    return (hoy - timedelta(days=hoy.weekday()), hoy) if cuando == "semana" else (hoy, hoy)


def titulo(desde, hasta):
    largo = lambda d: "%d de %s" % (d.day, nucleo.MESES_LARGOS[d.month - 1])
    if desde == hasta:
        return ("%s %s" % (nucleo.DIAS_LARGOS[desde.weekday()], largo(desde))).capitalize()
    return "Semana del %s al %s" % (str(desde.day) if desde.month == hasta.month else largo(desde), largo(hasta))


def suyos(ruta, desde, hasta):
    """Los cambios que ha guardado él en ese proyecto, en cualquier rama, el último primero. En uno compartido, los de los demás no son suyos."""
    en = ["git", "-C", os.path.join(nucleo.DEV, ruta)]
    quien = (nucleo.ejecutar(en + ["config", "user.email"], timeout=5) or "").strip()
    corte = " %02d:00" % sesiones.CORTE
    sale = nucleo.ejecutar(en + ["log", "--branches", "--no-merges", "--format=%s", "--since=" + desde.isoformat() + corte,
                                 "--until=" + (hasta + timedelta(days=1)).isoformat() + corte]
                           + (["--fixed-strings", "--author=" + quien] if quien else []), timeout=15)
    return [nucleo.recorta(x.strip(), 110) for x in (sale or "").splitlines() if x.strip()]


def en_papel(desde, hasta):
    """Los minutos del reloj de la app, que Claude no ve."""
    try:
        with open(ESTUDIO, encoding="utf-8") as f:
            return sum(int(x["minutos"]) for x in json.load(f) if desde.isoformat() <= x["dia"] <= hasta.isoformat())
    except (OSError, ValueError, TypeError, KeyError):
        return 0


def minutos(desde, hasta, idx=None):
    """{área: minutos con su Claude}, sin las que no se enseñan. El índice guarda ocho días: llega para una semana."""
    idx, por = idx or sesiones.actualizar(), {}
    for n in range((hasta - desde).days + 1):
        for x in sesiones.actividad(desde + timedelta(days=n), idx)["areas"]:
            if x["area"] not in sesiones.NOMBRES:
                por[x["area"]] = por.get(x["area"], 0) + x["minutos"]
    return por


def de(cuando, t, repos, idx=None):
    """{cuando, titulo, proyectos: [{nombre, ruta, n, minutos, que}], estudio, hecho, texto}. `repos`: los de vida.proyectos()."""
    if cuando not in CUANDO:
        return {"error": "no sé de cuándo"}
    desde, hasta = dias(cuando, t)
    por, estudios = minutos(desde, hasta, idx), config.area_de_estudios()
    visibles = [r for r in repos if not buscador.es_privada(r["ruta"])]
    with ThreadPoolExecutor(6) as ex:
        cambios = list(ex.map(lambda r: suyos(r["ruta"], desde, hasta), visibles))
    proyectos = []
    for r, que in zip(visibles, cambios):
        if que:
            area = sesiones.area_de(os.path.join(nucleo.DEV, r["ruta"]))[0]
            proyectos.append({"nombre": r["nombre"], "ruta": r["ruta"], "n": len(que), "minutos": 0 if area == estudios else por.pop(area, 0),
                              "que": list(dict.fromkeys(que))[:CABEN[cuando]]})
    proyectos.sort(key=lambda x: (-x["n"], x["nombre"]))
    d = {"cuando": cuando, "titulo": titulo(desde, hasta), "proyectos": proyectos, "estudio": por.get(estudios, 0) + en_papel(desde, hasta),
         "hecho": [x["titulo"] for x in vida.hechas(desde, hasta) if not nucleo.solo_suyo(x["titulo"])]}
    return dict(d, texto=texto(d))


def texto(d):
    """Para pegarlo donde sea: sin negritas ni tablas, que en un chat se ven los asteriscos."""
    L = [d["titulo"], ""]
    for p in d["proyectos"]:
        L.append("%s: %s%s" % (p["nombre"], nucleo.cuantos(p["n"], "cambio"), ", " + sesiones.duracion(p["minutos"]) if p["minutos"] else ""))
        L += ["- " + re.sub(r"\s*\(#\d+\)$", "", x) for x in p["que"]]
        if p["n"] > len(p["que"]):
            L.append("- y %d más" % (p["n"] - len(p["que"])))
        L.append("")
    if d["estudio"]:
        L.append("Estudio: " + sesiones.duracion(d["estudio"]))
    if d["hecho"]:
        L.append("Terminado: " + "; ".join(d["hecho"]))
    if len(L) == 2:
        L.append("Nada apuntado.")
    return "\n".join(L).strip()
