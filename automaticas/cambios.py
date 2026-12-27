#!/usr/bin/env python3
"""cambios.py — lo que se pide cambiar hablando, en Telegram o en la app del Mac (24 dic 2026).

Claude solo PROPONE: acaba su respuesta con una línea «CAMBIO {…}». Este fichero la comprueba contra el calendario y las listas de
ahora, la escribe en cristiano y la guarda sin hacer nada (estado/cambios.json). Se hace cuando él pulsa «Sí», y se puede deshacer.
Lo que él lee antes de decir que sí lo escribe este fichero, no Claude: así ve lo que se va a hacer de verdad.

  {"que": "mover", "evento": "E3", "fecha": "2026-12-26", "hora": "17:00"}      un evento suyo; dura lo mismo
  {"que": "crear", "titulo": "Cine", "fecha": …, "hora": …, "minutos": 120, "calendario": "Personal"}
  {"que": "recordar", "titulo": "Llamar a Ada", "fecha": …, "hora": …}       un recordatorio de Apple: suena en el iPhone aunque el Mac esté cerrado
  {"que": "hecho", "tarea": "T2"}                                               una fila de TAREAS o RECORDATORIOS, como el ✓ del panel;
                                                                                con "B3", un bloque de estudio: su ✓, en el plan del examen

No mueve clases, exámenes, lo de todo el día, lo que se repite ni lo pasado (salvo un rato de estudio de hoy). No borra nada (solo lo que él deshace nada más crearlo).
Cada cambio de fecha deja su línea en organizador/novedades.md, que es donde el organizador mira qué ficheros hay que poner al día.
"""
import json
import os
import re
import subprocess
import sys
import uuid
from datetime import datetime, timedelta

AQUI = os.path.dirname(os.path.abspath(__file__))
URSA = os.path.dirname(AQUI)
sys.path.insert(0, os.path.join(URSA, "panel"))
import agenda   # noqa: E402
import camino   # noqa: E402
import config   # noqa: E402
import nucleo   # noqa: E402
import preguntas   # noqa: E402

ESTADO = os.environ.get("URSA_ESTADO", os.path.join(URSA, "estado"))
FICHERO = os.path.join(ESTADO, "cambios.json")
NOVEDADES = os.environ.get("URSA_NOVEDADES", os.path.join(nucleo.ORGANIZADOR, "updates.md"))
JS = os.path.join(AQUI, "calendario-cambiar.js")
SUYOS = tuple(config.C["calendarios_cambiar"])      # los calendarios donde se puede tocar: las clases y los festivos, no
DE_ESTUDIAR = next((c for c in SUYOS if agenda.tipo_calendario(c) == "uni"), "")
LISTAS = tuple(config.C["listas"])      # las de Apple donde se crea un recordatorio
CADUCA_H = 12                # un «Sí» a algo de anteayer ya no vale
A_LA_VEZ = 4                 # cambios en una misma respuesta
MADRUGADA = 5                # antes de esta hora no se ha acostado: su «mañana» es el «hoy» del reloj
DIAS = nucleo.DIAS_SEMANA
MES = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
CANDADO = preguntas._Candado(lambda: FICHERO)


class No(Exception):
    """Por qué no se puede, ya escrito para él."""


# ---------------------------------------------------------------------------- lo guardado

def leer():
    try:
        with open(FICHERO, encoding="utf-8") as f:
            d = json.load(f)
        return [x for x in d if isinstance(x, dict)] if isinstance(d, list) else []
    except (OSError, ValueError):
        return []


def _guardar(lista):
    os.makedirs(os.path.dirname(FICHERO), exist_ok=True)
    with open(FICHERO + ".tmp", "w", encoding="utf-8") as f:
        json.dump(lista[-60:], f, ensure_ascii=False, indent=1)
    os.replace(FICHERO + ".tmp", FICHERO)


def uno(cid):
    return next((x for x in leer() if x.get("id") == cid), None)


def de_mensaje(x):
    """Los cambios que se propusieron en un mensaje guardado de la conversación."""
    return [c for c in map(uno, x.get("cambios") or []) if c]


# ---------------------------------------------------------------------------- en cristiano

