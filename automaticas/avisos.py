#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
avisos.py — lo que UrsaOS dice cuando algo va mal, y con qué palabras (23 dic).

Antes salían con el icono de Editor de Scripts, con el texto técnico del verificador y como recordatorios: no los
entendía y no los miraba. Decidido con él el 23 dic: por Telegram, nada de Recordatorios, y solo tres cosas: el correo
urgente, el Cierre del día y «algo se ha roto y tienes que hacer X». Lo demás se queda en el panel, para Claude.

  python3 avisos.py mandar <tipo> <título> <texto>    → a Telegram y a la app (estado/avisos.json)
  python3 avisos.py latido <latido.json>              → de lo que encontró el latido, solo lo que tiene que hacer él

La app de UrsaOS mira estado/avisos.json y enseña lo nuevo con su icono.
"""
import fcntl
import html
import json
import os
import re
import subprocess
import sys
from datetime import date, datetime

AQUI = os.path.dirname(os.path.abspath(__file__))
ESTADO = os.environ.get("URSA_ESTADO", os.path.join(os.path.dirname(AQUI), "estado"))
sys.path.insert(0, AQUI)
import telegram   # noqa: E402

APP = os.path.expanduser("~/Applications/UrsaOS.app/Contents/MacOS/UrsaOS")
GUARDA = 40          # avisos que se quedan en la lista
A_LA_VEZ = 2         # del latido, como mucho; el resto, mañana si siguen ahí
PERMISOS = "System Settings → Privacy & Security → Calendars and Reminders: turn on everything that starts with “ursaos”."
CLAUDE = "Open Claude in <b>ursa-os</b> and say: “%s”. I’ll take it from there."

# (cómo empieza lo que dice el verificador, días seguidos que tiene que durar, título, qué pasa y qué hace él)
# Lo que no sale aquí (nombres de ficheros, git, buzones, pruebas, código viejo…) no le llega nunca.
REGLAS = [
    (r"claude in the terminal: not signed|your account, in claude code: ", 0, "🔑 Claude has signed out",
     "Until you sign in, I won’t check your email or get your day ready. Open the Terminal, type <code>claude auth login</code> and sign in with your account."),
    (r"permissions: (?!not yet)", 0, "🔒 I can’t see your calendar", PERMISOS),
    (r"data: .*(calendar|reminders) permission denied", 1, "🔒 I can’t see your calendar", PERMISOS),   # de un día, falsa alarma (15 dic)
    (r".*watch out!", 0, "🚨 Your panel could be visible from outside the Mac", CLAUDE % "check the security warning"),
    (r"telegram bot: installed, but|telegram: missing", 0, "🤖 The bot isn’t answering", CLAUDE % "the bot isn’t answering"),
    (r"not answering · open ursaos|panel: installed, but stopped|data: the panel hasn|it.s running: |the panel answers: ", 0, "🖥️ UrsaOS has stopped", "Open it again. If it’s still the same, " + CLAUDE[0].lower() + CLAUDE[1:] % "UrsaOS has stopped"),
    (r"telegram works: ", 0, "🤖 The bot isn’t answering", CLAUDE % "the bot isn’t answering"),
    (r"everything reads without errors: |the data is up to date: ", 2, "🧩 Something in the panel hasn’t updated for days", CLAUDE % "fix the panel’s data"),
    (r"email: (it failed last time|hasn)", 2, "✉️ I haven’t been able to check your email for days", "Take a look yourself, just in case. " + CLAUDE % "fix the email"),
    (r"summary: (it failed last time|hasn)", 2, "☀️ I haven’t been able to send you the summary for days", CLAUDE % "fix the summary"),
    (r"(draft|review): (it failed last time|hasn)", 2, "📋 I haven’t been able to get your day ready for days", CLAUDE % "fix the draft"),
    (r"data: blocks with errors|old data", 2, "🧩 Something in the panel hasn’t updated for days", CLAUDE % "fix the panel’s data"),
]


def leer(nombre, por_defecto):
    try:
        with open(os.path.join(ESTADO, nombre), encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, type(por_defecto)) else por_defecto
    except (OSError, ValueError):
        return por_defecto


def guardar(nombre, d):
    ruta = os.path.join(ESTADO, nombre)
    with open(ruta + ".tmp", "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    os.replace(ruta + ".tmp", ruta)


def plano(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s))


def apuntar(tipo, titulo, texto, t=None):
    """En la lista que mira la app. Con cerrojo: dos tareas pueden avisar a la vez."""
    t = t or datetime.now()
    os.makedirs(ESTADO, exist_ok=True)
    with open(os.path.join(ESTADO, ".avisos.lock"), "a") as c:
        fcntl.flock(c, fcntl.LOCK_EX)
        lista = leer("avisos.json", [])
        n = max([x.get("id", 0) for x in lista if isinstance(x, dict)] or [0]) + 1
        guardar("avisos.json", (lista + [{"id": n, "cuando": t.strftime("%Y-%m-%d %H:%M"), "tipo": tipo,
                                          "titulo": plano(titulo), "texto": plano(texto)}])[-GUARDA:])
    return n


def app_abierta():
    """La instalada, por su ruta: la de pruebas y la del simulador se llaman igual. Con -a, que quien pregunta cuelga de ella y pgrep se salta a los suyos."""
    return subprocess.run(["pgrep", "-aqf", "^%s( |$)" % APP]).returncode == 0


def en_el_mac(titulo, texto):
    """Lo de antes, solo por si no hay ni Telegram ni app: mejor feo que perdido."""
    subprocess.run(["osascript", "-e", "on run argv", "-e",
                    'display notification (item 2 of argv) with title "UrsaOS" subtitle (item 1 of argv) sound name "Glass"',
                    "-e", "end run", "--", plano(titulo), plano(texto)], capture_output=True)


def mandar(tipo, titulo, texto):
    """`titulo` y `texto`, en HTML de Telegram. Devuelve por dónde ha salido."""
    apuntar(tipo, titulo, texto)
    try:
        telegram.enviar("<b>%s</b>\n%s" % (titulo, texto))
        return "Telegram"
    except Exception as ex:      # sin red, sin token… el aviso no se pierde
        if app_abierta():
            return "only in the app (%s)" % str(ex)[:80]
        en_el_mac(titulo, texto)
        return "only on the Mac (%s)" % str(ex)[:80]


def del_latido(lista, hoy, vistos, sesion_avisada=False):
    """(lo que hay que decirle, lo visto al día). `vistos`: {título: {desde, avisado}}; lo que se arregla, se olvida."""
    ahora, decir = {}, []
    for linea in lista:
        for patron, dias, titulo, texto in REGLAS:
            if re.match(patron, linea.strip(), re.I):
                if titulo in ahora:
                    break
                v = dict(vistos.get(titulo) or {"desde": hoy.isoformat(), "avisado": ""})
                ahora[titulo] = v
                if "🔑" in titulo and sesion_avisada:      # ya se lo dijo la tarea que falló
                    v["avisado"] = v["avisado"] or hoy.isoformat()
                if not v["avisado"] and (hoy - date.fromisoformat(v["desde"])).days >= dias and len(decir) < A_LA_VEZ:
                    v["avisado"] = hoy.isoformat()
                    decir.append((titulo, texto))
                break
    return decir, ahora


def latido(ruta):
    with open(ruta, encoding="utf-8") as f:
        lista = json.load(f).get("avisos", [])
    try:
        with open(os.path.join(ESTADO, "aviso-sesion.txt")) as f:
            ya = f.read().strip() == date.today().isoformat()
    except OSError:
        ya = False
    decir, vistos = del_latido(lista, date.today(), leer("avisos-vistos.json", {}), ya)
    guardar("avisos-vistos.json", vistos)
    for titulo, texto in decir:
        mandar("roto", titulo, texto)
    return "%d for them, out of %d" % (len(decir), len(lista))


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) == 4 and a[0] == "mandar":
        print(mandar(a[1], html.escape(a[2], quote=False), html.escape(a[3], quote=False)))
    elif a == ["mandar", "sesion"]:
        print(mandar("roto", REGLAS[0][2], REGLAS[0][3]))
    elif len(a) == 2 and a[0] == "latido":
        print(latido(a[1]))
    else:
        print(__doc__)
        sys.exit(2)
