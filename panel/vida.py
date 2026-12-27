# -*- coding: utf-8 -*-
"""
vida.py — lo de fuera de clase: tareas, captura rápida, ideas, diario, promesas y proyectos. Solo lee.

🔒 De las promesas y del diario sale lo justo para la tarjeta de «Hoy»; lo demás de esas carpetas ni se abre.
"""
import glob
import json
import os
import re
from datetime import date, timedelta

import config
import nucleo

def tareas(hoy):
    ruta = nucleo.RUTAS["tareas"]
    texto = nucleo.leer(ruta)
    lista = []
    for f in nucleo.filas_de_tabla(texto, "[ ]"):
        d = nucleo.fecha_iso(f["fecha"])
        emoji, tit = nucleo.titulo_de(f["que"])
        lista.append({"titulo": tit, "emoji": emoji, "area": nucleo.sin_markdown(f["donde"]), "carpeta": carpeta_del_titulo(tit), "id": nucleo.huella(f["linea"]), "fichero": "tareas",
                      "privada": bool(re.search(r"/(?:%s)\b" % nucleo._CALLADAS, config.sin_tildes(f["linea"]))
                                      or re.match(r"(?:%s)\b" % nucleo._CALLADAS, nucleo.normal(tit))),   # no sale en el bot
                      "de_mente": bool(re.search(r"/(?:%s)\b" % nucleo._PRIVADAS, config.sin_tildes(f["linea"])) or re.match(r"(?:%s)\b" % nucleo._PRIVADAS, nucleo.normal(tit))),   # ni en el resumen
                      "fecha": d.isoformat() if d else "", "cuando": nucleo.fecha_humana(d, hoy) if d else nucleo.sin_markdown(f["fecha"]),
                      "hora": f["hora"] if re.match(r"^\d{1,2}:\d\d$", f["hora"]) else ""})
    lista.sort(key=lambda t: t["fecha"] or "9999")
    return {"lista": lista, "fichero": os.path.relpath(ruta, nucleo.DEV)}


def carpeta_del_titulo(tit):
    """«Económico: ordenar los extractos» es de esa área: ahí se abre Claude. "" si no empieza por ninguna."""
    t = nucleo.normal(tit)
    return next((a["carpeta"] for a in config.AREAS if a["privacidad"] != "privada" and re.match(re.escape(nucleo.normal(a["letrero"])) + r"\b", t)), "")


def captura():
    lista = []
    for linea in nucleo.leer(nucleo.RUTAS["captura"]).splitlines():
        m = re.match(r"^- \[ \] (\d{4}-\d{2}-\d{2} \d{2}:\d{2}) · (.+)$", linea)
        if m:
            lista.append({"cuando": m.group(1), "texto": m.group(2)})
    return {"lista": list(reversed(lista)), "fichero": os.path.relpath(nucleo.RUTAS["captura"], nucleo.DEV)
            if nucleo.RUTAS["captura"].startswith(nucleo.DEV) else nucleo.RUTAS["captura"]}


def ideas():
    """El banco de ideas (proyectos-ideas.md). De la tabla "Ya has trasteado" solo entra lo que
    el propio fichero dice que se convierte en proyecto (un repo, un gist, un write-up…): la
    anécdota de la calculadora o montar el PC van al "Acerca de", no son proyectos."""
    texto = nucleo.leer(nucleo.RUTAS["ideas"])
    if not texto:
        return {"error": "no encuentro proyectos-ideas.md"}
    prioridad = []
    m = re.search(r"Prioridad\s+para\s+documentar\s+bien:(.+?)(?:\n\s*\n|\Z)", texto, re.S)
    if m:
        prioridad = [nucleo.palabras(nucleo.sin_markdown(x)) for x in re.findall(r"\*\*(.+?)\*\*", m.group(1))]
    es_prioridad = lambda nombre: any(p and p <= nucleo.palabras(nombre) for p in prioridad)
    lista, seccion = [], ""
    for linea in texto.splitlines():
        if linea.startswith("## ") or linea.startswith("### "):
            seccion = nucleo.sin_markdown(linea.lstrip("# "))
            continue
        if linea.startswith("| ") and not set(linea) <= set("|-: "):
            c = [nucleo.sin_markdown(x) for x in linea.strip().strip("|").split("|")]
            if len(c) < 3 or nucleo.normal(c[0]) == "cosa":
                continue
            como = nucleo.normal(c[2])
            if not any(k in como for k in ("repo", "gist", "write-up", "subir", "reconstruir")):
                continue
            lista.append({"titulo": nucleo.recorta(c[0]), "fase": "ya trasteado", "como": nucleo.recorta(c[2], 110),
                          "prioridad": es_prioridad(c[0])})
        elif linea.startswith("- ") and nucleo.normal(seccion).startswith("ideas"):
            # Una sola lista desde el 11 oct («## Ideas (de lo más sencillo a lo más grande)»): antes
            # iban por curso («### 1.er curso — …») y se leían las secciones con «curso».
            item = nucleo.sin_markdown(linea[2:])
            cabeza = item.split(":")[0]
            lista.append({"titulo": nucleo.recorta(item if len(cabeza) < 25 else cabeza), "como": "",
                          "fase": "idea nueva", "prioridad": es_prioridad(item)})
    lista.sort(key=lambda i: not i["prioridad"])
    return {"lista": lista}


