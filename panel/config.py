#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
config.py — quién usa UrsaOS y cómo son sus carpetas (24 dic 2026). Todo lo personal vive en un solo fichero, `ursaos.json`;
en el código no hay nombres, rutas ni temas de nadie.

  ursaos.json            en la carpeta de UrsaOS (o donde diga URSA_CONFIG). Lo escribe el instalador; se puede tocar a mano.
  ursaos.example.json    uno de ejemplo, con cada campo.
  python3 panel/config.py            → cómo se ha leído, y qué no se ha entendido
  python3 panel/config.py --rutas    → las carpetas, para los scripts
  python3 panel/config.py --tareas   → lo que necesitan las tareas (automaticas/lib.sh), como variables de zsh

Si falta el fichero, o un campo viene mal, se usa lo de por defecto y se apunta en AVISOS: UrsaOS arranca siempre.
"""
import json
import os
import re
import shutil
import sys
import unicodedata

import perfiles

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FICHERO = os.environ.get("URSA_CONFIG") or os.path.join(URSA, "ursaos.json")
SALAS = ("recepcion", "biblioteca", "gimnasio", "enfermeria", "banco", "despacho", "garaje", "salon", "taller", "oficina")      # las que sabe dibujar la app (salas.swift)
TIPOS = ("clase", "uni", "personal", "familia", "festivo")
PRIVACIDAD = ("normal", "discreta", "privada")

DEFECTO = {
    "nombre": "",
    "sobre": "",                    # una línea: a qué se dedica. Es lo que Claude sabe de esa persona
    "raiz": "~/dev",                # la carpeta que lo contiene todo
    "repositorio": "github.com/juliangzmarcos/ursa-os",              # github.com/quien/que: el buzón abre ahí las sugerencias
    "perfiles": [],                 # para qué lo quiere: "estudiante", "desarrollador"… (las carpetas de instalar/perfiles). De ahí salen sus skills y sus primeros pasos
    "instalado": "",                # cuándo pasó el instalador: con eso la app sabe si enseñar los primeros pasos
    # Carpetas, contando desde la raíz. Vacío: eso no se usa y no sale
    "organizador": "organizer",
    "estudios": "",
    "personal": "personal",
    "proyectos": "projects",
    "dudas": "sandbox/questions",
    "tareas": "TASKS.md",
    "captura": "CAPTURE.md",
    "ideas": "",
    "promesas": "",
    "diario": "personal/diary",
    "claude": "",                   # dónde está el programa de Claude Code, si no es uno de los sitios de siempre. Lo apunta el instalador
    "pista_voz": "",                # una frase con las palabras raras que suelas decir, para que las notas de voz salgan bien
    "transcriptor": "",             # el python de un entorno con mlx-whisper, para las notas de voz
    "clases": {},                   # apuntes con un botón (clases.py): {"transcriptor": carpeta, "orden": programa que pasa un audio a texto, "sin_audio": fichero}
    "tiempo": {},                   # {"ciudad", "lat", "lon", "zona"}: del centro de la ciudad, nunca de casa
    "fuera": "trip|travel|✈️|🚆",         # si sale en algo de todo el día, está fuera: no se enseña el tiempo de casa
    "calendarios": {},              # de Apple, qué es cada uno: {"Clases": "clase", "Trabajo": "personal"…}. Tipos: clase, uni, personal, familia, festivo. Los que no estén, personal
    "calendarios_cambiar": [],      # en cuáles puede apuntar y mover cosas (con tu «Sí»). El primero, el de siempre; vacío, en ninguno
    "listas": ["Reminders"],    # las de Recordatorios donde puede apuntar. La primera, la de siempre
    "listas_fuera": ["Reminders"],      # las que van con TAREAS.md y no con los estudios
    "cuatrimestre": "",             # dentro de «estudios», la carpeta de lo de ahora: "curso-1/cuatri-1"
    "asignaturas": [],              # [["algebra", "Álgebra", ["algebra", "matrices"]], …]: carpeta, nombre y cómo se la reconoce en un título
    "colores": [],                  # de qué color va cada asignatura: sus carpetas, por orden de los cinco que tiene cada mundo. Vacío, el orden de «asignaturas»
    "ingles": "",                   # tu nivel, para practicarlo en la conversación de la app. Vacío: no sale
    "campus": "",                   # cómo se llama el campus virtual, si Claude sabe mirarlo (una skill «inventario» en estudios)
    "deporte": ["championship", "tournament", "competition"],
    "estudios_nombre": "Uni",       # cómo llamarlo en el móvil
    "areas": [{"nombre": "organizer", "emoji": "🧭", "carpeta": "organizer", "para": "getting organized, telling me something, or if you don’t know where it goes", "sala": "recepcion",
               "palabras": "organi[sz]|plan(?:s|n|\\b)|schedule|agenda|calendar|remind|my day|the week|timetable|appointment|meet(?:ing|\\b)", "ejemplos": ["What do I do this afternoon?"]}],
    "ocultas": ["personal/diary"],  # además de las áreas privadas: ni se miran ni se buscan
    "delicado": "",                 # palabras que no salen por Telegram, como expresión regular
    "correo": {},                   # para la tarea del correo: {"cual": "UNI" (cómo llamarlo), "busca": "qué te importa", "urgente_de": "uni.es" (solo de ahí puede ser urgente)}
    "emojis": {},                   # para carpetas que no son un área: {"mi-proyecto": "🚀"}
    "accesos": [],                  # los botones de «Abrir Claude en…». Vacío: las primeras áreas
    "noticias": {"fuentes": [], "temas": [], "anda": {}},      # vacío: los de por defecto (noticias.py)
}
AVISOS = []


def sin_tildes(s):
    return "".join(c for c in unicodedata.normalize("NFD", str(s)) if not unicodedata.combining(c)).lower()


def claves(nombre, otras=()):
    """Las palabras que distinguen una asignatura: «Historia del Arte» → historia, arte. Si las comparte todas con otra («Cálculo I» y
    «Cálculo II»), su nombre entero."""
    def palabras(n):
        return [p for p in re.findall(r"[a-z0-9]+", sin_tildes(n)) if len(p) > 3 and p not in ("with", "from", "about", "introduction", "general", "basic")]
    ajenas = {p for o in otras for p in palabras(o)}
    return [p for p in palabras(nombre) if p not in ajenas][:3] or [sin_tildes(nombre)]


def regex(x, donde=""):
    """Palabras (lista) o una expresión ya escrita. Si está mal escrita, se toma al pie de la letra."""
    if isinstance(x, (list, tuple)):
        return "|".join(re.escape(sin_tildes(p).strip()) for p in x if str(p).strip())
    try:
        re.compile(str(x or ""))
        return str(x or "")
    except re.error as e:
        AVISOS.append("%s: “%s” isn’t a valid pattern (%s); it’s searched for as it is" % (donde or "palabras", str(x)[:40], e))
        return re.escape(str(x))


def carpeta_limpia(c, donde):
    """Una carpeta o un fichero dentro de la raíz: relativo y sin salirse. Si no, vacío."""
    c = str(c or "").strip()
    if not c:
        return ""
    if c.startswith(("/", "~")) or os.path.normpath(c).split(os.sep)[0] in ("..", "."):
        AVISOS.append("%s: “%s” has to be a folder inside the root; it isn’t used" % (donde, c))
        return ""
    return os.path.normpath(c).replace(os.sep, "/")


def _area(a, i):
    if not isinstance(a, dict) or not str(a.get("nombre") or "").strip():
        AVISOS.append("areas: number %d has no name; skipped" % (i + 1))
        return None
    n = str(a["nombre"]).strip()
    c = carpeta_limpia(a.get("carpeta") or n, "area %s" % n)
    if not c:
        return None
    priv = a.get("privacidad") or "normal"
    if priv not in PRIVACIDAD:      # ante la duda, lo que menos enseña
        AVISOS.append("area %s: there’s no “%s” privacy; it stays private" % (n, priv))
        priv = "privada"
    sala = a.get("sala") or ""
    if sala and sala not in SALAS:
        AVISOS.append("area %s: there’s no “%s” room" % (n, sala))
        sala = ""
    return {"nombre": n, "letrero": str(a.get("letrero") or n[:1].upper() + n[1:]), "emoji": str(a.get("emoji") or "📁")[:8], "carpeta": c, "para": str(a.get("para") or ""),
            "palabras": regex(a.get("palabras") or [n], "area %s" % n), "sala": sala, "privacidad": priv, "telegram": bool(a.get("telegram", priv != "privada")) and priv != "privada",
            "ejemplos": [str(e) for e in a.get("ejemplos") or []][:3]}


def leer(ruta=None):
    """La configuración, con lo de por defecto donde falte. Nunca falla."""
    del AVISOS[:]
    ruta, d = ruta or FICHERO, {}
    try:
        with open(ruta, encoding="utf-8") as f:
            d = json.load(f)
        if not isinstance(d, dict):
            raise ValueError("it isn’t an object")
    except FileNotFoundError:
        AVISOS.append("there’s no %s: UrsaOS runs with the defaults (the installer writes it)" % os.path.basename(ruta))
    except (OSError, ValueError) as e:
        d = {}
        AVISOS.append("%s: it can’t be read (%s); running with the defaults" % (os.path.basename(ruta), e))
    out = {}
    for k, v in DEFECTO.items():
        x = d.get(k, v)
        if type(x) is not type(v):
            AVISOS.append("%s: it should be %s" % (k, {str: "a text", list: "a list", dict: "an object"}[type(v)]))
            x = v
        out[k] = x
    for k in ("organizador", "estudios", "personal", "proyectos", "dudas", "tareas", "captura", "ideas", "promesas", "diario"):
        out[k] = carpeta_limpia(out[k], k)
    out["fuera"], out["delicado"] = regex(out["fuera"], "fuera"), regex(out["delicado"], "delicado")
    out["raiz"] = os.path.abspath(os.path.expanduser(out["raiz"] or "~/dev"))
    out["asignaturas"] = [(str(a[0]), str(a[1]), tuple(sin_tildes(k) for k in a[2])) for a in out["asignaturas"] if isinstance(a, list) and len(a) == 3 and isinstance(a[2], list)]
    out["areas"] = [a for a in (_area(a, i) for i, a in enumerate(out["areas"])) if a]
    out["ocultas"] = [c for c in (carpeta_limpia(c, "ocultas") for c in out["ocultas"]) if c]
    if out["repositorio"] and not re.fullmatch(r"(?:https://)?github\.com/[\w.-]+/[\w.-]+/?", out["repositorio"]):
        AVISOS.append("repositorio: it has to be github.com/who/what")
        out["repositorio"] = ""
    out["calendarios"] = {str(k): v if v in TIPOS else "personal" for k, v in out["calendarios"].items()}
    for k in ("calendarios_cambiar", "listas", "listas_fuera"):
        out[k] = [str(x) for x in out[k] if str(x).strip()]
    out["listas"] = out["listas"] or ["Reminders"]
    t = out["tiempo"]
    if t and not all(isinstance(t.get(k), (int, float)) for k in ("lat", "lon")):
        AVISOS.append("tiempo: “lat” and “lon” are missing")
        out["tiempo"] = {}
    return out


C = leer()
RAIZ, NOMBRE, AREAS = C["raiz"], C["nombre"], C["areas"]


def en(que, *mas):
    """La ruta de una de sus carpetas. Si no la usa, una que no existe: así quien la lea no encuentra nada, y no hay que preguntarlo cada vez."""
    return os.path.join(RAIZ, C[que] or ".sin-" + que, *mas)


def area_de_estudios():
    """Cómo se llama en las cuentas de sesiones.py: la última parte de su carpeta."""
    return C["estudios"].split("/")[-1]


def privadas():
    """Las carpetas que no se miran nunca."""
    return tuple(a["carpeta"] for a in AREAS if a["privacidad"] == "privada") + tuple(C["ocultas"])


def discretas():
    """De estas sale el área, pero ni título ni detalle."""
    return tuple(a["carpeta"] for a in AREAS if a["privacidad"] == "discreta")


def calladas():
    """Los nombres de las áreas que no salen por Telegram."""
    return tuple(a["nombre"] for a in AREAS if not a["telegram"])


def claude():
    """El programa de Claude Code, esté donde esté. Lo que enciende una app no lleva el PATH de la terminal: se mira en los sitios de siempre."""
    if os.environ.get("URSA_CLAUDE"):
        return os.environ["URSA_CLAUDE"]
    casa = os.path.expanduser("~")
    for p in (os.path.expanduser(C["claude"]), "/opt/homebrew/bin/claude", "/usr/local/bin/claude", casa + "/.local/bin/claude", casa + "/.claude/local/claude"):
        if p and os.access(p, os.X_OK) and os.path.isfile(p):
            return p
    return shutil.which("claude") or "claude"


# Si Claude se instaló con npm necesita encontrar `node`, que está a su lado, y sin el PATH de la terminal no lo ve
if os.path.isabs(claude()) and os.path.dirname(claude()) not in os.environ.get("PATH", "").split(":"):
    os.environ["PATH"] = os.environ.get("PATH", "/usr/bin:/bin") + ":" + os.path.dirname(claude())


def para_tareas():
    """{variable: valor} para automaticas/lib.sh. Lo que no hay, vacío."""
    co = {k: v for k, v in C["correo"].items() if isinstance(v, str)}
    si = lambda que: en(que) if C[que] else ""      # noqa: E731
    return {"NOMBRE": quien("the person who uses this Mac"), "RAIZ": RAIZ, "ORGANIZADOR": en("organizador"), "ESTUDIOS": si("estudios"), "DIARIO": si("diario"), "CLAUDE": claude(),
            "VEDADO": "\n".join(os.path.join(RAIZ, c) for c in dict.fromkeys(privadas() + ((C["diario"],) if C["diario"] else ()))),      # una por línea: lib.sh se lo prohíbe a Claude
            "PRIVADO": os.path.join(RAIZ, os.path.dirname(C["promesas"])) if C["promesas"] else "", "ZONA": str(C["tiempo"].get("zona") or "").split("/")[-1].replace("_", " "),
            "CORREO": co.get("cual", ""), "CORREO_BUSCA": co.get("busca") or "a date that moves, an appointment, a deadline, or someone asking you for something that can’t wait",
            "CORREO_URGENTE": co.get("urgente_de", ""), "CORREO_OTRO": co.get("conector", "")}


def quien(si_no="the person"):
    """Cómo se la nombra a Claude."""
    return NOMBRE or si_no


def quien_es():
    """Con su línea: «Ada (estudia Física)»."""
    return quien() + (" (%s)" % C["sobre"] if C["sobre"] else "")


def sobran():
    """Los botones que a esta persona no le dicen nada: los de algo que no tiene en ursaos.json."""
    uni = ["universidad", "apuntes", "estudiar", "en-clase", "examen-repasar", "examen-simulacro", "repasar-tipo", "nota-nueva", "plazo"]
    faltan = [("estudios", uni), ("promesas", ["mente", "promesa"]), ("personal", ["personal", "diario"]), ("proyectos", ["nuevo-proyecto"]), ("dudas", ["duda"]), ("campus", ["inventario"]), ("transcriptor", ["notas-de-voz"])]
    return [b for k, botones in faltan if not C[k] for b in botones]


def para_app():
    """Lo que la app necesita saber de quien la usa. Va en estado.json, así que no lleva nada más que esto."""
    t = C["tiempo"]
    accesos = C["accesos"] or [{"icono": a["emoji"], "texto": a["letrero"], "nombre": "area", "area": a["nombre"], "carpeta": a["carpeta"]} for a in AREAS if a["carpeta"] != C["organizador"]][:5] + \
        ([{"icono": "💬", "texto": "Quick question", "nombre": "duda", "carpeta": C["dudas"]}] if C["dudas"] else [])
    return {"nombre": NOMBRE, "hay": bool(NOMBRE or C["areas"] != DEFECTO["areas"]), "raiz": RAIZ, "estudios": C["estudios"], "estudios_nombre": C["estudios_nombre"], "organizador": C["organizador"], "personal": C["personal"], "proyectos": C["proyectos"],
            "dudas": C["dudas"], "claves": {c: k for c, _, k in C["asignaturas"]}, "colores": C["colores"], "calendarios": C["calendarios_cambiar"], "fuera": C["fuera"], "tiempo": {k: t[k] for k in ("ciudad", "lat", "lon", "zona") if k in t}, "accesos": accesos, "repositorio": C["repositorio"],
            "promesas": os.path.dirname(C["promesas"]) if C["promesas"] else "", "campus": C["campus"], "ingles": bool(C["ingles"]), "sin": sobran(),
            "instalado": C["instalado"], "empezar": perfiles.empezar(C["perfiles"], {k: C[k] for k in ("organizador", "estudios", "proyectos")}) if C["instalado"] else []}


if __name__ == "__main__":
    if "--tareas" in sys.argv:
        import shlex
        for k, v in para_tareas().items():
            print("%s=%s" % (k, shlex.quote(v)))
        sys.exit(0)
    if "--rutas" in sys.argv:
        for k in ("raiz", "organizador", "estudios", "personal", "proyectos", "tareas"):
            print("%s=%s" % (k, RAIZ if k == "raiz" else en(k)))
        sys.exit(0)
    print("%s · %s · %s" % (os.path.basename(FICHERO), NOMBRE or "(no name)", RAIZ))
    for a in AREAS:
        print("  %s %-16s %-24s %-11s %s%s" % (a["emoji"], a["nombre"], a["carpeta"], a["sala"] or "(from its name)", a["privacidad"], "" if os.path.isdir(os.path.join(RAIZ, a["carpeta"])) else "   ⚠️ the folder doesn’t exist"))
    for x in AVISOS:
        print("⚠️ " + x)
    sys.exit(1 if AVISOS else 0)
