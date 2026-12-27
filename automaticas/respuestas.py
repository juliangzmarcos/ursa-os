# -*- coding: utf-8 -*-
"""
respuestas.py — lo que el bot contesta con tus datos, al momento y con cero tokens: /ahora, /hoy, /plazos, /espera, /dia, /estudiar, /proyectos,
/apunta, /cupo y /donde. Cada función da el texto en HTML de Telegram. Para añadir una orden: su función aquí, su patrón en ATAJOS (bot.py) y en MENU.
"""
import os
import re
import textwrap
from datetime import datetime, timedelta

import comun
import agenda
import capturas
import config
import cupo as cupo_
import momento
import nucleo
import repasar
import sesiones
import vida

SIN_CALENDARIO = "⚠️ I can’t read the Calendar right now: something may be missing."


def eventos(t, dias=1):
    """Los del calendario; lo delicado, sin título. None si no se puede leer (que no parezca un día libre)."""
    evs = agenda.calendario(t.date(), t.date() + timedelta(days=dias))
    if not isinstance(evs, list):
        return None
    evs = [dict(x, titulo_corto="Something personal", lugar="") if nucleo.delicado(x["titulo_corto"], x.get("lugar")) else x for x in evs]
    hasta = (t.date() + timedelta(days=dias - 1)).isoformat()
    return sorted((x for x in evs if t.date().isoformat() <= x["inicio"][:10] <= hasta), key=lambda x: x["inicio"])


def del_dia(t):
    """La lista de hoy, la misma que el panel, con lo de economico tapado."""
    hoy = t.date()
    pl = agenda.plazos(hoy)
    ex = agenda.examenes(pl, hoy) if isinstance(pl, dict) else []
    orden = momento.hoy_por_orden(t, pl, ex, None, None, agenda.calendario(hoy, hoy))
    return [nucleo.tapar(x) for x in orden.get("lista", []) if isinstance(x, dict) and x.get("titulo")], pl, ex


def _hora_en(texto):
    """La hora de «Hoy a las 19:00» en minutos. De mañana o de otro día, None: no se le ha pasado."""
    if re.search(r"\b(tomorrow|mon|tue|wed|thu|fri|sat|sun)\b", texto or "", re.I):
        return None
    m = re.search(r"\b([01]?\d|2[0-3])[:.]([0-5]\d)\b", texto or "")
    return int(m.group(1)) * 60 + int(m.group(2)) if m else None


def ahora(t):
    """UNA cosa: lo que está pasando; si hay hueco, lo que toca de la lista; y lo siguiente con hora."""
    todos = eventos(t)
    evs = [x for x in todos or [] if not x.get("todoElDia")]
    hm = t.strftime("%Y-%m-%d %H:%M")
    norma = lambda s: s.replace("T", " ")[:16]
    en = next((x for x in evs if norma(x["inicio"]) <= hm < norma(x["fin"])), None)
    luego = next((x for x in evs if norma(x["inicio"]) > hm), None)
    L = []
    if en:
        L.append("👉 <b>%s</b>\nuntil %s" % (comun.e(en["titulo_corto"]), en["fin"][11:16]))
    else:
        lista, _, _ = del_dia(t)
        minuto = t.hour * 60 + t.minute
        # De la lista, lo primero cuya hora no haya pasado hace más de 2 h; si todas pasaron, lo último
        quedan = [x for x in lista if _hora_en(x.get("por")) is None or _hora_en(x.get("por")) >= minuto - 120]
        if t.hour < 5 or t.hour >= 23:
            L.append("🌙 <b>Off to bed</b>: tomorrow gets more done than now.")
        elif quedan or lista:
            x = (quedan or lista[-1:])[0]
            L.append("👉 <b>%s</b>%s%s" % (comun.e(x["titulo"], 120), "\n" + comun.e(x["por"], 120) if x.get("por") else "",
                     "\nStart with 10 minutes; then decide whether to go on." if x.get("tipo") in ("estudio", "examen", "apuntes") else ""))
        else:
            L.append("👉 There’s nothing on right now. Rest guilt-free or, if you feel like it, /study.")
    if todos is None:
        L.append(SIN_CALENDARIO)
    if luego:
        L.append("⏭️ %s  %s" % (luego["inicio"][11:16], comun.e(luego["titulo_corto"], 60)))
    return "\n\n".join(L)