def _d(s):
    return datetime.strptime(s, "%Y-%m-%d %H:%M")


def dia(d, t):
    """«hoy», «mañana» o «sáb 26». De madrugada, siempre el día: a las 00:36 no se sabe qué es «mañana», y así no confirma otro."""
    n = (d.date() - t.date()).days
    return ({} if t.hour < MADRUGADA else {0: "today", 1: "tomorrow"}).get(n, "%s %d%s" % (DIAS[d.weekday()], d.day, "" if (d.year, d.month) == (t.year, t.month) else " " + MES[d.month - 1]))


def hora(d):
    return "%d:%02d" % (d.hour, d.minute)


def tramo(ini, fin, t):
    return "%s, %s–%s" % (dia(ini, t), hora(ini), hora(fin))


def corto(titulo):
    """«📚 Óptica, paso 1: las lentes (2 h)» → «Óptica, paso 1»."""
    s = re.sub(r"^[^\w¿¡(]+", "", titulo or "").strip()
    return nucleo.recorta(re.split(r": | \(\d", s)[0], 60)


# ---------------------------------------------------------------------------- comprobar y proponer

def se_mueve(x, t, pasados=False):
    """¿Es de los que se pueden mover? (Con un examen, una clase o algo que se repite, no.)
    Lo de estudiar, también cuando ya ha pasado su hora: es justo cuando hace falta (24 dic: el bloque de las 16:30, a las 17:30).
    `pasados`: también lo de otros días, para recolocar.py."""
    suya = x.get("tipo") == "estudio" and (pasados or x["inicio"][:10] >= (t - timedelta(hours=MADRUGADA)).strftime("%Y-%m-%d"))
    return x.get("calendario") in SUYOS and not x.get("todoElDia") and not x.get("repite") and (suya or x["inicio"] > t.strftime("%Y-%m-%d %H:%M")) \
        and not re.match(r"\W*(?:(?:final|practical|oral|midterm|mid-term) )?(?:exam|midterm|mid-term)\b|(?!\W*(?:stud|revis|review|prep|practi[cs]|mock)\w*\b).*\b(?:exam|midterm|mid-term)$", nucleo.normal(x.get("titulo", "")))


def _cuando(d, t):
    f, h = str(d.get("fecha", "")), str(d.get("hora", ""))
    if not re.fullmatch(r"\d{4}-\d\d-\d\d", f) or not re.fullmatch(r"\d{1,2}:\d\d", h):
        raise No("Tell me the day and the time, and I’ll get it ready.")
    try:
        c = _d("%s %s" % (f, h.zfill(5)))
    except ValueError:
        raise No("That date doesn’t exist. Which day, and at what time?")
    if c <= t:
        raise No("That time has already passed. When should I put it?")
    if c > t + timedelta(days=200):
        raise No("That’s a long way off: better with the organizer.")
    return c


def choques(ini, fin, evs, menos=None):
    a, b = ini.strftime("%Y-%m-%d %H:%M"), fin.strftime("%Y-%m-%d %H:%M")
    return [x for x in evs if not x.get("todoElDia") and x is not menos and x["inicio"] < b and x["fin"] > a]


def _aviso(ini, fin, evs, menos=None):
    c = choques(ini, fin, evs, menos)
    return "At that time you have %s (%s)." % (" and ".join(corto(x["titulo_corto"]) for x in c[:2]), hora(_d(c[0]["inicio"]))) if c else ""


def _con_los_otros(evs, f, otros):
    """Los eventos de ese día como quedarían con lo que se propone a la vez: «pasa los dos al domingo» no debe pisarse."""
    fuera = {(c["de"], c["titulo"]) for c in otros if c["que"] == "mover"}
    return [x for x in evs if (x["inicio"], x["titulo"]) not in fuera] + \
        [{"inicio": c["a"], "fin": c["b"], "titulo": c["titulo"], "titulo_corto": c["titulo"], "todoElDia": False} for c in otros if c.get("b") and c["a"][:10] == f.isoformat()]


def _titulo(d):
    s = re.sub(r"\s+", " ", str(d.get("titulo", ""))).strip()[:80]
    if len(s) < 2:
        raise No("What should I call it?")
    return s


