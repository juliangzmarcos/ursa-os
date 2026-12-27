# -*- coding: utf-8 -*-
"""
UrsaOS from the terminal, and for the Claude of any folder (25 Dec 2026).

  ursa today                       what’s next, today in order and what was left behind
  ursa exam [subject]              the days left, the next block, what you keep missing and the reviews
  ursa gap [minutes] [subject]     the next free slots in your calendar (with a subject, before its exam)
  ursa report [yesterday|week]     what you’ve done today, yesterday or this week, ready to send to someone
  ursa done <subject> <n>          ticks that block off in its plan (and “ursa undone” takes the tick away)
  ursa update <what> [where]       a line for the organizer, in its own format
  ursa note <text>                 to the quick notes; the organizer files it later
  ursa who <whatever>              which folder looks after it
  ursa question <what stumps you>  which of your notes has it, in your own words; say “in algebra” and it looks there first
  ursa quota                       how much Claude you have left and when it renews
  ursa idea|bug <text>             to the UrsaOS suggestion box

To change how it’s set up:

  ursa subject <name>              its folder, and the app recognizes it
  ursa area <name> <what for>      a folder with its own room: --emoji 🥕 --words "garden, watering" --room workshop --folder personal/garden
                                   --discreet (you can see it’s there, not what’s in it) or --private (UrsaOS never looks at it)
  ursa calendar <name> <kind>      whether it’s for class, uni, personal, family or holidays

It reads what the panel has already worked out, so it answers straight away and doesn’t use any quota. It only writes what you ask for. Anything
from the private areas never comes out, and nothing is sent anywhere from one of them.
"""
import json
import os
import sys
from datetime import datetime, timedelta

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "automaticas")]
import agenda   # noqa: E402
import config   # noqa: E402
import cupo     # noqa: E402
import duda     # noqa: E402
import nucleo   # noqa: E402

CACHE = os.path.join(os.environ.get("URSA_CACHE", os.path.join(config.URSA, "panel", "cache")), "estado.json")
DIAS = ("Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun")


class Mal(Exception):
    """Algo que se dice tal cual y acaba con error."""


# ---------------------------------------------------------------------------- lo que ya sabe el panel

