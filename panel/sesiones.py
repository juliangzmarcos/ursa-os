#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
sesiones.py — lo que pasa en las conversaciones con Claude (22 dic 2026). Cero tokens. SOLO LEE.

Por qué: UrsaOS miraba ficheros y calendario, pero él trabaja en la conversación (en 17 semanas, 7.300 mensajes
suyos a Claude y 15 pulsaciones en el panel). Va preguntando sesión por sesión «¿necesitas algo de mí o te archivo?».
Aquí se contesta de una vez, para todas:

  bandeja()          qué sesiones abiertas esperan algo suyo, y cuáles ya se pueden archivar
  actividad(dia)     cuánto rato ha estado hoy con cada área (de la hora de sus mensajes, nunca de lo que dicen)
  tokens(hoy)        el consumo de los últimos 7 días

  python3 sesiones.py            la bandeja y el día, en texto (para el organizador)
  python3 sesiones.py --json

De dónde sale: las fichas de sesión de la app (~/Library/Application Support/Claude/claude-code-sessions), que ya
traen si está archivada y qué necesita, y la hora de cada mensaje de ~/.claude/projects. No son una API: si la app
las cambia, la tarjeta dice que no puede leerlas, y el verificador avisa.

🔒 personal/mente y el diario no se miran nunca: ni su título ni su rato. De salud y economico sale el área, sin título ni detalle.
"""
import glob
import json
import os
import re
import sys
import threading
from datetime import date, datetime, timedelta, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import config   # noqa: E402
import nucleo   # noqa: E402

HOME = os.path.expanduser("~")
FICHAS = os.environ.get("URSA_FICHAS", os.path.join(HOME, "Library", "Application Support", "Claude", "claude-code-sessions"))
PROYECTOS = os.environ.get("URSA_TRANSCRIPCIONES", os.path.join(HOME, ".claude", "projects"))
INDICE = os.environ.get("URSA_INDICE", os.path.join(os.path.dirname(os.path.abspath(__file__)), "cache", "actividad.json"))
DEV = config.RAIZ
DIAS = 8                 # lo que se guarda en el índice
PAUSA = 20               # minutos: con más silencio, es otro rato
CERRAR_DIAS = 3          # sin tocar tanto tiempo y sin pedir nada: se puede archivar
CORTE = 5                # su día acaba de madrugada (el 14 % de sus mensajes, entre las 0:00 y las 5:00): se corta a las 5:00
VERSION = 3
OCULTAS = config.privadas()
DISCRETAS = config.discretas()
MEZCLADAS = tuple(c for c in (config.C["personal"], config.C["organizador"]) if c)     # ahí se habla de todo, también del diario o la promesa: fuera del Mac, sin detalle
EMOJI = dict({a["nombre"]: a["emoji"] for a in config.AREAS}, **config.C["emojis"])
NOMBRES = {a["nombre"]: a["letrero"] for a in config.AREAS if a["privacidad"] != "normal"}
# A qué carpeta pedirle cada cosa: (emoji, nombre, carpeta, para qué, con qué palabras se reconoce). La usan el bot (/donde) y la oficina
MESAS = [(a["emoji"], a["nombre"], a["carpeta"], a["para"], a["palabras"]) for a in config.AREAS]
GRUPOS = {c.split("/")[0] for c in (config.C["personal"], config.C["proyectos"], config.C["dudas"]) if c}      # dentro de estas, el área es la subcarpeta
ID_SESION = re.compile(r"local_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")
_cerrojo = threading.Lock()


def mesa_de(que):
    """La carpeta que toca para eso, o None si no está claro (ninguna, o dos empatadas)."""
    s = config.sin_tildes(que)
    puntos = sorted(((len(set(re.findall(r"\b(?:%s)" % m[4], s))) if m[4] else 0, i) for i, m in enumerate(MESAS)), reverse=True)
    if not puntos or puntos[0][0] == 0:
        es_de_clase = any(config.sin_tildes(k) in s for _, _, claves in config.C["asignaturas"] for k in claves)
        return next((m for m in MESAS if m[2] == config.C["estudios"]), None) if es_de_clase else None
    return MESAS[puntos[0][1]] if len(puntos) == 1 or puntos[0][0] > puntos[1][0] else None


# ---------------------------------------------------------------------------- áreas

def _dentro(rel, carpetas):
    return any(rel == c or rel.startswith(c + "/") for c in carpetas)


def area_de(cwd):
    """(área, oculta, discreta) de la carpeta de una sesión."""
    rel = os.path.relpath(os.path.normpath(cwd or HOME), DEV)
    if rel == "." or rel.startswith(".."):
        return "general", False, False
    partes = rel.split("/")
    area = partes[1] if partes[0] in GRUPOS and len(partes) > 1 else partes[0]
    return area, _dentro(rel, OCULTAS), _dentro(rel, DISCRETAS)


# ---------------------------------------------------------------------------- la bandeja

def _fecha(ms):
    try:
        return datetime.fromtimestamp(ms / 1000.0)
    except (TypeError, ValueError, OSError, OverflowError):
        return None


def _num(x):
    return x if isinstance(x, (int, float)) else 0


_leidas = {}      # fichero → ((mtime, tamaño), ficha): son cientos y la oficina pregunta cada pocos segundos


def fichas():
    """Las fichas de sesión de la app de Claude. [] si no hay (quien solo usa el claude de la terminal: su oficina sale igual, con todos
    libres); None si las hay y no se entiende ninguna: la app ha cambiado de formato."""
    out, estan, rutas = [], set(), glob.glob(os.path.join(FICHAS, "**", "local_*.json"), recursive=True)
    for f in rutas:
        try:
            st = os.stat(f)
            sello = (st.st_mtime_ns, st.st_size)
            guardada = _leidas.get(f)
            if guardada and guardada[0] == sello:
                d = guardada[1]
            else:
                with open(f, encoding="utf-8") as fh:
                    d = json.load(fh)
                _leidas[f] = (sello, d)
        except (OSError, ValueError):
            continue
        estan.add(f)
        if isinstance(d, dict) and ID_SESION.fullmatch(str(d.get("sessionId", ""))) and d.get("cwd") and d.get("lastActivityAt"):
            out.append(d)
    for f in [f for f in list(_leidas) if f not in estan]:
        _leidas.pop(f, None)
    return out if out or not rutas else None


def _organizador():
    try:
        with open(os.path.join(nucleo.ESTADO, "sesion-organizador.txt"), encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def bandeja(ahora=None):
    """{esperan: [...], cerrables: [...], abiertas: n}. «Esperan»: la última respuesta de Claude pide algo y él aún no ha
    contestado. «Cerrables»: sin tocar CERRAR_DIAS días y sin pedir nada (la del organizador, nunca)."""
    ahora = ahora or datetime.now()
    todas = fichas()
    if todas is None:
        return {"error": "I can’t read the Claude app’s sessions"}
    esperan, cerrables, abiertas, siempre = [], [], 0, _organizador()
    for d in todas:
        area, oculta, discreta = area_de(d["cwd"])
        cuando = _fecha(d["lastActivityAt"])
        if d.get("isArchived") or oculta or not cuando:
            continue
        abiertas += 1
        r = d.get("postTurnSummary") if isinstance(d.get("postTurnSummary"), dict) else {}
        # El resumen vale solo si es de la última respuesta: si ha seguido hablando, lo que pedía ya es viejo
        al_dia = bool(r) and r.get("summarizes_uuid") == d.get("lastAssistantUuid") and not d.get("turnOpenAt") \
            and _num(d.get("latestUserFrameAt")) <= max(_num(d.get("lastTurnEdgeAt")), _num(d.get("lastActivityAt")))
        pide = str(r.get("needs_action") or "").strip() if al_dia else ""
        dias = max(0, (ahora.date() - cuando.date()).days)
        x = {"id": d["sessionId"], "area": area, "emoji": EMOJI.get(area, "💬"), "discreta": discreta,
             "titulo": NOMBRES.get(area, area) if discreta else str(d.get("title") or "Untitled")[:80],
             "pide": "" if discreta else pide[:220], "cuando": cuando.strftime("%Y-%m-%d %H:%M"), "dias": dias}
        if pide:
            esperan.append(x)
        elif al_dia and r.get("status_category") == "completed" and dias >= CERRAR_DIAS and d["sessionId"] != siempre:
            cerrables.append(x)
    esperan.sort(key=lambda x: x["cuando"], reverse=True)
    cerrables.sort(key=lambda x: x["cuando"])
    return {"esperan": esperan, "cerrables": cerrables, "abiertas": abiertas}


# Cómo es la habitación de cada uno en el plano de la oficina (24 dic): el decorado lo dibuja la app. La que no lo diga, por sus palabras.
SALAS = {a["nombre"]: a["sala"] for a in config.AREAS if a["sala"]}
SALAS_POR_PALABRA = [("biblioteca", "uni|college|school|class|stud|notes|course|book|thesis"), ("garaje", "cars?\\b|motor|garage|bike"), ("gimnasio", "sport|gym|training|judo|football|soccer|fitness"),
                     ("enfermeria", "health|medic|diet"), ("banco", "econom|money|bank|financ|invoice|expense|budget"), ("despacho", "work|jobs?\\b|career|client|company|business"),
                     ("salon", "mind|diary|journal|personal|home|family"), ("taller", "project|code|app|web|dev|software|bot")]
TRABAJANDO_MIN = 180         # un turno abierto desde hace más es que se cortó


sin_tildes = config.sin_tildes


def sala_de(nombre, palabras=""):
    """La habitación que le pega a una carpeta: la suya, o la que digan su nombre y sus palabras."""
    if nombre in SALAS:
        return SALAS[nombre]
    for sala, busca in SALAS_POR_PALABRA:
        if re.search(r"\b(?:%s)" % busca, sin_tildes(nombre)):
            return sala
    for sala, busca in SALAS_POR_PALABRA:
        if re.search(r"\b(?:%s)" % busca, sin_tildes(palabras.replace("|", " "))):
            return sala
    return "oficina"


def terminado_hoy(todas, piden, ahora):
    """Para el tablón de la oficina: las sesiones que hoy se han movido y ya no trabajan ni piden nada. La del organizador no, que no se acaba nunca.
    Su día acaba a las 5: a la 1 de la madrugada, lo de la tarde sigue siendo de hoy."""
    out, siempre, desde = [], _organizador(), datetime.combine((ahora - timedelta(hours=5)).date(), datetime.min.time()) + timedelta(hours=5)
    for d in todas:
        area, oculta, discreta = area_de(d["cwd"])
        cuando = _fecha(d["lastActivityAt"])
        if oculta or not cuando or not desde <= cuando <= desde + timedelta(days=1) or d.get("turnOpenAt") or d["sessionId"] in piden or d["sessionId"] == siempre:
            continue
        out.append({"id": "" if d.get("isArchived") else d["sessionId"], "area": area, "emoji": EMOJI.get(area, "💬"), "cuando": cuando.strftime("%Y-%m-%d %H:%M"),
                    "titulo": NOMBRES.get(area, area) if discreta else str(d.get("title") or "Untitled")[:80]})
    return sorted(out, key=lambda x: x["cuando"], reverse=True)[:12]


def oficina(ahora=None):
    """Cada carpeta, una mesa (la app, 24 dic): qué hace ahora su Claude. estado: trabaja · espera (te pide algo) · libre · vacia (sin
    sesión abierta) · privada (mente: ni se mira). Con `id`, la sesión que se abre al pulsarla. En `preguntas`, todas las que esperan algo suyo,
    aunque otra de la misma carpeta esté trabajando (29 dic: ese rato solo se veía la que trabajaba, y la pregunta no)."""
    ahora = ahora or datetime.now()
    todas, b = fichas(), bandeja(ahora)
    if todas is None:
        return {"error": "I can’t read the Claude app’s sessions"}
    pide, suyas = {x["id"]: x["pide"] for x in b.get("esperan", [])}, {}
    for d in todas:
        area, oculta, discreta = area_de(d["cwd"])
        cuando = _fecha(d["lastActivityAt"])
        if not d.get("isArchived") and not oculta and cuando:
            suyas.setdefault(area, []).append((cuando, d, discreta))
    conocidas, suya = {m[1] for m in MESAS}, {a["nombre"]: a for a in config.AREAS}
    otras = [x for area, l in suyas.items() if area not in conocidas for x in l if (ahora - x[0]).days < 21]
    mesas = [(e, n, c, para, suyas.get(n, [])) for e, n, c, para, _ in MESAS] + ([("🛠️", "other projects", config.C["proyectos"], "everything else you have halfway", otras)] if otras else [])
    out, vestidas = [], set()
    palabras = {m[1]: m[4] for m in MESAS}
    for e, n, carpeta, para, l in mesas:
        x = {"emoji": e, "nombre": n, "carpeta": carpeta, "para": para, "estado": "vacia", "id": "", "titulo": "", "pide": "", "cuando": "", "sesiones": len(l), "trabajan": 0, "preguntas": [], "palabras": palabras.get(n, ""),
             "sala": sala_de(n, palabras.get(n, "")), "letrero": (suya.get(n) or {}).get("letrero", ""), "ejemplos": (suya.get(n) or {}).get("ejemplos", [])}
        # Cómo va vestido su oso: de lo de su sala, si es el primero de ella. Los demás, cada uno con su color
        x["disfraz"] = "" if x["sala"] in vestidas or n not in suya else x["sala"]
        vestidas.add(x["sala"])
        if any(_dentro(carpeta, (o,)) for o in OCULTAS):
            x["estado"] = "privada"
        elif l:
            l.sort(key=lambda y: y[0], reverse=True)
            trabajan = [y for y in l if y[1].get("turnOpenAt") and _fecha(y[1]["turnOpenAt"]) and (ahora - _fecha(y[1]["turnOpenAt"])).total_seconds() < TRABAJANDO_MIN * 60]
            esperan = [y for y in l if y[1]["sessionId"] in pide]
            cuando, d, discreta = (trabajan or esperan or l)[0]
            x.update(estado="trabaja" if trabajan else "espera" if esperan else "libre", id=d["sessionId"], cuando=cuando.strftime("%Y-%m-%d %H:%M"), trabajan=len(trabajan),
                     titulo="" if discreta else str(d.get("title") or "")[:80], pide=pide.get(d["sessionId"], ""),
                     preguntas=[{"id": q["sessionId"], "titulo": "" if tapada else str(q.get("title") or "")[:80], "pide": "" if tapada else pide[q["sessionId"]],
                                 "cuando": c.strftime("%Y-%m-%d %H:%M")} for c, q, tapada in esperan])
        out.append(x)
    return {"mesas": out, "hoy": terminado_hoy(todas, pide, ahora)}


def para_fuera(b):
    """La bandeja para Telegram: lo de las carpetas donde se habla de todo, y lo que suene delicado, sin título ni detalle."""
    def x_fuera(x):
        if x["area"] in MEZCLADAS or nucleo.delicado(x["titulo"], x["pide"]):
            return dict(x, titulo=NOMBRES.get(x["area"], x["area"].capitalize()), pide="")
        return x
    return b if "error" in b else dict(b, esperan=[x_fuera(x) for x in b["esperan"]], cerrables=[x_fuera(x) for x in b["cerrables"]])


def enlace(sid):
    """El enlace que abre esa sesión en la app, solo si existe, está abierta y no es privada. None si no."""
    if not ID_SESION.fullmatch(sid or ""):
        return None
    for d in fichas() or []:
        if d["sessionId"] == sid:
            return None if d.get("isArchived") or area_de(d["cwd"])[1] else "claude://claude.ai/epitaxy/" + sid
    return None


# ---------------------------------------------------------------------------- el índice de actividad

def _local(ts):
    return datetime.strptime(ts[:19], "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc).astimezone()


def minuto_de(t):
    """(día suyo, minutos desde las 0:00 de ese día): la 1:30 de la madrugada es el minuto 1530 del día anterior."""
    d = (t - timedelta(hours=CORTE)).date()
    return d.isoformat(), t.hour * 60 + t.minute + (1440 if t.date() > d else 0)


def hoy_suyo(t=None):
    return ((t or datetime.now()) - timedelta(hours=CORTE)).date()


def _hora(m):
    return "%02d:%02d" % (m // 60 % 24, m % 60)


def _leer_indice():
    try:
        with open(INDICE, encoding="utf-8") as f:
            d = json.load(f)
        if d.get("version") == VERSION and all(isinstance(d.get(k), dict) for k in ("ficheros", "dias")):
            return d
    except (OSError, ValueError, AttributeError):
        pass
    return {"version": VERSION, "ficheros": {}, "dias": {}}


def _apuntar(o, idx, desde):
    """Una línea de una transcripción → su hora (si es un mensaje suyo) o sus tokens (si es una respuesta)."""
    ts = o.get("timestamp")
    if not isinstance(ts, str):
        return
    try:
        t = _local(ts)
    except ValueError:
        return
    dia = t.date().isoformat()
    if dia < desde:
        return
    d = idx["dias"].setdefault(dia, {"mensajes": {}, "tokens": {}})     # los tokens, por día natural
    m = o.get("message") if isinstance(o.get("message"), dict) else {}
    if o.get("type") == "assistant":
        u = m.get("usage")
        mid = m.get("id") or o.get("uuid")
        if isinstance(u, dict) and mid:
            d["tokens"][mid] = sum(int(u.get(k) or 0) for k in ("input_tokens", "cache_creation_input_tokens", "output_tokens"))
    elif o.get("type") == "user" and (o.get("origin") or {}).get("kind") == "human" and not o.get("isSidechain") \
            and not o.get("isMeta") and o.get("toolUseResult") is None and o.get("uuid"):
        area, oculta, _ = area_de(o.get("cwd"))
        if not oculta:
            suyo, minuto = minuto_de(t)
            # por uuid: una sesión bifurcada copia los mensajes
            idx["dias"].setdefault(suyo, {"mensajes": {}, "tokens": {}})["mensajes"][o["uuid"]] = [minuto, area]


def actualizar(hoy=None):
    """Pone el índice al día leyendo solo lo que ha crecido cada fichero desde la última vez."""
    hoy = hoy or date.today()
    desde = (hoy - timedelta(days=DIAS - 1)).isoformat()
    limite = datetime.combine(hoy - timedelta(days=DIAS), datetime.min.time()).timestamp()
    with _cerrojo:
        idx = _leer_indice()
        vivos = {}
        for f in glob.glob(os.path.join(PROYECTOS, "*", "*.jsonl")):
            try:
                st = os.stat(f)
                if st.st_mtime < limite:
                    continue
                clave = os.path.relpath(f, PROYECTOS)
                visto = idx["ficheros"].get(clave) or [st.st_ino, 0]
                pos = visto[1] if visto[0] == st.st_ino and visto[1] <= st.st_size else 0
                if pos < st.st_size:
                    with open(f, "rb") as fh:
                        fh.seek(pos)
                        for linea in fh:
                            if not linea.endswith(b"\n"):
                                break            # a medio escribir: se lee la próxima vez
                            pos += len(linea)
                            if b'"usage"' not in linea and b'"human"' not in linea:
                                continue
                            try:
                                o = json.loads(linea)
                            except ValueError:
                                continue
                            if isinstance(o, dict):
                                _apuntar(o, idx, desde)
                vivos[clave] = [st.st_ino, pos]
            except OSError:
                continue
        idx["ficheros"] = vivos
        idx["dias"] = {d: v for d, v in idx["dias"].items() if d >= desde}
        try:
            os.makedirs(os.path.dirname(INDICE), exist_ok=True)
            tmp = "%s.%d.tmp" % (INDICE, os.getpid())   # el panel y el bot escriben a la vez: cada uno su temporal
            with open(tmp, "w", encoding="utf-8") as fh:
                json.dump(idx, fh, ensure_ascii=False, separators=(",", ":"))
            os.replace(tmp, INDICE)
        except OSError:
            pass
        return idx


def tramos(minutos):
    """Los ratos [(empieza, acaba)] de unos mensajes: con como mucho PAUSA min entre ellos son el mismo. Uno suelto, 5 min."""
    m = sorted(minutos)
    out, ini = [], None
    for i, x in enumerate(m):
        if ini is None:
            ini = x
        if i + 1 == len(m) or m[i + 1] - x > PAUSA:
            out.append((ini, max(ini + 5, x)))
            ini = None
    return out


def ratos(minutos):
    """Minutos que suman esos ratos."""
    return sum(b - a for a, b in tramos(minutos))


def actividad(dia=None, idx=None):
    """{fecha, minutos, areas: [{area, emoji, minutos, mensajes, ultimo}], primero, ultimo}. Es una idea, no un reloj:
    estudiar en papel no deja mensajes."""
    dia = dia or hoy_suyo()
    idx = idx or actualizar()
    por_area, todas = {}, []
    for hora, area in ((idx["dias"].get(dia.isoformat()) or {}).get("mensajes") or {}).values():
        por_area.setdefault(area, []).append(hora)
        todas.append(hora)
    areas = [{"area": a, "emoji": EMOJI.get(a, "💬"), "minutos": ratos(h), "mensajes": len(h), "ultimo": _hora(max(h))}
             for a, h in por_area.items()]
    areas.sort(key=lambda x: -x["minutos"])
    return {"fecha": dia.isoformat(), "minutos": ratos(todas), "areas": areas,
            "primero": _hora(min(todas)) if todas else None, "ultimo": _hora(max(todas)) if todas else None}


def estudio_semana(hoy=None, idx=None):
    """{día: minutos con el Claude de universidad} de lunes a hoy (24 dic). Lo de papel lo suma la app, que es quien lo cuenta."""
    hoy, idx = hoy or hoy_suyo(), idx or actualizar()
    out = {}
    for i in range(hoy.weekday() + 1):
        d = (hoy - timedelta(days=i)).isoformat()
        out[d] = ratos([m for m, area in ((idx["dias"].get(d) or {}).get("mensajes") or {}).values() if area and area == config.area_de_estudios()])
    return out


def mensajes_desde(t, areas, idx=None):
    """¿Ha escrito a Claude en alguna de esas áreas desde `t`? (para no darle un empujón si ya está en ello)"""
    idx = idx or actualizar()
    dia, minuto = minuto_de(t)
    d = (idx["dias"].get(dia) or {}).get("mensajes") or {}
    return any(area in areas and m >= minuto for m, area in d.values())


def tokens(hoy=None, idx=None):
    hoy = hoy or date.today()
    idx = idx or actualizar()
    dias = [(hoy - timedelta(days=i)).isoformat() for i in range(6, -1, -1)]
    vistos, por_dia = set(), {}
    for d in dias:
        n = 0
        for mid, v in ((idx["dias"].get(d) or {}).get("tokens") or {}).items():
            if mid not in vistos:
                vistos.add(mid)
                n += v
        por_dia[d] = n
    return {"dias": [{"fecha": d, "tokens": por_dia[d]} for d in dias], "hoy": por_dia[dias[-1]], "semana": sum(por_dia.values())}


# ---------------------------------------------------------------------------- en texto

def duracion(m):
    return "%d min" % m if m < 60 else "%d h%s" % (m // 60, " %02d" % (m % 60) if m % 60 else "")


def hace(dias):
    return {0: "today", 1: "yesterday"}.get(dias, "%d days ago" % dias)


def en_texto(b, a):
    if "error" in b:
        L = ["⚠️ " + b["error"]]
    elif not b["esperan"]:
        L = ["✅ No session is waiting for you (%d open)." % b["abiertas"]]
    else:
        L = ["🙋 %d waiting for you:" % len(b["esperan"])]
        L += ["%d. %s %s (%s)%s" % (i, x["emoji"], x["titulo"], hace(x["dias"]), " — " + x["pide"] if x["pide"] else "")
              for i, x in enumerate(b["esperan"], 1)]
    if b.get("cerrables"):
        L += ["", "🗃️ Finished and untouched, they can be archived: " + " · ".join("%s (%s)" % (x["titulo"], hace(x["dias"])) for x in b["cerrables"])]
    if a["areas"]:
        L += ["", "⏱️ Today with Claude, about %s: %s" % (duracion(a["minutos"]),
                                                     " · ".join("%s %s" % (x["area"], duracion(x["minutos"])) for x in a["areas"]))]
    return "\n".join(L)


if __name__ == "__main__":
    b, a = bandeja(), actividad()
    print(json.dumps({"bandeja": b, "actividad": a}, ensure_ascii=False, indent=1) if "--json" in sys.argv else en_texto(b, a))