def hoy(t):
    evs = eventos(t)
    lista, pl, ex = del_dia(t)
    L = ["📅 <b>%s %d</b>" % (comun.DIAS[t.weekday()], t.day)]
    if evs is None:
        L.append(SIN_CALENDARIO)
    L += ["%s  %s" % ("all day" if x.get("todoElDia") else x["inicio"][11:16], comun.e(x["titulo_corto"], 60)) for x in (evs or [])[:10]] \
        or ([] if evs is None else ["Nothing in the calendar."])
    if lista:
        L += ["", "✅ <b>In order</b>"] + ["%d. %s" % (i, comun.e(x["titulo"])) for i, x in enumerate(lista, 1)]
    cerca = [x for x in ex if 0 <= x["dias"] <= 30]
    if cerca:
        L += ["", "📝 %s, %s" % (comun.e(cerca[0]["titulo"], 60), "today" if cerca[0]["dias"] == 0 else "in %d days" % cerca[0]["dias"])]
    return "\n".join(L)


def lista_plazos(t, dias=7):
    """[(fichero, id, título, cuándo)] de lo que vence, y lo de fuera de la uni con fecha."""
    pl = agenda.plazos(t.date())
    out = [(x["fecha"], "recordatorios", x["id"], x["titulo"], x["cuando"]) for x in (pl.get("lista", []) if isinstance(pl, dict) else [])
           if 0 <= x["dias"] <= dias and not x.get("por_colocar")]
    hasta = (t.date() + timedelta(days=dias)).isoformat()
    out += [(x["fecha"], "tareas", x["id"], x["titulo"], x["cuando"]) for x in vida.tareas(t.date()).get("lista", [])
            if x["fecha"] and t.date().isoformat() <= x["fecha"] <= hasta and not x["privada"]]
    return [x[1:] for x in sorted(out, key=lambda x: x[0])][:10]


def plazos(t):
    """(texto, botones). Los ✓, solo si los ha encendido."""
    xs = lista_plazos(t)
    if not xs:
        return "🎉 Nothing due in the next 7 days.", None
    texto = "⏰ <b>This week</b>\n" + "\n".join("%d. %s — %s" % (i, comun.e(c, 20), comun.e(ti)) for i, (_, _, ti, c) in enumerate(xs, 1))
    if not comun.opciones()["marcar"]:
        return texto, None
    b = [{"text": "✓ %d" % i, "callback_data": "h:%s:%s" % (f[0], h)} for i, (f, h, _, _) in enumerate(xs, 1)]
    return texto, [b[i:i + 5] for i in range(0, len(b), 5)]


def espera(t):
    b = sesiones.para_fuera(sesiones.bandeja(t))
    if "error" in b:
        return "⚠️ " + comun.e(b["error"])
    if not b["esperan"]:
        L = ["✅ No session is waiting for you."]
    else:
        L = ["🙋 <b>%d waiting for you</b>" % len(b["esperan"])]
        L += ["%d. %s %s <i>(%s)</i>%s" % (i, x["emoji"], comun.e(x["titulo"], 60), sesiones.hace(x["dias"]),
                                           "\n    " + comun.e(x["pide"], 180) if x["pide"] else "") for i, x in enumerate(b["esperan"][:8], 1)]
    if b["cerrables"]:
        L += ["", "🗃️ Ready to archive: " + comun.e(" · ".join(x["titulo"] for x in b["cerrables"][:6]), 250)]
    return "\n".join(L)


def dia(t):
    a = sesiones.actividad(sesiones.hoy_suyo(t))
    areas = [x for x in a["areas"] if x["area"] not in comun.PRIVADO]
    if not areas:
        return "You haven’t talked to Claude today yet. And that’s fine: paper counts too 📓"
    return "⏱️ <b>Today with Claude, about %s</b>\n%s\n<i>I can’t see paper: that’s extra.</i>" % (
        sesiones.duracion(a["minutos"]), "\n".join("%s %s · %s" % (x["emoji"], comun.e(x["area"]), sesiones.duracion(x["minutos"])) for x in areas[:8]))


def cupo(t):
    return "🔋 " + comun.e(cupo_.frase(t), 400)


EN_CLAUDE = "💻 Do it in Claude: open <b>%s</b> and say “let’s study”." % (config.C["estudios"] or "your studies folder")     # se estudia allí, no en Telegram (23 dic)


