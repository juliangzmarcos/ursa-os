# -*- coding: utf-8 -*-
"""
acciones.py — los botones que abren Claude, en su carpeta y con el primer mensaje escrito (sin enviar).

🔒 El panel no manda comandos: manda el NOMBRE de una acción de la lista cerrada `ACCIONES`. Claude se abre en la app con un enlace claude://
(el texto va codificado y la app pide confirmar la carpeta); si la app no responde, en la Terminal, con shlex.quote.
"""
import json
import os
import re
import secrets
import shlex
import subprocess
import threading
import time
from datetime import datetime
from urllib.parse import quote, urlencode

import clases
import config
import nucleo
import sesiones

LANZADORES = os.path.join(nucleo.CACHE, "lanzadores")
PERSONAL = config.en("personal")
MENTE = os.path.dirname(config.en("promesas"))   # privada: el panel solo abre Claude ahí
PROYECTOS = config.en("proyectos")
DUDAS = config.en("dudas")


corta = nucleo.corta
PLAN_URSA = corta(nucleo.URSA)


def ruta_claude():
    try:
        r = subprocess.run(["/bin/zsh", "-lc", "command -v claude"], capture_output=True, text=True, timeout=10)
        p = r.stdout.strip().splitlines()[-1] if r.stdout.strip() else ""
        return p if p.startswith("/") else "claude"
    except (OSError, subprocess.SubprocessError, IndexError):
        return "claude"


CLAUDE = ruta_claude()

