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
    "organizar": (nucleo.ORGANIZADOR, "Vamos a organizarnos (skill organizar)."),
    "apuntes": (nucleo.UNI, "Quiero hacer los apuntes de {asig} (skill apuntes-de-clase)."),
    "estudiar": (nucleo.UNI, "Quiero estudiar {asig} (skill estudiar)."),
    "inventario": (nucleo.UNI, "Pasa inventario de " + (config.C["campus"] or "el campus virtual") + " (skill inventario)."),
    "notas-de-voz": (nucleo.UNI, "Mira mis notas de voz: qué grabaciones hay y de qué clase es cada una, "
                          "búscalas en el Escritorio, Descargas y entrada/, conviértelas, renómbralas "
                          "(AAAA-MM-DD-asignatura) y déjalas en los audios del transcriptor. No transcribas "
                          "nada: eso lo lanzo yo (skills organizar § 4 y transcribir § 1)."),
    "en-clase": (nucleo.UNI, "Estoy en clase de {asig}: sin check-in, ayúdame a tomar notas."),
    "examen-repasar": (nucleo.UNI, "Modo examen: repasemos {asig} para el {examen} ({cuando}) (skill estudiar)."),
    "examen-simulacro": (nucleo.UNI, "Hazme un simulacro del {examen} de {asig}, con preguntas tipo examen "
                              "(skill preparar-examen § 4)."),
    "plazo": (nucleo.UNI, "Cuéntame lo de «{texto}» (está en RECORDATORIOS.md) y qué me toca hacer."),
    "colocar": (nucleo.ORGANIZADOR, "Colocamos juntos lo que se quedó sin hacer (tareas con fecha pasada en "
                     + corta(nucleo.RUTAS["recordatorios"]) + "), sin agobios (skill organizar)."),
    "nota-nueva": (nucleo.UNI, "Quiero apuntar una nota de {asig} en la sección «Notas» de su README "
                        "(una tabla «Parte | Peso | Nota | Mínimo», con una fila por parte: de ahí sale qué necesito en lo que falta)."),
    # El Cierre del día (11 oct) sustituye a «Preparar mañana»: lo hecho, la promesa, cómo ha ido y mañana.
    "cierre": (nucleo.ORGANIZADOR, "Cierre del día (skill cierre-del-dia): lo que he hecho hoy, mi promesa, cómo ha ido y "
                    "mañana. Pregúntame antes de colocar nada."),
    "mente": (MENTE, None),
    "promesa": (MENTE, "Quiero hacerme una promesa para hoy: ayúdame a que sea pequeña, concreta y con hora "
                       "(reglas en CLAUDE.md)."),
    # En el organizador para verlo todo (uni, lo de fuera, proyectos, captura; hasta el 24 nov, en ~/dev). Si cambia algo, con las reglas de la
    # carpeta que toque, y sin dejar nada en la raíz de ~/dev, que se quiere limpia (11 oct).
    "que-hago": (nucleo.ORGANIZADOR, "¿Qué hago ahora? Mira el estado del panel en " + PLAN_URSA + "/panel/cache/estado.json "
                      "(la uni, lo de fuera de la uni, los proyectos y la captura) y mi promesa de hoy "
                      "(" + corta(nucleo.RUTAS["promesas"]) + "), y dímelo en corto: si la promesa está por hacer, "
                      "tenla en cuenta. Si hay que "
                      "cambiar algo, antes lee el CLAUDE.md de la carpeta que toque (universidad, personal…) y "
                      "sigue sus reglas, sobre todo la de cambiar a la vez el original y su espejo de Apple. "
                      "No crees ficheros en la raíz de " + corta(nucleo.DEV) + ": cada cosa, en su carpeta."),
    # Lo que propone panel/repasar.py (22 dic): un solo tipo de ejercicio, con su teoría antes (como quiere él desde el 10 oct)
    "repasar-tipo": (nucleo.UNI, "Vamos a estudiar {asig} (skill estudiar): el tipo de ejercicio «{texto}». Primero la teoría que "
                          "necesita, corta, y luego un ejercicio que intento yo. Si hay plan de examen vigente, míralo antes."),
    "diario": (PERSONAL, "Diario de hoy (skill diario): tres preguntas cortas y lo guardas en "
                         + corta(nucleo.RUTAS["diario"]) + "/{hoy}.md. Sin sermones."),
    "nuevo-proyecto": (PROYECTOS, "Vamos a empezar un proyecto nuevo{idea} (skill nuevo-proyecto)."),
    "duda": (DUDAS, None),
    "personal": (PERSONAL, None),
    "ursa": (nucleo.URSA, None),
    "latido": (nucleo.URSA, "El latido de esta mañana ha encontrado cosas que mirar (estado/latido.json). Cuéntame "
                     "qué pasa y cómo lo arreglarías, y pregúntame antes de cambiar nada."),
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
        plantilla = plantilla.replace(" de {asig}", "").replace("{asig}", "una asignatura")
    limpio = lambda s, n: re.sub(r"\s+", " ", str(s or ""))[:n].strip()
    valores = {"asig": nombre_asig or "", "texto": limpio(p.get("texto"), 400),
               "examen": limpio(p.get("examen"), 90), "cuando": limpio(p.get("cuando"), 30),
               "hoy": nucleo.ahora().date().isoformat(),
               "idea": (": «%s»" % limpio(p.get("texto"), 120)) if p.get("texto") else ""}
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
            return False, "esa sesión ya no está abierta"
        if os.environ.get("URSA_NO_LANZAR"):
            return True, enlace
        ok = subprocess.run(["open"] + (["-g"] if lejos else []) + [enlace], capture_output=True).returncode == 0
        return ok, ("remoto" if lejos else "sesion") if ok else "la app de Claude no responde"
    if nombre == "apuntes-clase":    # el botón de los apuntes: le dice qué hay ya de esa clase (24 dic)
        msg = clases.encargo(str(p.get("id", "")), nucleo.ahora())
        if not msg:
            return False, "no sé qué clase es esa"
        carpeta = nucleo.UNI
    elif nombre not in ACCIONES:
        return False, "acción desconocida"
    elif nombre == "proyecto":
        if p.get("ruta") not in repos:
            return False, "no es uno de tus proyectos"
        carpeta, msg = os.path.join(nucleo.DEV, p["ruta"]), None
    elif nombre == "area":
        area = next((a for a in config.AREAS if a["nombre"] == p.get("area")), None)
        if not area:
            return False, "no conozco esa área"
        carpeta, msg = os.path.join(nucleo.DEV, area["carpeta"]), None
    else:
        carpeta, msg = texto_de_accion(nombre, p)
    os.makedirs(carpeta, exist_ok=True) if carpeta == DUDAS else None
    if not os.path.isdir(carpeta):
        return False, "no existe la carpeta " + carpeta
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
        return True, "remoto: cd %s && %s" % (shlex.quote(carpeta), orden)
    with open(fichero, "w", encoding="utf-8") as f:
        f.write("#!/bin/zsh -l\n# Lanzado desde el panel de UrsaOS\ncd %s || exit 1\n%s\n" % (shlex.quote(carpeta), orden))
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
