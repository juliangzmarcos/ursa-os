# -*- coding: utf-8 -*-
"""
recolocar.py — le busca sitio a lo de estudiar que se quedó sin hacer (24 dic 2026). Cero tokens: es cuenta, no Claude.

Mira los bloques de los planes de los exámenes cuya hora ya pasó sin su ✓ y, para cada uno, el primer rato libre que le va bien:
  · de día (los ratos de RATOS), con aire entre una cosa y la siguiente
  · antes del siguiente bloque de esa asignatura, que lo da por sabido
  · ni en un día de «sin estudiar», ni en uno con examen, ni pasando de AL_DIA en total
El orden es lo único que se salta si hace falta, y lo dice. Si solo cabría apretando un día, no lo mete: eso es rehacer el plan, y se hace
hablando. Solo propone: quien cambia el calendario es cambios.py, con su «Sí».

  python3 automaticas/recolocar.py            → lo que propondría ahora, sin guardar nada
"""
import os
import re
import sys
from datetime import datetime, timedelta

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(os.path.dirname(AQUI), "panel"), AQUI]
import agenda   # noqa: E402
import cambios   # noqa: E402
import camino   # noqa: E402
import config   # noqa: E402
import nucleo   # noqa: E402

RATOS = ((9 * 60 + 30, 14 * 60 + 15), (15 * 60 + 30, 21 * 60 + 30))     # los mismos que la app (huecos.swift)
MARGEN = 10          # minutos entre una cosa y la siguiente
ATRAS = 14           # días hacia atrás que se miran
ALANTE = 10          # y hacia delante
AL_DIA = 300         # minutos de estudio en un día, contando lo que ya había
OTRO = timedelta(hours=2)     # «otro rato» es otro de verdad, no un cuarto de hora después
NUMEROS = re.compile(r"\b(?:step|block)s?\s+(\d{1,2}(?:\s*(?:,|and|&|-|·)\s*\d{1,2})*)", re.I)


def numeros(titulo):
    """«📚 Química, bloques 6 y 7: …» → {6, 7}."""
    m = NUMEROS.search(titulo or "")
    return {int(x) for x in re.findall(r"\d+", m.group(1))} if m else set()


def _momento(b, fin=False):
    """Cuándo empieza (o acaba) un bloque. Sin hora puesta, el final de su día: hasta entonces no se ha pasado."""
    d = datetime.strptime("%s %s" % (b["fecha"], b["hora"] or "23:59"), "%Y-%m-%d %H:%M")
    return d + timedelta(minutes=b["min"]) if fin and b["hora"] else d


def atrasados(bloques, t):
    """Los que tienen número (la víspera o un simulacro de un día que ya pasó no se arrastran), sin ✓ y con su hora pasada. Antes, los del examen más cercano."""
    desde = (t - timedelta(days=ATRAS)).strftime("%Y-%m-%d")
    return [b for b in bloques if b["n"] and not b["hecho"] and b["fecha"] >= desde and _momento(b, True) <= t]


def libre(dia, minutos, t, evs, hasta=None, evita=()):
    """El primer rato de ese día donde cabe, de cuarto en cuarto de hora; None si no lo hay. `evita`: los que ya le ha dicho que no, y lo de al lado."""
    aire, cero = timedelta(minutes=MARGEN), datetime(dia.year, dia.month, dia.day)
    ocupado = [(cambios._d(x["inicio"]) - aire, cambios._d(x["fin"]) + aire) for x in evs if not x.get("todoElDia")]
    for a, b in RATOS:
        for m in range(a, b - minutos + 1, 15):
            i = cero + timedelta(minutes=m)
            f = i + timedelta(minutes=minutos)
            if i >= t + aire and (hasta is None or f <= hasta) and not any(x < f and y > i for x, y in ocupado) and not any(abs(i - x) < OTRO for x in evita):
                return i
    return None