def campos_diario(texto):
    campos = {}
    for clave in ("bien", "costo", "mejorar"):
        m = re.search(r"^\*\*(?:%s)[^*]*\*\*:?\s*(.+)$" % {"bien": "Bien|Ha ido bien", "costo": "Cost[oó]|Me ha costado",
                                                            "mejorar": "Mejorar|A mejorar"}[clave], texto, re.M | re.I)
        campos[clave] = nucleo.sin_markdown(m.group(1))[:160] if m else ""
    return campos


def diario(hoy):
    """Desde el 11 oct cada fichero del día tiene la bitácora (de cualquier sesión) y el Cierre del día: solo
    cuentan como entrada del diario los que tienen el cierre (Bien, Costó o Mejorar)."""
    carpeta = nucleo.RUTAS["diario"]
    entradas = []
    for f in sorted(glob.glob(os.path.join(carpeta, "????-??-??.md"))):
        campos = campos_diario(nucleo.leer(f))
        if any(campos.values()):
            entradas.append((os.path.basename(f)[:10], campos))
    if not entradas:
        return {"ultima": None, "esta_semana": 0, "carpeta": os.path.relpath(carpeta, nucleo.DEV)}
    lunes = hoy - timedelta(days=hoy.weekday())
    fecha, campos = entradas[-1]
    return {"ultima": {"fecha": fecha, **campos},
            "esta_semana": sum(1 for e in entradas if e[0] >= lunes.isoformat()), "total": len(entradas),
            "carpeta": os.path.relpath(carpeta, nucleo.DEV)}


def promesas(hoy):
    """La promesa de hoy y la racha, de la tabla de promesas.md (| Fecha | Promesa | ¿Cumplida? |
    Nota |). Privado: de esa carpeta el panel no enseña nada más (11 oct). La racha sale de la tabla: ✅ cumplida,
    ❌ no, ⏳ pendiente (no cuenta). «dias_sin»: días desde la última promesa, para animarle a hacer otra."""
    cumplidas = falladas = 0
    de_hoy, ultima, estados = None, None, []
    for linea in nucleo.leer(nucleo.RUTAS["promesas"]).splitlines():
        c = nucleo.celdas(linea)
        if not linea.startswith("|") or len(c) < 3 or set(linea) <= set("|-: ") or nucleo.normal(c[0]) == "fecha":
            continue
        estado = "cumplida" if "✅" in c[2] else "fallada" if "❌" in c[2] else "pendiente"
        cumplidas += estado == "cumplida"
        falladas += estado == "fallada"
        estados.append(estado)
        f = nucleo.fecha_iso(c[0])
        if f:
            ultima = max(ultima, f) if ultima else f
            if f == hoy:
                texto = nucleo.sin_markdown(c[1])
                h = re.match(r"^\s*a las (\d{1,2})[:.](\d{2}),?\s*", texto, re.I)   # «a las 18:30, …» → etiqueta aparte
                de_hoy = {"texto": nucleo.recorta(texto[h.end():] if h else texto, 160), "estado": estado,
                          "hora": "%02d:%s" % (int(h.group(1)), h.group(2)) if h else ""}
    # «ultimas»: solo el resultado de las 10 últimas (sin su texto), para dibujar la racha como puntos
    return {"hoy": de_hoy, "cumplidas": cumplidas, "total": cumplidas + falladas, "ultimas": estados[-10:],
            "dias_sin": (hoy - ultima).days if ultima else None}


