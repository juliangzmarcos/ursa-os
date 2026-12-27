# -*- coding: utf-8 -*-
"""
propone.py — cuándo escribe el bot sin que le hablen, que es casi nunca: el empujón si no ha empezado un bloque y, una vez al día, «¿hacemos un test?».
Cada uno se enciende en estado/bot.json.
"""
import re
from datetime import datetime, timedelta

import comun
import config
import nucleo
import preguntas
import respuestas
import sesiones

EMPUJON_MIN, EMPUJON_MAX = 15, 45      # minutos desde que empezó el bloque
EMPUJONES_DIA = 2
PROPONE = (12, 21)          # horas entre las que propone el test
LUEGO_H = 2                 # «Luego»: vuelve a preguntar a las dos horas, una vez


def toca_empujon(t, evs, ya, activo):
    """El bloque de estudio que empezó hace un rato y al que no ha llegado, o None. `ya`: [{clave, cuando}] de hoy.
    `activo(desde)`: ¿ha escrito a Claude de la uni desde entonces?"""
    if not 8 <= t.hour < 22 or sum(x.get("cuando", "")[:10] == t.date().isoformat() for x in ya) >= EMPUJONES_DIA:
        return None
    for ev in evs:
        if ev.get("todoElDia") or ev.get("tipo") != "estudio":
            continue
        ini = datetime.strptime(ev["inicio"].replace("T", " ")[:16], "%Y-%m-%d %H:%M")
        clave = ev["inicio"][:16] + "|" + ev["titulo_corto"][:60]
        if EMPUJON_MIN <= (t - ini).total_seconds() / 60 <= EMPUJON_MAX and clave not in {x.get("clave") for x in ya} \
                and not activo(ini - timedelta(minutes=10)):
            return dict(ev, clave=clave)
    return None


def empujon(t):
    ya = comun.leer_json("bot-empujones.json", [])
    ev = toca_empujon(t, respuestas.eventos(t) or [], ya, lambda d: sesiones.mensajes_desde(d, (config.area_de_estudios(), config.C["organizador"].split("/")[-1])))
    if not ev:
        return
    # Se apunta antes de mandarlo: si algo falla, mejor uno de menos que dos
    comun.guardar_json("bot-empujones.json", (ya + [{"clave": ev["clave"], "cuando": t.strftime("%Y-%m-%d %H:%M")}])[-20:])
    comun.mandar("🌱 At %s you had: <b>%s</b>.\nShall we start small? 10 minutes and then you decide." % (ev["inicio"][11:16], comun.e(ev["titulo_corto"])),
           [[{"text": "On it 💪", "callback_data": "e:voy"}, {"text": "Already on it", "callback_data": "e:ya"}, {"text": "Not today", "callback_data": "e:no"}]])
    comun.log("nudge sent")


LIBRE = re.compile(r"no study|day off|\brest\b|holidays?\b|vacation|\b(?:exam|midterm|mid-term)\b")


def toca_proponer(t, d, todos, hecho):
    """¿Es buen momento para proponer el test? `d`: lo guardado en bot-test.json; `todos`: los eventos de hoy.
    Una vez al día, en un hueco. No: si ya ha hecho uno, en los días que ha dejado libres, ni en los de examen."""
    hoy = t.date().isoformat()
    if not PROPONE[0] <= t.hour < PROPONE[1] or hecho or todos is None:
        return False
    if d.get("fecha") == hoy:
        # Ya se ha propuesto: solo otra vez, si dijo «Luego» y ha pasado el rato
        if not d.get("luego") or t.strftime("%H:%M") < d["luego"]:
            return False
    elif d.get("sin_contestar", 0) >= 3 and d.get("fecha", "") > (t.date() - timedelta(days=3)).isoformat():
        return False                                 # tres seguidas sin hacerle caso: cada tres días, no cada día
    ahora_, pronto = t.strftime("%Y-%m-%d %H:%M"), (t + timedelta(minutes=10)).strftime("%Y-%m-%d %H:%M")
    for x in todos:
        if x.get("todoElDia") or re.match(r"\W*(?:(?:final|practical|oral|midterm|mid-term) )?(?:exam|midterm|mid-term)\b|(?!\W*(?:stud|revis|review|prep|practi[cs]|mock)\w*\b).*\b(?:exam|midterm|mid-term)$", nucleo.normal(x["titulo_corto"])):
            if LIBRE.search(nucleo.normal(x["titulo_corto"])):
                return False
        elif x["inicio"].replace("T", " ")[:16] <= pronto and ahora_ < x["fin"].replace("T", " ")[:16]:
            return False                             # está en algo, o a punto
    return True


def proponer_test(t):
    d, hoy = comun.leer_json("bot-test.json", {}), t.date()
    # Lo barato, antes de mirar el calendario
    if not PROPONE[0] <= t.hour < PROPONE[1] or (d.get("fecha") == hoy.isoformat() and not d.get("luego")) or preguntas.hecho_hoy(hoy):
        return
    if not toca_proponer(t, d, respuestas.eventos(t), False):
        return
    # Los días sin estudio que solo dice el plan del día, también se respetan
    if any(re.search(r"no study", nucleo.normal(x["titulo"])) for x in respuestas.del_dia(t)[0]):
        return
    cual = preguntas.cual_proponer(hoy)
    if not cual:
        return
    repite = d.get("fecha") == hoy.isoformat()
    # Se apunta antes de mandarlo, como el empujón: mejor uno de menos que dos
    comun.guardar_json("bot-test.json", {"fecha": hoy.isoformat(), "luego": "", "repetido": repite,
                                   "sin_contestar": d.get("sin_contestar", 0) if repite else d.get("sin_contestar", 0) + 1})
    asig, nombre, dias = cual
    botones = [{"text": "Let’s go 💪", "callback_data": "t:o:" + asig}] + ([] if repite else [{"text": "Later 🕓", "callback_data": "t:l:0"}]) \
        + [{"text": "Not today", "callback_data": "t:n:0"}]
    comun.mandar("🧠 <b>How about a test?</b> Three questions on %s, two minutes.\n<i>The final is %s.</i>" % (
        comun.e(nombre, 40), "tomorrow" if dias == 1 else "in %d days" % dias), [botones])
    comun.log("test offered")


def ha_contestado(t, luego=False):
    """Ha tocado un botón de la propuesta: ya no cuenta como «sin hacerle caso»."""
    d = comun.leer_json("bot-test.json", {})
    if d.get("fecha") == t.date().isoformat():
        d["sin_contestar"] = 0
        d["luego"] = (t + timedelta(hours=LUEGO_H)).strftime("%H:%M") if luego and t.hour + LUEGO_H < PROPONE[1] else ""
        comun.guardar_json("bot-test.json", d)
        return bool(d["luego"])
    return False
