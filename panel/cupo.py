# -*- coding: utf-8 -*-
"""
cupo.py — cuánto te queda de Claude: lo de ahora (cinco horas) y lo de la semana, y cuándo se renueva cada cosa (26 dic 2026).

Lo dice el propio Claude Code (`claude -p "/usage"`) sin preguntarle nada al modelo: no gasta. Tarda un par de segundos, así que se mira
aparte, solo cuando alguien lo tiene delante y como mucho cada diez minutos. Lo último se queda en estado/cupo.json.
Quien paga por la API no tiene cupo: entonces no se dice nada.
"""
import json
import os
import re
import subprocess
import tempfile
import threading
import time
from datetime import datetime, timedelta

import config
import nucleo

FICHERO = os.path.join(os.environ.get("URSA_ESTADO") or os.path.join(config.URSA, "estado"), "cupo.json")
CADA = timedelta(minutes=10)
DURAN = {"ahora": timedelta(hours=5), "semana": timedelta(days=7)}
MESES = "jan feb mar apr may jun jul aug sep oct nov dec".split()
DIAS = "lunes martes miércoles jueves viernes sábado domingo".split()
# «Current session: 47% used · resets Dec 26 at 6:20am (Europe/Madrid)» · «Current week (all models): 32% used · resets Dec 27 at 11pm (…)»
LINEA = re.compile(r"^\s*Current (session|week)(?: \(([^)]+)\))?:\s*(\d+(?:\.\d+)?)\s*% used(?:\W+resets? ([^(\n]+))?", re.I | re.M)
FECHA = re.compile(r"(?:([a-z]{3})[a-z]* (\d{1,2})(?:, (\d{4}))?(?:,| at)* )?(\d{1,2})(?::(\d{2}))?\s?([ap])m", re.I)
_turno = threading.Lock()
_ultimo = [None]        # cuándo se le preguntó por última vez, contestara o no


def _fecha(s, t):
    """«Dec 26 at 6:20am» o «6:20am» → cuándo es. Si no lleva año, el que lo deja más cerca."""
    m = FECHA.search(s or "")
    if not m:
        return None
    mes, dia, anyo, h, minutos, tarde = m.groups()
    h, minutos = int(h) % 12 + (12 if tarde.lower() == "p" else 0), int(minutos or 0)
    try:
        if not mes:
            d = t.replace(hour=h, minute=minutos, second=0, microsecond=0)
            return d if d > t else d + timedelta(days=1)
        d = datetime(int(anyo or t.year), MESES.index(mes.lower()) + 1, int(dia), h, minutos)
        return d if anyo or d > t - timedelta(days=60) else d.replace(year=t.year + 1)
    except ValueError:
        return None


def leer(texto, t):
    """Lo que escribe Claude Code → {"ahora": {usado, vuelve}, "semana": {…}}. De la semana, la de todos los modelos juntos."""
    d = {}
    for que, cual, usado, vuelve in LINEA.findall(texto or ""):
        que, cuando = "ahora" if que.lower() == "session" else "semana", _fecha(vuelve, t)
        if (que == "semana" and cual and "all" not in cual.lower()) or que in d or (not cuando and float(usado) > 0):
            continue
        d[que] = {"usado": min(100, float(usado)), "vuelve": cuando.strftime("%Y-%m-%d %H:%M") if cuando else ""}
    return d


def _pregunta(t):
    """Se lo pregunta a Claude Code. Sin herramientas ni ajustes, como todo lo automático, y desde una carpeta vacía."""
    vacia = os.path.join(tempfile.gettempdir(), "ursaos-bot")
    os.makedirs(vacia, exist_ok=True)
    try:
        r = subprocess.run([config.claude(), "-p", "/usage", "--tools", "", "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence",
                            "--permission-mode", "manual", "--model", "haiku", "--output-format", "json"], stdin=subprocess.DEVNULL, capture_output=True,
                           text=True, timeout=25, cwd=vacia, env=dict(os.environ, URSA_AUTOMATICA="1", CLAUDE_CODE_DISABLE_AUTO_MEMORY="1"))
        d = json.loads(r.stdout)
        d = d[-1] if isinstance(d, list) else d
        if d.get("num_turns") or d.get("is_error"):       # un Claude Code que no conoce /usage se lo pasaría al modelo: no se le vuelve a preguntar
            return {} if not d.get("num_turns") else {"no": True}
        return leer(d.get("result"), t)
    except (OSError, subprocess.SubprocessError, ValueError, AttributeError, IndexError):
        return {}


def _guardado():
    try:
        with open(FICHERO, encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) and isinstance(d.get("cuando"), str) else {}
    except (OSError, ValueError):
        return {}


def _dia(s):
    try:
        return datetime.strptime(s, "%Y-%m-%d %H:%M")
    except (TypeError, ValueError):
        return None