def proyectos():
    repos = []
    for g in sorted(glob.glob(os.path.join(nucleo.DEV, "*", "*", ".git")) + glob.glob(os.path.join(nucleo.DEV, "*", ".git"))):
        r = os.path.dirname(g)
        estado = nucleo.ejecutar(["git", "-C", r, "status", "--porcelain"], timeout=10)
        ultimo = nucleo.ejecutar(["git", "-C", r, "log", "-1", "--format=%cs|%s"], timeout=10) or ""
        remoto = (nucleo.ejecutar(["git", "-C", r, "remote", "get-url", "origin"], timeout=5) or "").strip()
        fecha_u, _, msg = ultimo.strip().partition("|")
        repos.append({
            "nombre": os.path.basename(r), "area": os.path.basename(os.path.dirname(r)),
            "ruta": os.path.relpath(r, nucleo.DEV),
            "cambios": len([l for l in (estado or "").splitlines() if l.strip()]),
            "ultimo": fecha_u, "mensaje": msg[:80],
            "github": "github.com" in remoto, "remoto": bool(remoto),
        })
    publicados = sum(1 for r in repos if r["github"])
    return {"lista": repos, "publicados": publicados, "objetivo": 8}


def hechas(desde, hasta):
    """Lo terminado entre esos dos días, lo último primero y sin repetir: tareas marcadas [x] con fecha (RECORDATORIOS + HISTORIAL) y lo
    marcado en la app."""
    items = []
    for ruta in (nucleo.RUTAS["recordatorios"], nucleo.RUTAS["historial"]):
        for f in nucleo.filas_de_tabla(nucleo.leer(ruta), "[x]"):
            d = nucleo.fecha_iso(f["fecha"])
            if not d:
                m = re.search(r"(\d{1,2}) (%s)" % "|".join(nucleo.MESES), nucleo.normal(f["fecha"]))
                if m:
                    try:
                        d = date(hasta.year, nucleo.MESES[m.group(2)], int(m.group(1)))
                        if d > hasta:          # "30 dic" leído el 2 de enero es del año pasado
                            d = date(hasta.year - 1, d.month, d.day)
                    except ValueError:
                        d = None
            if d and desde <= d <= hasta:
                items.append({"titulo": nucleo.titulo_hecho(f["que"]), "fecha": d.isoformat()})
    # Lo marcado en el panel cuenta el día que se marcó, aunque la tarea fuera de otro (12 oct)
    try:
        with open(nucleo.RUTAS["hechos"], encoding="utf-8") as f:
            for h in json.load(f):
                if desde.isoformat() <= h.get("cuando", "")[:10] <= hasta.isoformat():
                    items.append({"titulo": h.get("titulo", ""), "fecha": h["cuando"][:10]})
    except (OSError, ValueError, TypeError, KeyError):
        pass
    vistos, unicos = set(), []
    for i in sorted(items, key=lambda x: x["fecha"], reverse=True):
        if nucleo.normal(i["titulo"]) not in vistos:
            vistos.add(nucleo.normal(i["titulo"]))
            unicos.append(i)
    return unicos


def hecho_semana(hoy):
    """Lo conseguido de lunes a hoy: lo terminado, los cambios guardados en los proyectos y en qué días ha habido algo de eso (la Osa de
    la semana enciende una estrella por cada uno)."""
    lunes = hoy - timedelta(days=hoy.weekday())
    unicos, commits = hechas(lunes, hoy), []
    for g in glob.glob(os.path.join(nucleo.DEV, "*", "*", ".git")):
        commits += (nucleo.ejecutar(["git", "-C", os.path.dirname(g), "log", "--since=%s 00:00" % lunes.isoformat(), "--format=%cs"], timeout=10) or "").split()
    return {"lista": unicos[:8], "total": len(unicos), "commits": len(commits), "desde": lunes.isoformat(),
            "dias": sorted({i["fecha"] for i in unicos} | set(commits))}
