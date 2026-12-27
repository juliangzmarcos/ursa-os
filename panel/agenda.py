# -*- coding: utf-8 -*-
"""
agenda.py — lo que tiene fecha: el Calendario de Apple, los plazos de RECORDATORIOS.md, y los exámenes. Solo lee.
"""
import json
import os
import re
from datetime import timedelta

import config
import nucleo

TIPO_CALENDARIO = config.C["calendarios"]
FESTIVOS = re.compile(r"festivos|holidays", re.I)       # el que pone Apple


def tipo_calendario(nombre):
    return TIPO_CALENDARIO.get(nombre) or ("festivo" if FESTIVOS.search(nombre) else "personal")


DEPORTE = tuple(config.sin_tildes(x) for x in config.C["deporte"])
ESTUDIO = re.compile(r"estudi|repas|bloque|simulacro|vispera|segunda vuelta|\bpasos? \d|📚")     # 📚 y «paso 3»: los planes de los finales (23 dic)


def slug_clase(titulo):
    s = re.sub(r"\s*\(.*\)\s*$", "", titulo)
    return re.sub(r"[^a-z0-9]+", "-", nucleo.normal(s)).strip("-")


def calendario(desde, hasta):
    js = os.path.join(nucleo.PANEL, "lectores", "calendario.js")
    out = nucleo.ejecutar(["osascript", "-l", "JavaScript", js, desde.isoformat(), hasta.isoformat()], timeout=30)
    try:
        datos = json.loads(out or "")
    except ValueError:
        return {"error": "no se pudo leer el Calendario"}
    if isinstance(datos, dict):
        return datos
    evs = []
    for e in datos:
        tipo = tipo_calendario(e["calendario"])
        n = nucleo.normal(e["titulo"])
        if tipo != "clase" and any(k in n for k in DEPORTE):
            tipo = "deporte"
        elif tipo == "uni" and ESTUDIO.search(n) and not re.match(r"\W*examen\b", n):
            tipo = "estudio"
        ev = dict(e, tipo=tipo)
        if tipo == "clase":
            ev["asignatura"] = slug_clase(e["titulo"])
            ev["titulo_corto"] = re.sub(r"\s*\(teor[ií]a\)\s*$", "", e["titulo"])
        else:
            ev["asignatura"] = nucleo.asignatura_de(e["titulo"])
            ev["titulo_corto"] = e["titulo"]
        evs.append(ev)
    return evs


def semana_de(d):
    """Lunes de la semana que se enseña. En domingo, la que empieza mañana: la de hoy ya pasó."""
    if d.weekday() == 6:
        return d + timedelta(days=1)
    return d - timedelta(days=d.weekday())


# Examen = el título EMPIEZA por la palabra («MID-TERM de…», «TEST 2 de…», «EXAMEN FINAL de…») o lleva 🧪
# (11 oct). Antes bastaba con 📝, pero 📝 también marca entregas: un documento por revisar salía como
# «examen hoy», con su modo examen. Y la palabra en medio no lo hace examen («Óptica — repasar el parcial»).
EXAMEN_AL_EMPEZAR = re.compile(r"^(examen|exam|final exam|mid-?term|partial|parcial|in-class test|class test|test \d|quiz)\b")


# Estas solo si nombran una asignatura: «Control de Física» es un examen y «Control de gastos» no
QUIZA_EXAMEN = re.compile(r"^(control|prueba|test|oral|final|recuperacion)(?: \w+)? (de|del)\b")


def es_examen(emoji, titulo, que):
    t = nucleo.normal(titulo)
    return emoji == "🧪" or bool(EXAMEN_AL_EMPEZAR.match(t)) or bool(QUIZA_EXAMEN.match(t) and nucleo.asignatura_de(titulo))


def es_entrega(emoji, titulo, que):
    """📝 que no es examen: una entrega grande. Va en la cuenta atrás como entrega y no activa el modo examen."""
    return emoji == "📝" and not es_examen(emoji, titulo, que)


def peso_de(texto):
    m = re.search(r"[Vv]ale\s+\*{0,2}([\d,.]+\s*(?:%|puntos?(?:\s+de\s+10)?))", texto)
    return m.group(1).replace("  ", " ") if m else ""


def plazos(hoy):
    texto = nucleo.leer(nucleo.RUTAS["recordatorios"])
    if not texto:
        return {"error": "no encuentro RECORDATORIOS.md"}
    lista, sin_fecha, por_colocar = [], 0, 0
    for f in nucleo.filas_de_tabla(texto, "[ ]"):
        d = nucleo.fecha_iso(f["fecha"])
        if not d:
            sin_fecha += 1
            continue
        emoji, tit = nucleo.titulo_de(f["que"])
        hora = f["hora"] if re.match(r"^\d{1,2}:\d{2}", f["hora"]) else ""
        item = {
            "fecha": d.isoformat(), "hora": hora, "cuando": nucleo.fecha_humana(d, hoy),
            "dias": (d - hoy).days, "emoji": emoji, "titulo": tit,
            "detalle": nucleo.sin_markdown(f["que"])[:420], "donde": nucleo.sin_markdown(f["donde"])[:80],
            "examen": es_examen(emoji, tit, f["que"]), "entrega": es_entrega(emoji, tit, f["que"]),
            "peso": peso_de(f["que"]),
            "asignatura": nucleo.asignatura_de(tit),
            "id": nucleo.huella(f["linea"]), "fichero": "recordatorios",   # para marcarla como hecha (12 oct)
        }
        if d < hoy:
            # Lo que tenía fecha y no se hizo NO se enseña como "vencido": se cuenta como
            # "por colocar" (le agobia ver lo que no ha hecho — memoria de universidad).
            por_colocar += 1
            item["por_colocar"] = True
        lista.append(item)
    lista.sort(key=lambda x: (x["fecha"], x["hora"] or "99"))
    return {"lista": lista, "sin_fecha": sin_fecha, "por_colocar": por_colocar,
            "abiertas": len(nucleo.filas_de_tabla(texto, "[ ]"))}


def examenes(pl, hoy):
    if "lista" not in pl:
        return []
    return [p for p in pl["lista"] if p["examen"] and p["dias"] >= 0]