def _toca(d, t):
    """¿Hay que volver a preguntar? A los diez minutos, o si algo se ha renovado desde la última vez. Si no contestó, también espera diez."""
    if _ultimo[0] and time.monotonic() - _ultimo[0] < CADA.total_seconds():
        c = _dia(d.get("cuando"))
        return bool(c) and any((v := _dia(x.get("vuelve"))) and c < v <= t for x in _partes(d).values()) and time.monotonic() - _ultimo[0] > 60
    c = _dia(d.get("cuando"))
    return not c or not timedelta(0) <= t - c < (timedelta(days=7) if d.get("no") else CADA)


def _partes(d):
    return {k: x for k in DURAN if isinstance(x := d.get(k), dict)}


def _mira(t):
    try:
        d = _pregunta(t)
        if d:
            os.makedirs(os.path.dirname(FICHERO), exist_ok=True)
            nucleo.escribir(FICHERO, json.dumps(dict(d, cuando=t.strftime("%Y-%m-%d %H:%M")), ensure_ascii=False, indent=1))
    finally:
        _ultimo[0] = time.monotonic()
        _turno.release()


def mira(t, esperar=False):
    """Lo que se sabe, al momento. Si es de hace rato, se pregunta aparte y «mirando» dice que vuelvan a preguntar en unos segundos."""
    if _toca(_guardado(), t) and _turno.acquire(blocking=esperar):
        if not _toca(_guardado(), t):                  # mientras esperaba, ya lo ha mirado otro
            _turno.release()
        elif esperar:
            _mira(t)
        else:
            threading.Thread(target=_mira, args=(t,), daemon=True).start()
    return dict(cuenta(_guardado(), t), mirando=_turno.locked())


# ---------------------------------------------------------------------------- en palabras

def _hora(d):
    return "a la%s %d:%02d" % ("" if d.hour == 1 else "s", d.hour, d.minute)


def _cuando(d, t):
    """«a las 6:20», «mañana a las 9:00», «el domingo a las 23:00»."""
    dias = (d.date() - t.date()).days
    return _hora(d) if dias == 0 else "mañana " + _hora(d) if dias == 1 else "el %s %s" % (DIAS[d.weekday()] if dias < 7 else "%d/%d" % (d.day, d.month), _hora(d))


def acaba(usado, vuelve, dura, t):
    """A este paso, cuándo se acaba, si es antes de renovarse. Con poco gastado o recién empezado no se puede saber."""
    van = t - (vuelve - dura)
    if not 15 <= usado < 100 or van < dura / 10:
        return None
    fin = t + van * ((100 - usado) / usado)
    return fin if fin < vuelve - dura / 20 else None


def cuenta(d, t):
    """Lo guardado, dicho para una persona: {hay, titulo, detalle, queda, semana, poco, cuando}."""
    partes, hay = {}, _partes(d)
    for k, x in hay.items():
        v = _dia(x.get("vuelve"))
        usado = x.get("usado") if isinstance(x.get("usado"), (int, float)) else 0
        partes[k] = (0, None) if v and v <= t else (usado, v)       # si ya se ha renovado, vuelve a estar entero
    if not partes:
        return {"hay": False}
    (u, v), (us, vs) = partes.get("ahora", (0, None)), partes.get("semana", (0, None))
    queda, semana = (round(100 - x) for x in (u, us))
    deprisa = acaba(u, v, DURAN["ahora"], t) if v else None
    tarde = acaba(us, vs, DURAN["semana"], t) if vs else None
    if us >= 100:
        titulo, detalle = "Claude se ha acabado por esta semana", "Vuelve %s." % _cuando(vs, t) if vs else ""
    elif u >= 100:
        titulo, detalle = "Claude se ha acabado por ahora", "Vuelve %s." % _cuando(v, t) if v else ""
    else:
        titulo = "Te queda el %d %% de Claude" % queda
        detalle = "A este ritmo se acaba %s, y vuelve %s." % (_cuando(deprisa, t), _cuando(v, t)) if deprisa else "Se renueva %s." % _cuando(v, t) if v else ""
        if "semana" in partes and vs:
            detalle += (" " if detalle else "") + "De la semana, el %d %%, hasta %s." % (semana, _cuando(vs, t).replace("a la", "la", 1) if vs.date() == t.date() else _cuando(vs, t))
            if tarde:
                detalle += " A este paso no llega: se acabaría %s." % _cuando(tarde, t)
    return {"hay": True, "titulo": titulo, "detalle": detalle, "queda": max(0, 100 - u) / 100, "semana": max(0, 100 - us) / 100 if "semana" in partes else None,
            "poco": min(queda, semana if "semana" in partes else 100) <= 15 or bool(deprisa), "cuando": d.get("cuando", "")}


def sabido(t):
    """Lo último que se supo, sin preguntar: para el iPhone."""
    return cuenta(_guardado(), t)


def frase(t):
    """Para la terminal y Telegram: se espera a que conteste."""
    c = mira(t, esperar=True)
    if not c["hay"]:
        return "Ahora mismo Claude no me dice cuánto te queda. Con un plan de suscripción, prueba otra vez en un rato."
    return "%s. %s" % (c["titulo"], c["detalle"])
