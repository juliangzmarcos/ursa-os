# -*- coding: utf-8 -*-
"""cuatri.py — tu cuatri: lo que lleva hecho desde la primera clase (24 dic 2026).

Cuenta los ratos con el Claude de la uni, día a día, con las mismas reglas que «actividad» (sesiones.py). Solo hacia atrás y en
positivo: nunca lo que falta ni lo que faltó. Lo privado no se cuenta (sesiones.OCULTAS).

La primera vez lee todas las transcripciones (3,8 GB, unos 5 s). Luego guarda los días ya cerrados en cache/cuatri.json y solo
añade los nuevos, que ya están en el índice de actividad.
"""
import glob
import json
import os
import subprocess
import threading
from datetime import date, timedelta


import config
import sesiones

CACHE = os.environ.get("URSA_CUATRI", os.path.join(os.path.dirname(os.path.abspath(__file__)), "cache", "cuatri.json"))
VERSION = 1


def _resumen(mensajes):
    """Los mensajes de un día → [minutos de uni, minutos en total, {hora: minutos de uni}]. None si no hay ninguno."""
    uni = [m for m, area in mensajes.values() if area and area == config.area_de_estudios()]
    if not mensajes:
        return None
    horas = {}
    for a, b in sesiones.tramos(uni):
        while a < b:
            corte = min(b, (a // 60 + 1) * 60)
            h = str(a // 60 % 24)
            horas[h] = horas.get(h, 0) + corte - a
            a = corte
    return [sesiones.ratos(uni), sesiones.ratos([m for m, _ in mensajes.values()]), horas]


def _de_todo(desde):
    """Todos los días desde `desde`, leyendo las transcripciones enteras. Lento: solo la primera vez."""
    idx = {"dias": {}}
    for f in glob.glob(os.path.join(sesiones.PROYECTOS, "*", "*.jsonl")):
        try:
            with open(f, "rb") as fh:
                for linea in fh:
                    if b'"human"' not in linea:
                        continue
                    try:
                        o = json.loads(linea)
                    except ValueError:
                        continue
                    if isinstance(o, dict):
                        sesiones._apuntar(o, idx, desde)
        except OSError:
            continue
    return {d: v["mensajes"] for d, v in idx["dias"].items() if d >= desde}


def _leer():
    try:
        with open(CACHE, encoding="utf-8") as f:
            d = json.load(f)
        if d.get("version") == VERSION and isinstance(d.get("dias"), dict):
            return d
    except (OSError, ValueError, AttributeError):
        pass
    return None


_cerrojo = threading.Lock()


def dias(desde, hoy, idx=None):
    """{día: [uni, total, {hora: min}]} desde la primera clase hasta hoy. Los días cerrados se guardan."""
    idx = idx or sesiones.actualizar()
    g, ayer = _leer(), (hoy - timedelta(days=1)).isoformat()
    # El índice guarda 8 días: con más hueco (o la primera vez) hay que leerlo todo
    if not g or g.get("desde") != desde or g.get("hasta", "") < (hoy - timedelta(days=sesiones.DIAS - 2)).isoformat():
        nuevos, viejos = _de_todo(desde), {}
    else:
        nuevos, viejos = {d: v["mensajes"] for d, v in idx["dias"].items() if d > g["hasta"]}, g["dias"]
    todo = dict(viejos)
    for d, m in nuevos.items():
        r = _resumen(m)
        if r and d < hoy.isoformat():
            todo[d] = r
    if not g or g.get("hasta") != ayer or g.get("desde") != desde:
        try:
            os.makedirs(os.path.dirname(CACHE), exist_ok=True)
            tmp = "%s.%d.tmp" % (CACHE, os.getpid())
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump({"version": VERSION, "desde": desde, "hasta": ayer, "dias": todo}, f, separators=(",", ":"))
            os.replace(tmp, CACHE)
        except OSError:
            pass
    r = _resumen((idx["dias"].get(hoy.isoformat()) or {}).get("mensajes") or {})
    return dict(todo, **({hoy.isoformat(): r} if r else {}))


def racha(ds):
    """Los días seguidos que más, de una lista de fechas AAAA-MM-DD."""
    mejor = n = 0
    antes = None
    for d in sorted(ds):
        x = date.fromisoformat(d)
        n = n + 1 if antes and (x - antes).days == 1 else 1
        mejor, antes = max(mejor, n), x
    return mejor


def proyectos(desde):
    """Los repos de ~/dev/proyectos con cambios desde que empezó el cuatri: [{nombre, guardados}], de más a menos."""
    out = []
    for g in glob.glob(config.en("proyectos", "*", ".git")):
        ruta = os.path.dirname(g)
        try:
            n = int(subprocess.run(["git", "-C", ruta, "rev-list", "--count", "--since=" + desde, "HEAD"], capture_output=True,
                                   text=True, timeout=10).stdout or 0)
        except (OSError, ValueError, subprocess.SubprocessError):
            continue
        if n:
            out.append({"nombre": os.path.basename(ruta), "guardados": n})
    return sorted(out, key=lambda x: (-x["guardados"], x["nombre"]))


def todo(asignaturas, hoy=None, idx=None):
    """Todo lo de la pantalla «Tu cuatri». {} si todavía no ha habido clase."""
    hoy = hoy or sesiones.hoy_suyo()
    fechas = sorted(c["fecha"] for a in asignaturas for c in a.get("clases_detalle") or [] if (c.get("fecha") or "")[:2] == "20")
    if not fechas:
        return {}
    desde = fechas[0]
    with _cerrojo:      # la app puede pedirlo dos veces seguidas, y la primera tarda
        ds = dias(desde, hoy, idx)
    ds = {d: v for d, v in ds.items() if desde <= d <= hoy.isoformat()}
    uni = {d: v[0] for d, v in ds.items() if v[0]}
    horas = [0] * 24
    for v in ds.values():
        for h, n in v[2].items():
            horas[int(h)] += n
    mejor = max(uni, key=lambda d: (uni[d], d)) if uni else None
    suma = lambda k: sum(a.get(k) or 0 for a in asignaturas)
    return {
        "desde": desde, "hasta": hoy.isoformat(), "dias": uni, "min": sum(uni.values()), "horas": horas,
        "mejor": {"dia": mejor, "min": uni[mejor]} if mejor else None, "racha": racha(uni),
        "clases": suma("clases"), "apuntes": suma("con_apuntes"), "palabras": suma("vocabulario"),
        "asignaturas": [{"id": a["carpeta"], "nombre": a["nombre"], "clases": a.get("clases") or 0, "palabras": a.get("vocabulario") or 0} for a in asignaturas],
        "proyectos": proyectos(desde),
    }
