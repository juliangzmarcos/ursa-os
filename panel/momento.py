# -*- coding: utf-8 -*-
"""
momento.py — qué toca ahora: en qué momento del día estás y «Hoy, por orden».

Quién lo ordena, y manda lo primero que haya:
  1. él: su Cierre del día (hoy.json), o el botón «Reordenar» si lo pulsó después (orden-hoy.json, automaticas/reordenar.py);
  2. Claude, anoche: el borrador que deja la tarea de las 22:30 (borrador-AAAA-MM-DD.json). Es lo de casi todos los días;
  3. y si no hay nada de eso, las reglas de `por_reglas`, sin IA: examen en 3 días o menos, lo que vence en 2, las tareas de hoy, repasar para el
     examen más cercano (14 días), los apuntes atrasados y lo que se quedó sin colocar. Cinco cosas como mucho.
A lo que se ordenó antes se le añade, al final, lo que vence hoy y ha salido después (nuevo.py).
"""
import json
import os
import re
from datetime import datetime

import estudios
import camino
import nucleo
import nuevo
import vida

def hm(s):
    return datetime.strptime(s, "%Y-%m-%d %H:%M")


def modo_del_momento(evs, t):
    """El panel cambia según el calendario, no según un reloj fijo (decidido el 27 sep)."""
    if isinstance(evs, dict):
        return {"modo": "normal"}
    hoy_evs = [e for e in evs if e["inicio"][:10] == t.date().isoformat() and not e["todoElDia"]]
    clases = [e for e in hoy_evs if e["tipo"] == "clase"]
    for e in clases:
        if hm(e["inicio"]) <= t < hm(e["fin"]):
            sig = next((c for c in clases if hm(c["inicio"]) >= hm(e["fin"])), None)
            return {"modo": "clase", "evento": e, "siguiente": sig,
                    "hasta": e["fin"][11:], "vocabulario": estudios.vocabulario(e["asignatura"])[-8:]}
    siguientes = [c for c in clases if hm(c["inicio"]) > t]
    anteriores = [c for c in clases if hm(c["fin"]) <= t]
    if siguientes and anteriores:
        sig = siguientes[0]
        mins = int((hm(sig["inicio"]) - t).total_seconds() // 60)
        return {"modo": "hueco", "siguiente": sig, "minutos": mins}
    if t.hour >= 21 or t.hour < 5:
        return {"modo": "noche"}
    if anteriores and not siguientes:
        return {"modo": "tarde"}
    if siguientes:
        return {"modo": "manana", "siguiente": siguientes[0]}
    # Sin clases hoy (12 oct): que arriba siempre haya algo que le sitúe, con la próxima clase
    festivo = next((e["titulo"] for e in evs if e["tipo"] == "festivo" and e["inicio"][:10] <= t.date().isoformat() <= e["fin"][:10]), None)
    proxima = next((e for e in sorted(evs, key=lambda e: e["inicio"]) if e["tipo"] == "clase" and not e["todoElDia"]
                    and hm(e["inicio"]) > t), None)
    return {"modo": "libre" if t.weekday() >= 5 or festivo else "normal", "festivo": festivo, "proxima": proxima}


def ruta_borrador(hoy):
    return os.path.join(os.path.dirname(nucleo.RUTAS["hoy"]), "borrador-%s.json" % hoy.isoformat())


def _borrador_de(hoy):
    """La lista que dejó la tarea de las 22:30 para hoy, o []."""
    try:
        with open(ruta_borrador(hoy), encoding="utf-8") as f:
            j = json.load(f)
        lista = j.get("lista") if j.get("fecha") == hoy.isoformat() else None
        return [i for i in lista if isinstance(i, dict) and i.get("titulo")][:5] if isinstance(lista, list) else []
    except (OSError, ValueError, AttributeError):
        return []


def _parecidas(titulo, filas):
    """La fila que es esa misma cosa, aunque el borrador la llame un poco distinto; None si no hay una clara."""
    p = nucleo.palabras(titulo)
    cand = sorted(((len(p & nucleo.palabras(nucleo.titulo_de(f["que"])[1])), i) for i, f in enumerate(filas)), key=lambda c: -c[0])
    if not p or not cand or cand[0][0] < 2 or cand[0][0] < len(p) / 2 or (len(cand) > 1 and cand[0][0] == cand[1][0]):
        return None
    return filas[cand[0][1]]


def _con_botones(lista):
    """El borrador, casado con las filas de hoy: con «✓ Hecho» y «Empezar ›», y sin lo que ya está marcado como hecho."""
    abiertas, hechas = [], []
    for k in ("recordatorios", "tareas"):
        for f in nucleo.filas_de_tabla(nucleo.leer(nucleo.RUTAS[k]) or ""):
            (abiertas if f["marca"] == "[ ]" else hechas).append(dict(f, fichero=k))
    out = []
    for i in lista:
        f = _parecidas(i["titulo"], abiertas)
        if not f and _parecidas(i["titulo"], hechas):
            continue
        i = dict(i)
        if f:
            i["hecho"] = {"fichero": f["fichero"], "id": nucleo.huella(f["linea"])}
        if not i.get("accion") and (nucleo.asignatura_de(i["titulo"]) or "claude" in nucleo.normal(i["titulo"])):
            i["accion"] = {"accion": "plazo", "texto": i["titulo"]}
        out.append(i)
    return out


def _guardado(ruta, hoy):
    """(lo que dice, cuándo se escribió), si es de hoy; si no, (None, "")."""
    try:
        with open(ruta, encoding="utf-8") as f:
            j = json.load(f)
        if isinstance(j, dict) and j.get("fecha") == hoy.isoformat():
            return j, _escrito(ruta)
    except (OSError, ValueError):
        pass
    return None, ""


def _escrito(ruta):
    try:
        return datetime.fromtimestamp(os.path.getmtime(ruta)).strftime("%Y-%m-%d %H:%M:%S")
    except OSError:
        return ""


def ruta_reordenado():
    return os.path.join(os.path.dirname(nucleo.RUTAS["hoy"]), "orden-hoy.json")


def _de_su_lista(l, pl, tope):
    """Una lista guardada, casada con las filas de ahora: con su ✓, y sin lo que ya está hecho."""
    filas = {p["titulo"]: p for p in (pl.get("lista", []) if isinstance(pl, dict) else [])}
    return [x for i in (l or [])[:tope] if isinstance(i, dict) and i.get("titulo")
            for x in ([dict(i, hecho={"fichero": "recordatorios", "id": filas[i["titulo"]]["id"]})] if i["titulo"] in filas else _con_botones([i]))]


def _al_dia(d, t, pl, ex, evs, cuando):
    """Lo que se ordenó antes, con lo que ha pasado desde entonces: sin los bloques de estudio que ya tienen su ✓ y con lo nuevo de hoy, al final y dicho."""
    try:
        hechos = [b for b in camino.todo(ex, t.date())["bloques"] if b["hecho"] and b["n"]]
    except (OSError, ValueError, KeyError, TypeError, IndexError):      # un plan a medio escribir no deja sin lista
        hechos = []
    d = dict(d, lista=[i for i in d["lista"] if not any(nuevo.es_bloque(i, b) for b in hechos)])
    ns = [x for x in nuevo.desde(d["lista"], t, pl, evs, cuando) if x["id"] not in {b["id"] for b in hechos}] if cuando else []
    if ns:
        de = {"recordatorios": _de_plazo, "tareas": _de_tarea, "camino": _de_bloque}
        suyos = [dict(de[x["fichero"]](x), etiqueta="New", nuevo=True) for x in ns]
        d = dict(d, lista=d["lista"] + suyos, nuevas=len(suyos))
    return d


def hoy_por_orden(t, pl, examenes_, asigs, clases_, evs=None):
    """{origen, lista, …}. origen: claude (su Cierre del día) · reordenado (con el botón) · borrador (Claude, anoche: 22 dic, sin Cierre del día
    desde el 10 dic, se preparaba cada noche y no lo veía) · automatico (las reglas). `evs`: su calendario, para ver lo que se ha movido a hoy."""
    hoy = t.date()
    j, cuando = _guardado(nucleo.RUTAS["hoy"], hoy)
    r, despues = _guardado(ruta_reordenado(), hoy)
    if r and isinstance(r.get("lista"), list) and despues >= cuando:
        return _al_dia({"origen": "reordenado", "hora": str(r.get("hora", "")), "nota": str(r.get("nota", "")), "lista": _de_su_lista(r["lista"], pl, 11)}, t, pl, examenes_, evs, despues)
    if j and (j.get("lista") or j.get("confirmado")):      # vacía y confirmada: un día sin nada, a propósito
        return _al_dia({"origen": "claude", "confirmado": j.get("confirmado", ""), "lista": _de_su_lista(j.get("lista"), pl, 6)}, t, pl, examenes_, evs, cuando)
    de_anoche = _con_botones(_borrador_de(hoy))
    if de_anoche:
        return _al_dia({"origen": "borrador", "lista": de_anoche}, t, pl, examenes_, evs, _escrito(ruta_borrador(hoy)))
    return {"origen": "automatico", "lista": por_reglas(t, pl, examenes_, asigs, clases_)}


def _de_plazo(p):
    item = {"titulo": p["titulo"], "por": "Due %s%s" % (p["cuando"], " at " + p["hora"] if p["hora"] else ""),
            "tipo": "plazo", "etiqueta": "Deadline · %s" % p["cuando"], "hecho": {"fichero": "recordatorios", "id": p["id"]}}
    # «Empezar ›» solo donde Claude sirve (12 oct: salía hasta en «comprar un candado»): lo de una
    # asignatura, o lo que ya dice que va con Claude
    if p.get("asignatura") or "claude" in nucleo.normal(p["titulo"]):
        item["accion"] = {"accion": "plazo", "texto": p["titulo"]}
    return item


def _de_bloque(b):
    return {"titulo": b["titulo"], "por": "At %s, in your calendar" % b["hora"] if b["hora"] else "Today, in your calendar", "tipo": "estudio", "etiqueta": "Today",
            "accion": {"accion": "estudiar", "asig": b["asig"]}}


def _de_tarea(x):
    return {"titulo": x["titulo"], "por": "Today%s" % (" at " + x["hora"] if x["hora"] else ""), "tipo": "personal",
            "etiqueta": "Today", "privada": x["privada"], "de_mente": x["de_mente"], "hecho": {"fichero": "tareas", "id": x["id"]}}


def por_reglas(t, pl, examenes_, asigs=None, clases_=None):
    """El orden sin nadie que lo piense: por fechas. Las mismas reglas siempre, y gratis."""
    hoy = t.date()
    items = []
    lista = pl.get("lista", []) if isinstance(pl, dict) else []
    for e in examenes_:
        if e["dias"] <= 3:
            items.append({"titulo": e["titulo"], "por": "Exam %s%s" % (e["cuando"], " · " + e["peso"] if e["peso"] else ""),
                          "tipo": "examen", "etiqueta": "Exam · %s" % ("today" if e["dias"] == 0 else "%d days" % e["dias"]),
                          "hecho": {"fichero": "recordatorios", "id": e["id"]},
                          "accion": {"accion": "examen-repasar", "asig": e["asignatura"], "examen": e["titulo"], "cuando": e["cuando"]}})
    for p in lista:
        if not p["examen"] and not p.get("por_colocar") and 0 <= p["dias"] <= 2:
            items.append(_de_plazo(p))
    for x in vida.tareas(hoy)["lista"]:          # lo de fuera de la uni que toca hoy (22 dic: no salía)
        if x["fecha"] == hoy.isoformat():
            items.append(_de_tarea(x))
    cerca = [e for e in examenes_ if 3 < e["dias"] <= 14]
    if cerca:
        e = cerca[0]
        nombre = nucleo.ASIGNATURAS.get(e["asignatura"], "the subject")
        # «EXAMEN FINAL de Óptica» → «Repasar Óptica para el examen final»: sin gritar ni decirlo dos veces
        cual = re.sub(r"\s*(?::|\b(?:in|of|on|for))\s*%s\b.*$" % re.escape(nombre), "", re.sub(r"^%s\s+(?=\S)" % re.escape(nombre), "", e["titulo"], flags=re.I), flags=re.I)
        items.append({"titulo": "Review %s for the %s" % (nombre, cual[:1].lower() + cual[1:]),
                      "por": "Exam in %d days%s" % (e["dias"], " · " + e["peso"] if e["peso"] else ""),
                      "tipo": "estudio", "etiqueta": "Exam mode",
                      "accion": {"accion": "examen-repasar", "asig": e["asignatura"], "examen": e["titulo"], "cuando": e["cuando"]}})
    if isinstance(asigs, list):
        for a in sorted(asigs, key=lambda a: -a["sin_apuntes"])[:2]:
            if a["sin_apuntes"] >= 2:
                items.append({"titulo": "Notes for %s" % a["nombre"],
                              "por": "%d classes without notes: better all in one go" % a["sin_apuntes"],
                              "tipo": "apuntes", "etiqueta": "Notes",
                              "accion": {"accion": "apuntes", "asig": a["carpeta"]}})
    if isinstance(clases_, dict) and clases_.get("sin_audio"):
        items.append({"titulo": "Bring the recordings to the Mac",
                      "por": "%d recordings are still only on the iPhone" % clases_["sin_audio"],
                      "tipo": "audios", "etiqueta": "Recordings", "accion": {"accion": "notas-de-voz"}})
    if isinstance(pl, dict) and pl.get("por_colocar"):
        items.append({"titulo": "Find a new time with Claude for what didn’t get done",
                      "por": "%d tasks with a past date, no stress: you move them together" % pl["por_colocar"],
                      "tipo": "colocar", "etiqueta": "Organize", "accion": {"accion": "colocar"}})
    return items[:5]                     # 4-5 cosas como mucho (decidido el 27 sep)