# nombre → (carpeta donde se abre Claude, primer mensaje o None). {asig}, {texto}, {examen},
# {cuando} y {hoy} se rellenan con lo que mande el panel, ya comprobado.
ACCIONES = {
    # El organizador general vive en ~/dev/organizador desde el 24 nov: organizar, colocar, el cierre y
    # «¿qué hago ahora?» se abren allí. Lo de estudiar y las asignaturas sigue en universidad.
    # El 🧭 y el 🗂️ van a la sesión de siempre (lanzar); el mensaje del 🗂️, solo si no se encuentra.
    "organizador": (nucleo.ORGANIZADOR, None),
    "universidad": (nucleo.UNI, None),
    "organizar": (nucleo.ORGANIZADOR, "Let’s get organized (skill organize)."),
    "apuntes": (nucleo.UNI, "I want to write up my notes for {asig} (skill class-notes)."),
    "estudiar": (nucleo.UNI, "I want to study {asig} (skill study)."),
    "inventario": (nucleo.UNI, "Take stock of " + (config.C["campus"] or "the virtual campus") + " (skill inventory)."),
    "notas-de-voz": (nucleo.UNI, "Look at my voice memos: which recordings there are and which class each one is from, "
                          "find them on the Desktop, in Downloads and in inbox/, convert them, rename them "
                          "(YYYY-MM-DD-subject) and leave them in the transcriber’s audio folder. Don’t transcribe "
                          "anything: I start that myself (skills organize § 4 and transcribe § 1)."),
    "en-clase": (nucleo.UNI, "I’m in class for {asig}: no check-in, help me take notes."),
    "examen-repasar": (nucleo.UNI, "Exam mode: let’s review {asig} for “{examen}” ({cuando}) (skill study)."),
    "examen-simulacro": (nucleo.UNI, "Give me a mock exam for “{examen}”, {asig}, with exam-style questions "
                              "(skill prepare-exam § 4)."),
    "plazo": (nucleo.UNI, "Tell me about “{texto}” (it’s in DEADLINES.md) and what I have to do."),
    "colocar": (nucleo.ORGANIZADOR, "Let’s find a place together for what didn’t get done (tasks with a past date in "
                     + corta(nucleo.RUTAS["recordatorios"]) + "), no stress (skill organize)."),
    "nota-nueva": (nucleo.UNI, "I want to write down a mark for {asig} in the “Marks” section of its README "
                        "(a “Part | Weight | Mark | Minimum” table, one row per part: that’s where what I need in the rest comes from)."),
    # El Cierre del día (11 oct) sustituye a «Preparar mañana»: lo hecho, la promesa, cómo ha ido y mañana.
    "cierre": (nucleo.ORGANIZADOR, "End of the day (skill end-of-day): what I did today, my promise, how it went and "
                    "tomorrow. Ask me before you schedule anything."),
    "mente": (MENTE, None),
    "promesa": (MENTE, "I want to make myself a promise for today: help me keep it small, concrete and with a time "
                       "(rules in CLAUDE.md)."),
    # En el organizador para verlo todo (uni, lo de fuera, proyectos, captura; hasta el 24 nov, en ~/dev). Si cambia algo, con las reglas de la
    # carpeta que toque, y sin dejar nada en la raíz de ~/dev, que se quiere limpia (11 oct).
    "que-hago": (nucleo.ORGANIZADOR, "What do I do now? Look at the state of the panel in " + PLAN_URSA + "/panel/cache/estado.json "
                      "(my studies, everything else, the projects and the quick notes) and at today’s promise "
                      "(" + corta(nucleo.RUTAS["promesas"]) + "), and tell me in short: if the promise is still to do, "
                      "take it into account. If something has to "
                      "change, first read the CLAUDE.md of the folder it belongs to (studies, personal…) and "
                      "follow its rules, above all the one about changing the original and its Apple mirror at the same time. "
                      "Don’t create files at the top of " + corta(nucleo.DEV) + ": everything in its folder."),
    # Lo que propone panel/repasar.py (22 dic): un solo tipo de ejercicio, con su teoría antes (como quiere él desde el 10 oct)
    "repasar-tipo": (nucleo.UNI, "Let’s study {asig} (skill study): the exercise type “{texto}”. First the theory it "
                          "needs, short, and then an exercise I try myself. If there’s an exam plan running, look at it first."),
    "diario": (PERSONAL, "Today’s diary (skill diary): three short questions, and save it in "
                         + corta(nucleo.RUTAS["diario"]) + "/{hoy}.md. No lectures."),
    "nuevo-proyecto": (PROYECTOS, "Let’s start a new project{idea} (skill new-project)."),
    "duda": (DUDAS, None),
    "personal": (PERSONAL, None),
    "ursa": (nucleo.URSA, None),
    "latido": (nucleo.URSA, "This morning’s health check found things to look at (estado/latido.json). Tell me "
                     "what’s going on and how you’d fix it, and ask me before changing anything."),
    "area": (None, None),            # una de sus áreas (ursaos.json): la carpeta sale de ahí
    "proyecto": (None, None),        # la carpeta la pone el panel: uno de los repos de ~/dev (comprobado)
}


def sin_skills_que_no_tiene(texto, carpeta):
    """«Hazme los apuntes (skill apuntes-de-clase)»: si esa skill no está, el mensaje vale igual sin nombrarla (24 dic)."""
    def mirar(m):
        nombres = re.findall(r"[a-z]+(?:-[a-z]+)*", re.sub(r"^\(skills?|\bskills?\b|§ \d+", "", m.group(0)))
        sitios = [os.path.join(carpeta or "", ".claude", "skills"), os.path.expanduser("~/.claude/skills")]
        hay = any(os.path.isdir(os.path.join(s, n)) for s in sitios for n in nombres if len(n) > 2)
        return m.group(0) if hay else ""
    return re.sub(r" \(skills? [^)]*\)", mirar, texto)


def texto_de_accion(nombre, p):
    carpeta, plantilla = ACCIONES[nombre]
    if plantilla is None:
        return carpeta, None
    asig = p.get("asig") or ""
    nombre_asig = nucleo.ASIGNATURAS.get(asig)
    if "{asig}" in plantilla and not nombre_asig:
        plantilla = plantilla.replace(" for {asig}", "").replace("{asig}", "a subject")
    limpio = lambda s, n: re.sub(r"\s+", " ", str(s or ""))[:n].strip()
    valores = {"asig": nombre_asig or "", "texto": limpio(p.get("texto"), 400),
               "examen": limpio(p.get("examen"), 90), "cuando": limpio(p.get("cuando"), 30),
               "hoy": nucleo.ahora().date().isoformat(),
               "idea": (": “%s”" % limpio(p.get("texto"), 120)) if p.get("texto") else ""}
    msg = sin_skills_que_no_tiene(plantilla, carpeta)
    for k, v in valores.items():
        msg = msg.replace("{%s}" % k, v)
    return carpeta, msg