def estado():
    try:
        with open(CACHE, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        raise Mal("The panel hasn’t worked anything out yet. Is it running?")


def _hora(s):
    return datetime.strptime(s[:16], "%Y-%m-%d %H:%M")


def dura(m):
    h, r = divmod(int(m), 60)
    return "%d h %02d" % (h, r) if h and r else "%d h" % h if h else "%d min" % r


def dia(d, hoy):
    n = (d - hoy).days
    return {-1: "yesterday", 0: "today", 1: "tomorrow"}.get(n, "%s %d" % (DIAS[d.weekday()], d.day))


def limpio(s):
    return str(s or "").replace("`", "").replace("**", "")


def de_cuando(e, t):
    """Un aviso si lo calculado es viejo: mejor saberlo que fiarse."""
    v = (t - datetime.strptime(e["generado"], "%Y-%m-%d %H:%M:%S")).total_seconds() / 60
    return "⚠️ Data from %s ago: the panel isn’t updating." % dura(v) if v > 30 else ""


def asignatura(e, que):
    """La carpeta de la asignatura que dice, por su nombre o por cómo la llama; None si no la conoce."""
    q = config.sin_tildes(que).strip()
    for c, nombre, claves in config.C["asignaturas"]:
        if q and (q in (c, config.sin_tildes(nombre)) or any(config.sin_tildes(k) in q for k in claves) or c.startswith(q)):
            return c
    return None


# ---------------------------------------------------------------------------- lo que cuenta

def hoy(e, t):
    evs = e.get("semana", {}).get("eventos")
    ciego = isinstance(evs, dict)      # sin permiso del calendario llega un error, no una lista
    con_hora = [x for x in ([] if ciego else evs or []) if not x["todoElDia"] and x["inicio"][:10] == t.strftime("%Y-%m-%d")]
    ya = [x for x in con_hora if _hora(x["inicio"]) <= t < _hora(x["fin"])]
    luego = [x for x in con_hora if _hora(x["inicio"]) > t]
    L = ["📅 %s %s, %s" % (DIAS[t.weekday()], t.strftime("%-d %b"), t.strftime("%H:%M"))]
    L += ["▶️ Now: %s (until %s)" % (limpio(x["titulo"]), x["fin"][11:16]) for x in ya]
    L += ["   %s  %s" % (x["inicio"][11:16], limpio(x["titulo"])) for x in luego] or ([] if ya else ["   I can’t see your calendar: in the app, in Today, I tell you how to fix it" if ciego else "   Nothing else with a time"])
    lista = [x for x in (e.get("hoy_por_orden") or {}).get("lista") or [] if not x.get("privada")]
    if lista:
        L += ["", "In order:"] + ["  %d. %s" % (i, limpio(x["titulo"])) for i, x in enumerate(lista, 1)]
    atras = atrasados(e, t)
    if atras:
        L += ["", "Left behind:"] + ["  · %s, block %d: %s" % (nombre(e, b["asig"]), b["n"], limpio(b["que"])) for b in atras]
    ex = [x for x in e.get("examenes") or [] if x["dias"] >= 0][:3]
    if ex:
        L += ["", "Exams: " + " · ".join("%s in %d days" % (limpio(x["titulo"]), x["dias"]) for x in ex)]
    return L


def nombre(e, asig):
    return next((n for c, n, _ in config.C["asignaturas"] if c == asig), asig)


def atrasados(e, t):
    corte = t.strftime("%Y-%m-%d")
    return [b for b in (e.get("camino") or {}).get("bloques") or [] if b["n"] and not b["hecho"] and b["fecha"] < corte]


def en_que_apunte(q):
    """Los apartados que hablan de eso, con el fichero y la línea por la que hay que abrirlo."""
    if len(q.strip()) < 3:
        raise Mal("Tell me what you’re stuck on. For example: ursa question when is a matrix diagonalizable")
    x = duda.buscar(q, cuantos=5)
    if not x["lista"]:
        return ["I can’t find it in your notes."]
    L = ["Not in those words. The closest:"] if x["cerca"] else []
    for a in x["lista"]:
        L += ["📖 %s · %s%s" % (a["titulo"], " · ".join(p for p in (a["nombre"], a["num"] or a["tema"]) if p), " · 💡 this was hard for you before" if a.get("costo") else ""),
              "   %s:%d" % (nucleo.corta(os.path.join(nucleo.DEV, a["ruta"])), a["linea"])]
        L += ["   %s" % a["trozo"]] if a["trozo"] else []
    return L


def examen(e, t, asig=None):
    c = e.get("camino") or {}
    L = []
    for a in c.get("asignaturas") or []:
        if asig and a["asig"] != asig:
            continue
        suyos = [b for b in c.get("bloques") or [] if b["asig"] == a["asig"]]
        falta = [b for b in suyos if not b["hecho"]]
        L += ["🎓 %s · exam in %d days (%s) · %d of %d blocks done" % (a["nombre"], a["dias"], a["cuando"], len(suyos) - len(falta), len(suyos))]
        if falta:
            b = falta[0]
            d = datetime.strptime(b["fecha"], "%Y-%m-%d").date()
            L += ["   %s: %s%s · %s%s" % ("Left behind" if d < t.date() else "Next", "block %d, " % b["n"] if b["n"] else "", limpio(b["que"]), dura(b["min"]), " · %s%s" % (dia(d, t.date()), " at " + b["hora"] if b["hora"] else ""))]
        s = [x for x in c.get("simulacros") or [] if x.get("asig") == a["asig"] and not x.get("hecho")]
        if s:
            L += ["   🔒 There’s a mock exam still to do. Neither the paper nor the solution gets opened or talked about before then."]
        if asig:
            L += de_cerca(e, asig)
    if not L:
        raise Mal("There’s no exam plan%s." % (" for " + nombre(e, asig) if asig else ""))
    return L


def de_cerca(e, asig):
    """Lo que solo interesa al ponerse con ella: cómo la lleva y qué falla en los tests."""
    L = []
    s = ((e.get("estudio") or {}).get("por_asignatura") or {}).get(asig)
    if s:
        L += ["   Exercise types: 🟢 %d on your own · 🟡 %d almost · 🔴 %d no · ⬜ %d not seen" % (s["verde"], s["amarillo"], s["rojo"], s["gris"])]
    import preguntas
    fs = [p for p in preguntas.fallos(asig) if p["caja"] < 2][:5]
    if fs:
        L += ["   Missed in the tests:"] + ["     · %s (%s) — %s" % (limpio(p["enunciado"])[:140], p["donde"], limpio(p["opciones"][p["bien"]])[:80]) for p in fs]
    return L


def hueco(minutos, asig, e, t):
    """Los primeros ratos libres, uno por día. Con asignatura, solo antes de su examen y sin tocar los días en que no estudia."""
    import recolocar
    if not 10 <= minutos <= 300:
        raise Mal("Tell me how long, between 10 and 300 minutes.")
    evs = agenda.calendario(t.date(), t.date() + timedelta(days=recolocar.ALANTE))
    if not isinstance(evs, list):
        raise Mal("The Calendar isn’t answering: I don’t know when you’re free.")
    fin = next((x["dias"] for x in (e.get("camino") or {}).get("asignaturas") or [] if x["asig"] == asig), None)
    L = []
    for n in range(min(recolocar.ALANTE, fin if asig and fin is not None else recolocar.ALANTE)):
        d = t.date() + timedelta(days=n)
        suyos = [x for x in evs if x["inicio"][:10] <= d.isoformat() <= x["fin"][:10]]
        if asig and any(x.get("todoElDia") and "no study" in nucleo.normal(x["titulo"]) for x in suyos):
            continue
        i = recolocar.libre(d, minutos, t, suyos)
        if i:
            L.append("· %s, from %s to %s" % (dia(d, t.date()), i.strftime("%H:%M"), (i + timedelta(minutes=minutos)).strftime("%H:%M")))
        if len(L) == 4:
            break
    return ["🕳️ Slots of %s:" % dura(minutos)] + L if L else ["There’s no free slot of %s in the next few days." % dura(minutos)]


def parte_de(cuando, t):
    import parte
    import vida
    if cuando not in parte.CUANDO:
        raise Mal("I can give you today’s, yesterday’s or the week’s: ursa report yesterday")
    return [parte.de(cuando, t, vida.proyectos()["lista"])["texto"]]


# ---------------------------------------------------------------------------- lo que escribe

def aqui():
    """El área de la carpeta donde se está, o None."""
    d = os.path.realpath(os.getcwd())
    mejor = None
    for a in config.AREAS:
        r = os.path.realpath(os.path.join(config.RAIZ, a["carpeta"]))
        if (d == r or d.startswith(r + os.sep)) and (mejor is None or len(a["carpeta"]) > len(mejor["carpeta"])):
            mejor = a
    return mejor


def _que_no_sea_privada():
    a = aqui()
    if a and a["privacidad"] == "privada":
        raise Mal("This folder is private: nothing leaves it.")
    return a


def novedad(que, donde, t):
    a = _que_no_sea_privada()
    import cambios
    que, donde = (" ".join(limpio(x).split())[:300] for x in (que, donde))
    if len(que) < 4:
        raise Mal("Tell me what has changed.")
    sitio = a["nombre"] if a else os.path.basename(os.getcwd())
    if not cambios.apuntar_novedad("- [ ] %s · %s · %s · %s\n" % (t.strftime("%Y-%m-%d %H:%M"), sitio, que, donde or "not written down")):
        raise Mal("I couldn’t write to the organizer’s inbox.")
    return ["🧭 The organizer will see it: %s" % que]


def marcar(asig, n, si):
    import camino
    ok, info = camino.marcar(asig, "%s-%s" % (asig, n), si)
    if not ok:
        raise Mal(info[:1].upper() + info[1:])
    return ["%s %s, block %s · %s" % ("✅" if si else "↩️", nombre(None, asig), n, info)]


def apunta(texto):
    _que_no_sea_privada()
    import capturas
    ok, info = capturas.apuntar(texto)
    if not ok:
        raise Mal("I didn’t save it: " + info)
    return ["📝 Saved. The organizer puts it where it belongs."]


def buzon_(tipo, texto):
    _que_no_sea_privada()
    import buzon
    ok, info, _ = buzon.guardar(tipo, texto, "terminal")
    if not ok:
        raise Mal(info)
    return ["📮 " + info]


def montar(que, a):
    """Lo que cambia cómo está montado UrsaOS: lo hace el instalador (instalar/ampliar.py)."""
    sys.path.insert(0, os.path.join(config.URSA, "instalar"))
    import ampliar
    sueltas, op = [], {}
    i = 0
    while i < len(a):
        k = a[i][2:] if a[i].startswith("--") else ""
        if k in ("discreet", "private"):
            op["privacidad"] = {"discreet": "discreta", "private": "privada"}[k]
        elif k == "studies":
            op["estudios"] = True
        elif k in ("emoji", "words", "room", "folder") and i + 1 < len(a):
            op[{"words": "palabras", "room": "sala", "folder": "carpeta"}.get(k, k)] = a[i + 1]
            i += 1
        elif k:
            raise Mal("I don’t know what “%s” is." % a[i][:30])
        else:
            sueltas.append(a[i])
        i += 1
    try:
        if que == "subject":
            return [ampliar.asignatura(" ".join(sueltas))]
        if que == "calendar":
            return [ampliar.calendario(" ".join(sueltas[:-1]), sueltas[-1].lower() if sueltas else "")]
        return [ampliar.area(sueltas[0] if sueltas else "", " ".join(sueltas[1:]), **op)]
    except ampliar.No as e:
        raise Mal(str(e))


def quien(que):
    import sesiones
    a = sesiones.mesa_de(que)
    if not a:
        return ["🧭 It’s not clear: tell the organizer (%s) and it’ll sort it out." % config.en("organizador")]
    return ["%s %s: %s" % (a[0], a[1], a[3]), "   Folder: %s" % os.path.join(config.RAIZ, a[2])]


# ---------------------------------------------------------------------------- la terminal

def corre(a, t):
    """Las líneas que contesta. Mal(…) si no puede."""
    que, resto = (a[0].lower() if a else "help"), a[1:]
    texto = " ".join(resto).strip()
    if que in ("help", "-h", "--help"):
        return [__doc__.strip()]
    if que in ("update", "note", "idea", "bug", "who") and not texto:
        raise Mal("What? For example: ursa %s \"…\"" % que)
    if que == "update":
        return novedad(resto[0], " ".join(resto[1:]), t)
    if que == "note":
        return apunta(texto)
    if que in ("idea", "bug"):
        return buzon_({"bug": "fallo"}.get(que, que), texto)
    if que == "who":
        return quien(texto)
    if que in ("done", "undone"):
        asig = asignatura(None, " ".join(resto[:-1])) if len(resto) > 1 else None
        if not asig or not resto[-1].isdigit():
            raise Mal("Tell me the subject and the block number: ursa %s algebra 3" % que)
        return marcar(asig, int(resto[-1]), que == "done")
    if que in ("subject", "area", "calendar"):
        return montar(config.sin_tildes(que), resto)
    if que == "report":
        return parte_de({"": "hoy", "today": "hoy", "yesterday": "ayer", "week": "semana"}.get(nucleo.normal(texto), texto), t)
    if que == "quota":
        return [cupo.frase(t)]
    if que == "question":
        return en_que_apunte(" ".join(resto))
    if que not in ("today", "exam", "gap"):
        raise Mal("I don’t know what “%s” is. With just “ursa” I tell you everything I can do." % que[:30])
    e = estado()
    aviso = [x for x in [de_cuando(e, t)] if x]
    if que == "today":
        return aviso + hoy(e, t)
    asig = asignatura(e, " ".join(x for x in resto if not x.isdigit()))
    if not asig and any(not x.isdigit() for x in resto):
        raise Mal("I don’t know that subject. There are: %s." % ", ".join(n for _, n, _ in config.C["asignaturas"]))
    if que == "exam":
        return aviso + examen(e, t, asig)
    return hueco(next((int(x) for x in resto if x.isdigit()), 60), asig, e, t)


def main(a):
    fija = os.environ.get("URSA_AHORA")
    try:
        print("\n".join(corre(a, datetime.strptime(fija, "%Y-%m-%d %H:%M") if fija else datetime.now())))
        return 0
    except Mal as x:
        print("✗ %s" % x, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