def _sitio(minutos, t, dias, carga, examen, siguiente, evita):
    """El primer rato con todo lo que se le pide; si no lo hay, aunque quede después del siguiente bloque."""
    ultimo = min(t.date() + timedelta(days=ALANTE), examen - timedelta(days=1)) if examen else t.date() + timedelta(days=ALANTE)
    fechas = [t.date() + timedelta(days=i) for i in range((ultimo - t.date()).days + 1)]
    fechas = [f for f in fechas if not dias(f)["no"] and carga.get(f.isoformat(), 0) + minutos <= AL_DIA]
    for hasta in dict.fromkeys((siguiente, None)):
        for f in fechas:
            i = libre(f, minutos, t, dias(f)["evs"], hasta, evita)
            if i:
                return i
    return None


def buscar(bloques, asignaturas, evs, t, con_examen=(), evita=()):
    """[(bloque, su evento o None, cuándo o None, el bloque que iba detrás si se le adelanta)]. `evs`: el calendario, desde ATRAS días
    antes hasta ALANTE después. `con_examen`: los días de examen que se sepan por los plazos."""
    pasados = atrasados(bloques, t)
    fuera, por_dia, carga, out, vistos = {b["id"] for b in pasados}, {}, {}, [], []
    for b in bloques:
        if not b["hecho"] and b["id"] not in fuera:
            carga[b["fecha"]] = carga.get(b["fecha"], 0) + b["min"]
    puestos = []

    def dias(f):
        if f not in por_dia:
            s = f.isoformat()
            suyos = [x for x in evs if x["inicio"][:10] <= s <= x["fin"][:10]]
            por_dia[f] = {"evs": suyos, "no": s in con_examen or any((x.get("todoElDia") and "no study" in nucleo.normal(x["titulo"])) or
                                                                     (x["inicio"][:10] == s and re.match(r"\W*(?:(?:final|practical|oral|midterm|mid-term) )?(?:exam|midterm|mid-term)\b|(?!\W*(?:stud|revis|review|prep|practi[cs]|mock)\w*\b).*\b(?:exam|midterm|mid-term)$", nucleo.normal(x["titulo"]))) for x in suyos)}
        return dict(por_dia[f], evs=por_dia[f]["evs"] + puestos)
    examenes = {a["asig"]: datetime.strptime(a["examen"], "%Y-%m-%d").date() for a in asignaturas if a.get("examen")}
    pasados.sort(key=lambda b: (str(examenes.get(b["asig"], "9")), b["n"]))
    for b in pasados:
        ev = next((x for x in evs if x.get("asignatura") == b["asig"] and x.get("tipo") == "estudio" and b["n"] in numeros(x["titulo"]) and cambios._d(x["fin"]) <= t), None)
        if ev and any(ev is x for x in vistos):       # «bloques 6 y 7» es un solo rato: se mueve una vez
            continue
        vistos.append(ev)
        minutos = int((cambios._d(ev["fin"]) - cambios._d(ev["inicio"])).total_seconds() / 60) if ev else max(15, b["min"])
        despues = min(((_momento(x), x["n"]) for x in bloques if x["asig"] == b["asig"] and x["n"] > b["n"] and not x["hecho"] and x["id"] not in fuera), default=None)
        i = _sitio(minutos, t, dias, carga, examenes.get(b["asig"]), despues and despues[0], evita)
        out.append((b, ev, i, despues[1] if i and despues and i > despues[0] else None))
        if i:
            puestos.append({"inicio": i.strftime("%Y-%m-%d %H:%M"), "fin": (i + timedelta(minutes=minutos)).strftime("%Y-%m-%d %H:%M"), "titulo": b["que"]})
            carga[i.date().isoformat()] = carga.get(i.date().isoformat(), 0) + minutos
    return out