def estudiar(t):
    """Un tipo de ejercicio, el que más falta hace para el examen que viene. Los demás exámenes, en una línea."""
    pl = agenda.plazos(t.date())
    r = repasar.hoy_toca(agenda.examenes(pl, t.date()) if isinstance(pl, dict) else [], t.date())
    if not r:
        return "🎉 No exams in sight. Ask me what you could get ahead on, if you feel like it."
    x = r[0]
    if x["plan"]:                           # con plan del examen, manda el plan (repasar.py)
        return "%s📖 <b>%s</b>\n<i>%s · %s</i>\n\n%s" % ("Your plan asks for nothing today 😌 Next up:\n\n" if x["plan"] > t.date().isoformat() else "",
                                                        comun.e(x["primero"]["que"], 110), comun.e(x["nombre"], 40), comun.e(x["primero"]["por"], 90), EN_CLAUDE)
    L = ["📖 <b>%s</b>" % comun.e(x["primero"]["que"], 100), "<i>%s · %s</i>" % (comun.e(x["nombre"], 40), comun.e(x["primero"]["por"], 90))]
    if x["primero"]["practicar"]:
        L += ["", "✏️ " + comun.e(x["primero"]["practicar"], 130)]
    L += ["", "Theory first, 10 minutes. Then one on your own, without looking."]
    if r[1:]:
        L += ["", "If you’d rather do another: " + " · ".join("%s (%s)" % (comun.e(y["primero"]["que"], 45), comun.e(y["nombre"], 25)) for y in r[1:3])]
    return "\n".join(L + ["", EN_CLAUDE])


def proyectos(t):
    """Dónde dejó cada proyecto: el último commit. Los privados no salen."""
    L = []
    for r in sorted(vida.proyectos()["lista"], key=lambda r: r["ultimo"], reverse=True):
        if r["nombre"] in comun.PRIVADO + ("diary",) or not r["ultimo"]:
            continue
        dias = (t.date() - datetime.strptime(r["ultimo"], "%Y-%m-%d").date()).days
        L.append("%s <b>%s</b> <i>(%s)</i>\n    %s" % (sesiones.EMOJI.get(r["nombre"], "📁"), comun.e(r["nombre"], 40), sesiones.hace(max(0, dias)),
                                                     comun.e(r["mensaje"], 80)))
    return "🗂️ <b>Where you left off</b>\n" + "\n".join(L[:7]) if L else "I can’t see any git projects in your folder."


def apuntar(texto):
    # La captura guarda 500 caracteres por línea: lo largo, en varias (antes se perdía el final sin decirlo)
    for trozo in textwrap.wrap(re.sub(r"\s+", " ", texto).strip(), 480) or [""]:
        ok, info = capturas.apuntar(trozo)
        if not ok:
            break
    # Que no parezca un aviso: la captura la coloca luego el organizador
    return "📝 Saved to the quick notes. The organizer files it when you next sit down together (it’s not a timed reminder)." if ok else "⚠️ I didn’t save it: %s" % comun.e(info)


# (emoji, nombre, carpeta, para qué, palabras). Las palabras, sin tildes y por el principio: «gimnas» vale por «gimnasio»
MESAS = sesiones.MESAS
DONDE = re.compile(r"^(?:/where|(?:hey[\s,]+)?(?:and )?(?:where|who|(?:in )?which (?:folder|place|session|chat))\s+(?:(?:do|should|can|would) i "
                   r"(?:ask|tell|talk(?: to)?|open|go|put)|(?:does|do)(?= (?:this|the)\b)))\b(.*)$", re.I | re.S)


def donde(que, t, preguntar_):
    que = que.strip(" ?¿!.")
    if not que:
        return "🗺️ <b>Who do I ask?</b>\n" + "\n".join("%s <b>%s</b> — %s" % (em, n, comun.e(para)) for em, n, _, para, _ in MESAS) \
            + "\n\n<i>If in doubt, the 🧭 organizer: if it belongs to another folder, it offers to open it.</i>"
    m = sesiones.mesa_de(que)
    if not m:
        return preguntar_("Which folder do I ask about this: %s? Just tell me the folder’s name and why, in one sentence." % que, t)
    if m[1] == "organizador":
        return "🧭 The <b>organizer</b>, your usual chat."
    return "%s In <b>%s</b>: %s.\n<i>Folder %s. Or tell the 🧭 organizer and it’ll open it for you.</i>" % (m[0], m[1], comun.e(m[3]), RAIZ_CORTA + "/" + m[2])


RAIZ_CORTA = os.path.basename(config.RAIZ)