def proponer(d, mapa, t, evs_de=None, otros=(), origen=""):
    """El cambio que pide Claude, comprobado → el dict guardado. `mapa`: {"E3": evento, "T2": tarea} de lo que se le enseñó.
    `evs_de(dia)`: los eventos de ese día. `otros`: lo ya propuesto en la misma respuesta. Lanza No con el motivo si no se puede."""
    evs_de = evs_de or (lambda f: (lambda r: r if isinstance(r, list) else [])(agenda.calendario(f, f)))
    que = d.get("que")
    if que == "mover":
        x = mapa.get(str(d.get("evento")))
        if not x or not se_mueve(x, t, origen == "recolocar"):
            raise No("I can’t move that one from here: classes, exams and anything that repeats go through the organizer.")
        ini, fin = _d(x["inicio"]), _d(x["fin"])
        a = _cuando(d, t)
        if a == ini:
            raise No("It’s already at that time 👌")
        b, ese_dia = a + (fin - ini), _con_los_otros(evs_de(a.date()), a.date(), otros)
        c = {"texto": "%s: %s → %s" % (corto(x["titulo_corto"]), tramo(ini, fin, t), tramo(a, b, t)),
             "aviso": _aviso(a, b, ese_dia, next((y for y in ese_dia if (y["inicio"], y["titulo"]) == (x["inicio"], x["titulo"])), None)),
             "de": x["inicio"], "a": a.strftime("%Y-%m-%d %H:%M"), "b": b.strftime("%Y-%m-%d %H:%M"), "titulo": x["titulo"], "nombre": corto(x["titulo_corto"]), "tipo": x.get("tipo", "")}
    elif que == "crear":
        titulo, cal = _titulo(d), str(d.get("calendario") or (SUYOS or ("",))[0])
        try:
            minutos = int(d.get("minutos") or 60)
        except (TypeError, ValueError):
            minutos = 60
        if cal not in SUYOS:
            raise No("I don’t write in that calendar. Shall I put it in %s?" % SUYOS[0] if SUYOS else "I can’t write in your calendar yet: tell me which ones in ursaos.json (calendarios_cambiar)")
        a = _cuando(d, t)
        b = a + timedelta(minutes=min(max(minutos, 5), 720))
        c = {"texto": "%s: %s" % (titulo, tramo(a, b, t)), "aviso": _aviso(a, b, _con_los_otros(evs_de(a.date()), a.date(), otros)),
             "a": a.strftime("%Y-%m-%d %H:%M"), "b": b.strftime("%Y-%m-%d %H:%M"),
             "titulo": titulo, "nombre": corto(titulo), "minutos": int((b - a).total_seconds() / 60), "calendario": cal,
             "tipo": "estudio" if cal == DE_ESTUDIAR and agenda.ESTUDIO.search(nucleo.normal(titulo)) else ""}
    elif que == "recordar":
        titulo, a = _titulo(d), _cuando(d, t)
        c = {"texto": "%s: %s, %s" % (titulo, dia(a, t), hora(a)), "aviso": "", "a": a.strftime("%Y-%m-%d %H:%M"), "titulo": titulo, "nombre": corto(titulo),
             "lista": d.get("lista") if d.get("lista") in LISTAS else LISTAS[0]}
    elif que == "hecho":
        x = mapa.get(str(d.get("tarea")))
        if not x:
            raise No("I can’t find that task on your list. Which one is it?")
        import hecho
        if hecho.CADA_DIA.search(x["titulo"]):
            raise No("That’s an everyday one: tap its circle in the app, it only counts for today.")
        c = {"texto": x["titulo"], "aviso": "", "titulo": x["titulo"], "fichero": x["fichero"], "fila": x["id"]}
        if x["fichero"] == "camino":          # un bloque de estudio: su ✓ está en el plan del examen
            c["asig"] = x["asig"]
    else:
        raise No("I can’t change that from here. Tell me with “note…” and the organizer will put it in place.")
    c = dict(c, id=uuid.uuid4().hex[:10], que=que, estado="propuesto", cuando=t.strftime("%Y-%m-%d %H:%M"))
    if origen:
        c["origen"] = origen
    with CANDADO:
        _guardar(leer() + [c])
    return c