def enlace_app(carpeta, msg):
    """El enlace que abre una sesión nueva en la app de Claude (11 oct): en esa carpeta y con el mensaje
    ESCRITO EN LA CAJA, SIN ENVIAR, para poder cambiarlo antes (29 sep). La app pide
    confirmar la carpeta cada vez: lo hace siempre que se abre desde un enlace, y no se puede quitar."""
    q = {"folder": carpeta}
    if msg:
        q["q"] = msg
    return "claude://code/new?" + urlencode(q, quote_via=quote)


# El 🧭 (25 nov): abre la sesión larga del organizador, la de siempre, y no una nueva, para que no pierda lo que sabe.
# Su id lo escribe Claude en este fichero, sacado de la app (nunca a mano). URSA_SESION_ORGANIZADOR, para las pruebas.
SESION_ORGANIZADOR = os.environ.get("URSA_SESION_ORGANIZADOR", os.path.join(nucleo.ESTADO, "sesion-organizador.txt"))
ID_SESION = re.compile(r"local_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")


def enlace_organizador():
    """El enlace a la sesión de siempre del organizador, o None si el fichero falta o no trae un id (entonces el 🧭
    abre una sesión nueva en ~/dev/organizador, como antes del 25 nov)."""
    try:
        with open(SESION_ORGANIZADOR, encoding="utf-8") as f:
            sid = f.read().strip()
    except OSError:
        return None
    return "claude://claude.ai/epitaxy/" + sid if ID_SESION.fullmatch(sid) else None


_uso_cerrojo = threading.Lock()


def contar_uso(clave):
    """Suma una vez a ese botón en cache/uso.json (12 oct). Solo desde el panel de verdad: las pruebas del
    verificador llaman a lanzar() y no pasan por aquí. Si falla, no pasa nada: es solo para mirar."""
    ruta = os.path.join(nucleo.CACHE, "uso.json")
    with _uso_cerrojo:
        try:
            with open(ruta, encoding="utf-8") as f:
                u = json.load(f)
        except (OSError, ValueError):
            u = {"desde": datetime.now().strftime("%Y-%m-%d"), "veces": {}, "ultima": {}}
        u["veces"][clave] = u["veces"].get(clave, 0) + 1
        u.setdefault("ultima", {})[clave] = datetime.now().strftime("%Y-%m-%d %H:%M")
        try:
            os.makedirs(nucleo.CACHE, exist_ok=True)
            with open(ruta + ".tmp", "w", encoding="utf-8") as f:
                json.dump(u, f, ensure_ascii=False, indent=1)
            os.replace(ruta + ".tmp", ruta)
        except OSError:
            pass


