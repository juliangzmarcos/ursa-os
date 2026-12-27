#!/usr/bin/env python3
"""ventanas.py — lo que la app pide solo al abrir una ventana (24 dic 2026): otra semana, el mes, las barajas de una asignatura y la actividad de los
proyectos. No va en estado.json: no hace falta cada 3 minutos."""
import calendar
import glob
import os
import re
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta

import agenda
import estudios
import hojas
import nucleo

SEMANAS = 26                 # medio año de actividad
_guardado = {}               # qué → (cuándo, valor)
_candado = threading.Lock()


def _un_rato(clave, segundos, fn):
    """Lo mismo, sin repetir la cuenta mientras valga."""
    with _candado:
        g = _guardado.get(clave)
        if g and time.time() - g[0] < segundos:
            return g[1]
        v = fn()
        _guardado[clave] = (time.time(), v)
        return v


def _del(evs, ini, fin):
    """Los eventos de esos días: del Calendario o, si ya se ha leído un trozo mayor (adelanto.py), de ahí."""
    if evs is None:
        return agenda.calendario(ini, fin)
    a, b = ini.isoformat(), fin.isoformat()
    return [e for e in evs if e["inicio"][:10] <= b and (e["inicio"][:10] >= a or e["fin"] > a + " 00:00")]


def semana(lunes_txt, plazos, evs=None):
    """De lunes a domingo, con sus eventos y sus plazos."""
    try:
        lunes = datetime.strptime(lunes_txt, "%Y-%m-%d").date()
    except (TypeError, ValueError):
        return {"error": "fecha no válida"}
    lunes -= timedelta(days=lunes.weekday())
    if abs((lunes - nucleo.ahora().date()).days) > 400:
        return {"error": "fuera de rango"}
    domingo = lunes + timedelta(days=6)
    return {"lunes": lunes.isoformat(), "domingo": domingo.isoformat(), "eventos": _del(evs, lunes, domingo),
            "plazos": [p for p in plazos if lunes.isoformat() <= p["fecha"] <= domingo.isoformat()]}


def semanas_del_mes(txt):
    """El primer lunes y el último domingo que se ven al mirar ese mes («2027-01»), o None si no es un mes."""
    m = re.fullmatch(r"(\d{4})-(\d\d)", txt or "")
    if not m or not 1 <= int(m.group(2)) <= 12:
        return None
    a, n = int(m.group(1)), int(m.group(2))
    uno, ultimo = date(a, n, 1), date(a, n, calendar.monthrange(a, n)[1])
    return uno - timedelta(days=uno.weekday()), ultimo + timedelta(days=6 - ultimo.weekday())


def mes(txt, plazos, evs=None):
    """Las semanas enteras que tocan ese mes, de lunes a domingo, con sus eventos y sus plazos."""
    bordes = semanas_del_mes(txt)
    if not bordes:
        return {"error": "mes no válido"}
    ini, fin = bordes
    if abs((ini - nucleo.ahora().date()).days) > 430:
        return {"error": "fuera de rango"}
    evs = _del(evs, ini, fin)
    if isinstance(evs, dict):
        return evs
    # Las notas son largas y en el mes no se ven
    return {"mes": txt, "desde": ini.isoformat(), "hasta": fin.isoformat(), "eventos": [dict(e, notas="") for e in evs],
            "plazos": [p for p in plazos if ini.isoformat() <= p["fecha"] <= fin.isoformat()]}


def baraja(asig, de=""):
    """Todas las tarjetas de una asignatura: sus preguntas y su vocabulario, sin repetir; con de="hojas", las fórmulas y las recetas de sus
    resúmenes. Cuáles tocan hoy lo lleva la app."""
    if asig not in nucleo.ASIGNATURAS:
        return {"error": "no conozco esa asignatura"}
    if de == "hojas":
        return {"asig": asig, "nombre": nucleo.ASIGNATURAS[asig], "lista": hojas.tarjetas(asig)}
    vistas, out = set(), []
    for q, a, tipo in [(t["q"], t["a"], "pregunta") for t in estudios.tarjetas_propias(asig)] + [(v["en"], v["es"], "vocabulario") for v in estudios.vocabulario(asig)]:
        k = nucleo.normal(q)
        if k not in vistas:
            vistas.add(k)
            out.append({"q": q, "a": a, "tipo": tipo})
    return {"asig": asig, "nombre": nucleo.ASIGNATURAS[asig], "lista": out}


def descripcion(ruta):
    """La primera frase de su README que cuente algo (ni títulos, ni listas, ni avisos)."""
    for linea in nucleo.leer(os.path.join(nucleo.DEV, ruta, "README.md")).splitlines()[:40]:
        s = linea.strip()
        if len(s) < 20 or re.match(r"[#|\-*>`!<\[]|\d+\.", s) and not s.startswith("**"):
            continue
        s = nucleo.sin_markdown(s)
        return nucleo.recorta(re.split(r"(?<=[.!?:]) ", s)[0].rstrip(":,;"), 130)
    return ""


def actividad(repos, privado=lambda ruta: False):
    """Cuándo ha guardado cambios en cada proyecto, en el último medio año: {dias: {iso: n}, repos: {ruta: {dias, total, que}}}."""
    def uno(r):
        sale = nucleo.ejecutar(["git", "-C", os.path.join(nucleo.DEV, r["ruta"]), "log", "--since=%d.weeks" % SEMANAS, "--format=%cs"], timeout=15) or ""
        por = {}
        for d in sale.split():
            por[d] = por.get(d, 0) + 1
        return r["ruta"], {"dias": por, "total": sum(por.values()), "que": "" if privado(r["ruta"]) else descripcion(r["ruta"])}

    def todo():
        with ThreadPoolExecutor(6) as ex:
            por = dict(ex.map(uno, repos))
        dias = {}
        for x in por.values():
            for d, n in x["dias"].items():
                dias[d] = dias.get(d, 0) + n
        hoy = nucleo.ahora().date()
        return {"desde": (hoy - timedelta(weeks=SEMANAS)).isoformat(), "hasta": hoy.isoformat(), "dias": dias, "repos": por}
    return _un_rato("actividad", 300, todo) if repos else {"dias": {}, "repos": {}}


def revision(fecha=""):
    """La revisión de la semana que Claude deja hecha el domingo (automaticas/revision-semanal.sh), ya partida para pintarla. Con `fecha`, la de
    ese día. {fecha, bloques, otras: [las demás fechas, la última primero]}; sin ninguna, fecha vacía."""
    hay = sorted((os.path.basename(f)[9:19] for f in glob.glob(os.path.join(nucleo.ESTADO, "revision-????-??-??.md"))), reverse=True)
    if not hay:
        return {"fecha": "", "bloques": [], "otras": []}
    cual = fecha if fecha in hay else hay[0]
    trozos = hojas.bloques(nucleo.leer(os.path.join(nucleo.ESTADO, "revision-%s.md" % cual)))
    return {"fecha": cual, "bloques": trozos[1:] if trozos and trozos[0]["t"] == "titulo" else trozos, "otras": [f for f in hay if f != cual][:12]}