PREGUNTA = {"mover": "Shall I move it?", "crear": "Shall I put it in your calendar?", "recordar": "Shall I remind you?", "hecho": "Shall I mark it as done?"}
EMOJI = {"mover": "🔀", "crear": "📅", "recordar": "⏰", "hecho": "✅"}
HECHO = {"mover": "Moved ✅", "crear": "Added ✅", "recordar": "I’ll remind you ✅", "hecho": "Done ✅"}


# ---------------------------------------------------------------------------- hacerlo y deshacerlo

def _calendario(*args):
    try:
        r = subprocess.run(["osascript", "-l", "JavaScript", JS] + [str(x) for x in args], capture_output=True, text=True, timeout=30)
        d = json.loads(r.stdout)
        return bool(d["ok"]), str(d["info"])
    except (OSError, subprocess.TimeoutExpired, ValueError, KeyError, TypeError):
        return False, "the Calendar didn’t answer"


def _recordatorio(que, *args):
    """Con el script de siempre (organizar): «crear» lista título cuándo; «borrar» título cuándo, solo para deshacer."""
    if solo_pruebas() and not any(solo_pruebas() in str(x) for x in args):
        return False, "while testing I only touch test items"
    sale = (nucleo.ejecutar(["osascript", "-l", "JavaScript", nucleo.RECORDATORIOS_JS, que] + list(args), timeout=30) or "").strip()
    bien = sale.startswith({"crear": "Created in ", "borrar": "Deleted: "}[que])
    return bien, "ok" if bien else "it’s no longer pending" if sale.startswith("ERROR: 0 ") else "Reminders didn’t let me"


def solo_pruebas():
    return os.environ.get("URSA_APPLE_SOLO", "")


def _novedad(c, t, donde):
    """La línea para el organizador (su buzón: la regla de ~/dev/CLAUDE.md cuando se mueve una fecha). Un «recuérdame» para hoy o
    mañana es una alarma, no algo de la agenda: sin línea."""
    f = lambda s: (lambda d: "%s %d %s, %s" % (DIAS[d.weekday()], d.day, MES[d.month - 1], hora(d)))(_d(s))
    if c["que"] == "recordar":
        if _d(c["a"]) < t + timedelta(hours=36):
            return None
        return apuntar_novedad("- [ ] %s · %s · (asked for in %s and confirmed) new reminder: **%s**, %s · Apple Reminders (%s) ✅; still missing from its list, if it’s a task\n" % (
            t.strftime("%Y-%m-%d %H:%M"), config.C["estudios"] if c["lista"] in LISTAS[1:] else "personal", donde, c["nombre"], f(c["a"]), c["lista"]))
    que = "**%s** moves from %s to %s" % (c["nombre"], f(c["de"]), f(c["a"])) if c["que"] == "mover" else "new: **%s**, %s" % (c["nombre"], f(c["a"]))
    falta = "the table in `%s/00-general/finals-plan.md` still needs checking" % config.C["estudios"] if c.get("tipo") == "estudio" else "still to check whether any file mentions it (`grep`)"
    linea = "- [ ] %s · %s · (asked for in %s and confirmed) %s · Apple Calendar ✅; %s\n" % (
        t.strftime("%Y-%m-%d %H:%M"), config.C["estudios"] if c.get("tipo") in ("estudio", "uni") else "personal", donde, que, falta)
    return apuntar_novedad(linea)


def apuntar_novedad(linea):
    """La línea si ha podido, o None. Lo último, arriba de su apartado; si el buzón no lo tiene, al final."""
    try:
        with open(NOVEDADES, encoding="utf-8") as fh:
            s = fh.read()
        titulo = "\n## Updates\n"
        s = s.replace(titulo, titulo + linea, 1) if titulo in s else s.rstrip("\n") + "\n\n" + linea if s.strip() else linea
        with open(NOVEDADES + ".tmp", "w", encoding="utf-8") as fh:
            fh.write(s)
        os.replace(NOVEDADES + ".tmp", NOVEDADES)
        return linea
    except OSError:
        return None