def lanzar(nombre, p, lejos=False, repos=()):
    """Abre Claude en la app con enlace_app y, si la app no responde, en la Terminal como antes. Desde el iPhone
    (`lejos`), en la Terminal del Mac con control remoto: se sigue en la app de Claude del iPhone (12 oct).
    El 🧭, en la sesión de siempre del organizador (enlace_organizador, 25 nov); desde el iPhone, también. El 🗂️,
    igual desde el 29 nov : allí, sin mensaje, se le dice «organízame»;
    así no se abre un organizador aparte sin querer. `repos`, las carpetas de proyecto que se pueden abrir. Si no está la de siempre, los dos abren una nueva, como antes."""
    if nombre == "sesion":           # «Te espera» (22 dic): una sesión que ya existe, comprobada en las fichas de la app
        enlace = sesiones.enlace(str(p.get("ruta", "")))
        if not enlace:
            return False, "that session isn’t open any more"
        if os.environ.get("URSA_NO_LANZAR"):
            return True, enlace
        ok = subprocess.run(["open"] + (["-g"] if lejos else []) + [enlace], capture_output=True).returncode == 0
        return ok, ("remoto" if lejos else "sesion") if ok else "the Claude app isn’t answering"
    if nombre == "apuntes-clase":    # el botón de los apuntes: le dice qué hay ya de esa clase (24 dic)
        msg = clases.encargo(str(p.get("id", "")), nucleo.ahora())
        if not msg:
            return False, "I don’t know which class that is"
        carpeta = nucleo.UNI
    elif nombre not in ACCIONES:
        return False, "unknown action"
    elif nombre == "proyecto":
        if p.get("ruta") not in repos:
            return False, "that isn’t one of your projects"
        carpeta, msg = os.path.join(nucleo.DEV, p["ruta"]), None
    elif nombre == "area":
        area = next((a for a in config.AREAS if a["nombre"] == p.get("area")), None)
        if not area:
            return False, "I don’t know that area"
        carpeta, msg = os.path.join(nucleo.DEV, area["carpeta"]), None
    else:
        carpeta, msg = texto_de_accion(nombre, p)
    os.makedirs(carpeta, exist_ok=True) if carpeta == DUDAS else None
    if not os.path.isdir(carpeta):
        return False, "the folder doesn’t exist: " + carpeta
    sesion = enlace_organizador() if nombre in ("organizador", "organizar") else None
    if lejos and not sesion:
        return lanzar_en_terminal(nombre, carpeta, msg, remoto=True)
    enlace = sesion or enlace_app(carpeta, msg)
    if os.environ.get("URSA_NO_LANZAR"):              # para las pruebas: prepara el enlace y no abre nada
        return True, enlace
    # Desde el iPhone, la de siempre se abre en el Mac por detrás (-g) y se sigue con su control remoto
    if subprocess.run(["open"] + (["-g"] if lejos else []) + [enlace], capture_output=True).returncode == 0:
        return True, "remoto" if lejos else ("sesion" if sesion else "app")
    return lanzar_en_terminal(nombre, carpeta, msg, remoto=lejos)


def lanzar_en_terminal(nombre, carpeta, msg, remoto=False):
    """Lo de antes del 11 oct: un fichero .command que abre la Terminal (`open` no necesita permisos extra).
    `remoto`: con --remote-control y un nombre, para seguirla desde el iPhone; el mensaje se envía solo."""
    os.makedirs(LANZADORES, exist_ok=True)
    fichero = os.path.join(LANZADORES, "%s-%s-%s.command" % (datetime.now().strftime("%Y%m%d-%H%M%S"), nombre, secrets.token_hex(3)))
    orden = "exec %s" % shlex.quote(CLAUDE) + (" --remote-control %s" % shlex.quote("Panel · " + nombre) if remoto else "") \
        + ("" if msg is None else " " + shlex.quote(msg))
    if remoto and os.environ.get("URSA_NO_LANZAR"):   # para las pruebas: la orden, sin abrir nada
        return True, "remote: cd %s && %s" % (shlex.quote(carpeta), orden)
    with open(fichero, "w", encoding="utf-8") as f:
        f.write("#!/bin/zsh -l\n# Started from the UrsaOS panel\ncd %s || exit 1\n%s\n" % (shlex.quote(carpeta), orden))
    os.chmod(fichero, 0o700)
    for v in os.listdir(LANZADORES):      # los de otros días ya no hacen falta: la Terminal los lee al abrirse
        try:
            if time.time() - os.path.getmtime(os.path.join(LANZADORES, v)) > 86400:
                os.remove(os.path.join(LANZADORES, v))
        except OSError:
            pass
    # Desde el iPhone, la Terminal se abre por detrás (-g): no tapa lo que haya en la pantalla del Mac (12 oct)
    r = subprocess.run(["open"] + (["-g"] if remoto else []) + ["-a", "Terminal", fichero], capture_output=True, text=True)
    return r.returncode == 0, (r.stderr.strip() or ("remoto" if remoto else fichero))