def ahora(t, evita=()):
    """(buscar(), los eventos), con sus planes y su calendario de verdad. None si el Calendario no contesta."""
    hoy = t.date()
    evs = agenda.calendario(hoy - timedelta(days=ATRAS), hoy + timedelta(days=ALANTE))
    if not isinstance(evs, list):
        return None
    pl = agenda.plazos(hoy)
    ex = agenda.examenes(pl, hoy) if isinstance(pl, dict) else []
    c = camino.todo(ex, hoy, agenda.calendario(hoy, hoy + timedelta(days=35)))
    return buscar(c["bloques"], c["asignaturas"], evs, t, {str(e.get("fecha") or "")[:10] for e in ex}, evita), evs


def titulo_nuevo(b):
    """Para los que aún no estaban en el calendario, igual que los pone el organizador."""
    return "📚 %s, block %d: %s" % (nucleo.ASIGNATURAS.get(b["asig"], b["asig"]), b["n"], b["que"])


def _ya_dichos(t):
    """Los ratos que le he propuesto en la última hora y no ha querido: se dan por contestados y no se repiten."""
    suyos = [c for c in cambios.leer() if c.get("origen") == "recolocar" and c.get("a") and c["estado"] in ("propuesto", "no") and t - cambios._d(c["cuando"]) < timedelta(hours=1)]
    for c in suyos:
        if c["estado"] == "propuesto":
            cambios.dejar(c["id"])
    return [cambios._d(c["a"]) for c in suyos]


def proponer(t, otro=False):
    """(los cambios propuestos, qué decir). Quedan a la espera de su «Sí». `otro`: esos ratos no, busca más."""
    r = ahora(t, _ya_dichos(t) if otro else ())
    if r is None:
        return [], "The Calendar isn’t answering. Try again in a moment."
    lista, evs = r
    if not lista:
        return [], "Nothing’s been left behind 👌"
    cs, sin_sitio, L = [], [], []
    ese_dia, nombre = lambda f: [x for x in evs if x["inicio"][:10] == f.isoformat()], lambda b: "%s, block %d" % (nucleo.ASIGNATURAS.get(b["asig"], b["asig"]), b["n"])
    for b, ev, i, _ in lista:
        if not i:
            sin_sitio.append(b)
            continue
        if len(cs) == cambios.A_LA_VEZ:
            continue
        cuando = {"fecha": i.strftime("%Y-%m-%d"), "hora": i.strftime("%H:%M")}
        try:
            pide = dict(cuando, que="mover", evento="E1") if ev else dict(cuando, que="crear", titulo=titulo_nuevo(b), minutos=b["min"], calendario=cambios.DE_ESTUDIAR)
            cs.append(cambios.proponer(pide, {"E1": ev}, t, ese_dia, cs, "recolocar"))
        except cambios.No:
            sin_sitio.append(b)
    if cs:
        L.append("I’ve found it a slot." if len(cs) == 1 else "I’ve found them slots.")
        tarde = [(b, n) for b, _, i, n in lista if i and n]
        if tarde:
            L.append("Careful: %s would end up after block %d." % (nombre(tarde[0][0]), tarde[0][1]))
    if len(lista) - len(sin_sitio) > len(cs):
        L.append("Here are the first %d; ask me for the rest afterwards." % len(cs))
    if sin_sitio:
        L.append("%s %s without cramming a day: better to redo the plan with Claude in %s." % (
            " and ".join(map(nombre, sin_sitio)) if len(sin_sitio) < 3 else "The other %d" % len(sin_sitio) if cs else "The %d there are" % len(sin_sitio), "doesn’t fit" if len(sin_sitio) == 1 else "don’t fit", config.C["estudios"]))
    return cs, " ".join(L)


if __name__ == "__main__":
    a = nucleo.ahora()
    r = ahora(a)
    for b, ev, i, _ in (r[0] if r else []):
        print("%s %d (%d min) · %s → %s" % (b["asig"], b["n"], b["min"], (ev or {}).get("inicio", "no time, on " + b["fecha"]), i or "doesn’t fit"))
    print("The Calendar isn’t answering" if r is None else "%d not done" % len(r[0]))