def _quitar_novedad(linea):
    """Al deshacer. Si el organizador ya la ha tocado, se queda (y él verá que el calendario dice otra cosa)."""
    try:
        with open(NOVEDADES, encoding="utf-8") as fh:
            s = fh.read()
        if linea and linea in s:
            with open(NOVEDADES + ".tmp", "w", encoding="utf-8") as fh:
                fh.write(s.replace(linea, "", 1))
            os.replace(NOVEDADES + ".tmp", NOVEDADES)
    except OSError:
        pass


def _cambiar(cid, de, fn):
    """Pasa un cambio de un estado a otro haciendo `fn` por medio, una sola vez aunque se pulse dos."""
    with CANDADO:
        lista = leer()
        c = next((x for x in lista if x.get("id") == cid), None)
        if not c:
            return False, "I don’t have that change any more. Ask me again."
        if c["estado"] != de:
            return False, {"hecho": "That’s already done 👌", "no": "We left that as it was.", "deshecho": "That’s already undone."}.get(c["estado"], "That can’t be done any more.")
        ok, info = fn(c)
        _guardar(lista)
        return ok, info


def hacer(cid, t, donde="the app"):
    def va(c):
        if _d(c["cuando"]) < t - timedelta(hours=CADUCA_H):
            c["estado"] = "no"
            return False, "That was a while ago and may have changed. Ask me again."
        if c["que"] == "hecho" and c.get("asig"):
            ok, info = camino.marcar(c["asig"], c["fila"], True, t.date())
            if ok:
                c["estado"] = "hecho"
            return ok, "Block done! 💪" if ok else _mayus(info)
        if c["que"] == "hecho":
            import hecho
            ok, r = hecho.marcar(c["fichero"], c["fila"])
            if ok:
                c.update(estado="hecho", fila=r["id"])
            return ok, HECHO["hecho"] if ok else _mayus(r.get("info", "I couldn’t"))
        if _d(c["a"]) <= t:
            c["estado"] = "no"
            return False, "That time has already passed. When should I put it?"
        ok, info = _calendario("mover", c["de"], c["titulo"], c["a"]) if c["que"] == "mover" \
            else _recordatorio("crear", c["lista"], c["titulo"], c["a"]) if c["que"] == "recordar" \
            else _calendario("crear", c["a"], c["minutos"], c["titulo"], c["calendario"])
        if not ok:
            return False, "I couldn’t: %s." % info
        c.update(estado="hecho", novedad=_novedad(c, t, donde))
        return True, HECHO[c["que"]]
    return _cambiar(cid, "propuesto", va)


def _mayus(s):
    return s[:1].upper() + s[1:]


def dejar(cid):
    def va(c):
        c["estado"] = "no"
        return True, "OK, I’ll leave it as it is 👌"
    return _cambiar(cid, "propuesto", va)


def deshacer(cid):
    def va(c):
        if c.get("asig"):
            ok, info = camino.marcar(c["asig"], c["fila"], False)
        elif c["que"] == "hecho":
            import hecho
            ok, r = hecho.deshacer(c["fichero"], c["fila"])
            info = r.get("info", "")
        else:
            ok, info = _calendario("mover", c["a"], c["titulo"], c["de"]) if c["que"] == "mover" \
                else _recordatorio("borrar", c["titulo"], c["a"]) if c["que"] == "recordar" else _calendario("quitar", c["a"], c["titulo"])
        if not ok:
            return False, "I couldn’t undo it: %s." % info
        _quitar_novedad(c.get("novedad"))
        c["estado"] = "deshecho"
        return True, "Undone: it’s back as it was"
    return _cambiar(cid, "hecho", va)


def varios(ids, que, t, donde="the app"):
    """Uno o los de una misma respuesta («a.b.c»), de una vez → [(cambio, ok, qué ha pasado)]. Deshacer va del último al primero."""
    ids = [x for x in str(ids).split(".") if x][:A_LA_VEZ]
    fn = {"si": lambda i: hacer(i, t, donde), "no": dejar, "deshacer": deshacer}[que]
    r = [(i,) + tuple(fn(i)) for i in (ids[::-1] if que == "deshacer" else ids)]
    return [(uno(i) or {"id": i, "texto": ""}, ok, info) for i, ok, info in r]
