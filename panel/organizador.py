#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
organizador.py — una sola conversación con el organizador (24 dic 2026). Cero tokens.

Lo que se habla por Telegram o en la app es con el organizador de siempre, para que lo que se comente esté al día en todo. La sesión del Mac pesa varios megas: seguirla en cada mensaje gastaría muchísimo cupo.
Así que son dos ventanas con la misma memoria:

  lo_hablado()             lo último que se ha dicho en la sesión del Mac → al chat (bot.py lo mete en sus datos)
  python3 organizador.py   lo nuevo del chat → a la sesión del Mac (gancho UserPromptSubmit de ~/dev/organizador)

🔒 Lo que mencione mente/, el diario o el dinero no sale de la sesión del Mac.
"""
import json
import os
import re
import sys
from datetime import datetime, timedelta

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import config   # noqa: E402
import nucleo   # noqa: E402

ESTADO = os.environ.get("URSA_ESTADO", os.path.join(os.path.dirname(AQUI), "estado"))
HORAS = 36              # hasta dónde se mira hacia atrás en la sesión del Mac
VUELTAS = 6             # cuántas idas y vueltas llegan al chat
COLA = 4 * 1024 * 1024  # del final de la transcripción: lo de hoy cabe de sobra, y leerla entera tardaría
PRIMERA_VEZ = 24        # horas de chat que ve una sesión nueva del organizador
GUARDADAS = 40          # sesiones de las que se recuerda hasta dónde han leído


# ---------------------------------------------------------------------------- de la sesión del Mac al chat

def _transcripcion():
    """La de su sesión de siempre (el id, en estado/sesion-organizador.txt). None si no está."""
    import glob
    import sesiones
    suya = sesiones._organizador()
    for d in sesiones.fichas() or []:
        if suya and d["sessionId"] == suya and re.fullmatch(r"[0-9a-f-]{36}", str(d.get("cliSessionId") or "")):
            f = glob.glob(os.path.join(sesiones.PROYECTOS, "*", d["cliSessionId"] + ".jsonl"))
            return f[0] if f else None
    return None


def _lineas(ruta):
    with open(ruta, "rb") as f:
        tam = f.seek(0, os.SEEK_END)
        f.seek(max(0, tam - COLA))
        if tam > COLA:
            f.readline()                      # la primera, cortada
        for l in f:
            if b'"timestamp"' in l and (b'"human"' in l or b'"type":"text"' in l):
                try:
                    o = json.loads(l)
                except ValueError:
                    continue
                if isinstance(o, dict) and not o.get("isSidechain") and not o.get("isMeta"):
                    yield o


def _limpio(s, n):
    s = re.sub(r"<system-reminder>.*?</system-reminder>|<pasted_content.*?</pasted_content[^>]*>", " ", s, flags=re.S)
    s = re.sub(r"```.*?```", " ", s, flags=re.S)
    s = re.sub(r"[*_`#>|]+", "", re.sub(r"\s+", " ", s)).strip()
    return s if len(s) <= n else s[:n].rsplit(" ", 1)[0] + "…"


def lo_hablado(t, ruta=None, delicado=None):
    """[{cuando, el, yo}] de las últimas idas y vueltas en el Mac, la más vieja primero. De Claude, solo cómo acaba cada respuesta."""
    import sesiones
    if delicado is None:
        delicado = nucleo.delicado
    try:
        ruta = ruta or _transcripcion()
        if not ruta:
            return []
        desde, vueltas = t - timedelta(hours=HORAS), []
        for o in _lineas(ruta):
            try:
                cuando = sesiones._local(o["timestamp"]).replace(tzinfo=None)
            except (KeyError, TypeError, ValueError):
                continue
            c = (o.get("message") or {}).get("content")
            if o.get("type") == "user" and (o.get("origin") or {}).get("kind") == "human":
                dice = c if isinstance(c, str) else " ".join(x.get("text", "") for x in c or [] if isinstance(x, dict) and x.get("type") == "text")
                vueltas.append({"cuando": cuando, "el": dice, "yo": ""})
            elif o.get("type") == "assistant" and vueltas and isinstance(c, list):
                dice = "\n".join(x.get("text", "") for x in c if isinstance(x, dict) and x.get("type") == "text")
                if dice.strip():
                    vueltas[-1]["yo"] = dice
    except OSError:
        return []
    out = []
    for v in vueltas:
        if v["cuando"] >= desde and not delicado(v["el"], v["yo"]):
            v = dict(v, el=_limpio(v["el"], 300), yo=_limpio(v["yo"], 500))
            if v["el"] or v["yo"]:
                out.append(v)
    return out[-VUELTAS:]


def areas(delicado=None):
    """Lo que cada área dice que hay que tener en cuenta: el apartado «Ten en cuenta» de su organizador.md. Las privadas, no."""
    import sesiones
    out = []
    for _, nombre, carpeta, _, _ in sesiones.MESAS:
        if sesiones._dentro(carpeta, sesiones.OCULTAS + sesiones.DISCRETAS):
            continue
        try:
            with open(os.path.join(sesiones.DEV, carpeta, "organizador.md"), encoding="utf-8") as f:
                m = re.search(r"^## Ten en cuenta\s*\n(.*?)(?=^## |\Z)", f.read(), re.M | re.S)
        except OSError:
            continue
        for l in (m.group(1).split("\n- ") if m else []):
            l = _limpio(l.lstrip("- "), 260)
            if l and not (delicado and delicado(l)):
                out.append("%s: %s" % (nombre, l))
    return out


def novedades(delicado=None):
    """Lo del buzón que el organizador aún no ha recogido."""
    import sesiones
    try:
        with open(config.en("organizador", "novedades.md"), encoding="utf-8") as f:
            l = [_limpio(x[5:], 260) for x in f if x.startswith("- [ ]")]
    except OSError:
        return []
    return [x for x in l if x and not (delicado and delicado(x))]


# ---------------------------------------------------------------------------- del chat a la sesión del Mac

ESTADOS = {"hecho": "dijo que sí: ya está hecho", "no": "dijo que no", "deshecho": "lo hizo y lo deshizo"}


def _json(nombre, por_defecto):
    try:
        with open(os.path.join(ESTADO, nombre), encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, type(por_defecto)) else por_defecto
    except (OSError, ValueError):
        return por_defecto


def lo_nuevo(sesion, t):
    """Lo del chat que esa sesión del organizador aún no ha visto, en texto. "" si no hay nada. Lo da por visto."""
    vistas = _json("charla-vista.json", {})
    desde = str(vistas.get(sesion) or (t - timedelta(hours=PRIMERA_VEZ)).isoformat())
    charla = [x for x in _json("bot-historial.json", []) if isinstance(x, dict) and str(x.get("cuando", "")) > desde]
    if not charla:
        return ""
    cambios = {str(c.get("id")): c for c in _json("cambios.json", []) if isinstance(c, dict)}
    L = ["[chat] Desde la última vez, %s te ha escrito por Telegram o la app. Eras tú: tenlo en cuenta y no se lo vuelvas a preguntar."
         " Lo que pone «ya está hecho», está en Apple y en los ficheros." % config.quien()]
    for x in charla[-12:]:
        L.append("- %s · %s: %s\n  Tú: %s" % (str(x["cuando"])[5:16].replace("T", " "), config.quien(), _limpio(str(x.get("el", "")), 400), _limpio(str(x.get("yo", "")), 400)))
        for i in x.get("cambios") or []:
            c = cambios.get(str(i))
            if c and c.get("texto"):
                L.append("  (propuesto: %s. %s)" % (_limpio(str(c["texto"]), 200), ESTADOS.get(c.get("estado"), "aún no ha contestado")))
    vistas[sesion] = str(charla[-1]["cuando"])
    vistas = dict(sorted(vistas.items(), key=lambda v: v[1])[-GUARDADAS:])
    ruta = os.path.join(ESTADO, "charla-vista.json")
    try:
        with open("%s.%d.tmp" % (ruta, os.getpid()), "w", encoding="utf-8") as f:
            json.dump(vistas, f)
        os.replace("%s.%d.tmp" % (ruta, os.getpid()), ruta)
    except OSError:
        pass
    return "\n".join(L)


def main():
    """El gancho: Claude Code le pasa por la entrada {session_id, prompt…} y lo que se imprime llega a la sesión."""
    if os.environ.get("URSA_AUTOMATICA"):        # las tareas automáticas y el propio chat, no
        return 0
    try:
        quien = str(json.loads(sys.stdin.read() or "{}").get("session_id") or "")
    except (ValueError, AttributeError):
        quien = ""
    if re.fullmatch(r"[\w-]{8,64}", quien):
        s = lo_nuevo(quien, datetime.now())
        if s:
            print(s)
    return 0


if __name__ == "__main__":
    sys.exit(main())
