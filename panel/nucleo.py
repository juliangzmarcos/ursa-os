# -*- coding: utf-8 -*-
"""
nucleo.py — lo que usa todo el panel: dónde está cada cosa (RUTAS), leer ficheros y tablas de Markdown, fechas y textos, y qué es privado.

No sabe nada de exámenes ni de tareas, y solo depende de config.py: por eso lo puede usar cualquiera sin dar vueltas.
"""
import functools
import glob
import hashlib
import json
import os
import re
import subprocess
import sys
import unicodedata
from datetime import date, datetime, timedelta

import config

HOME = os.path.expanduser("~")
DEV = config.RAIZ
UNI = config.en("estudios")
CUATRI = os.path.normpath(os.path.join(UNI, *(config.C["cuatrimestre"] or ".").split("/")))
ORGANIZADOR = config.en("organizador")           # el organizador general (24 nov)
ORG = os.path.join(ORGANIZADOR, ".claude", "skills", "organize", "scripts")
PANEL = os.path.dirname(os.path.abspath(__file__))

# El que apunta y marca en Recordatorios de Apple: el del organizador si lo tiene, o el de aquí
RECORDATORIOS_JS = next((p for p in (os.path.join(ORG, "recordatorios.js"),) if os.path.exists(p)), os.path.join(PANEL, "lectores", "recordatorios.js"))
URSA = os.path.dirname(PANEL)
CACHE = os.path.join(PANEL, "cache")
ESTADO = os.environ.get("URSA_ESTADO", os.path.join(URSA, "estado"))      # todo lo suyo, junto: en una prueba o en la demostración, nada sale de la de verdad
RUTAS = {
    "recordatorios": os.environ.get("URSA_RECORDATORIOS", os.path.join(UNI, "00-general", "DEADLINES.md")),
    "historial": os.path.join(UNI, "00-general", "HISTORY.md"),
    "tareas": os.environ.get("URSA_TAREAS", config.en("tareas")),   # fuera de la uni (original; espejo: Apple)
    "captura": os.environ.get("URSA_CAPTURA", config.en("captura")),
    "ideas": config.en("ideas"),
    "diario": os.environ.get("URSA_DIARIO", config.en("diario")),
    # De la carpeta de las promesas (privada) el panel solo lee esto, y solo enseña la de hoy y la racha (11 oct)
    "promesas": os.environ.get("URSA_PROMESAS", config.en("promesas")),
    "hoy": os.path.join(ESTADO, "hoy.json"),   # lo escribe el Cierre del día
    "hechos": os.environ.get("URSA_HECHOS", os.path.join(ESTADO, "hechos.json")),   # lo marcado en el panel
    "automaticas": os.path.join(ESTADO, "automaticas.json"),
}

# Carpeta → nombre bonito, y con qué palabras se reconoce cada una en un título («Parcial 1 de Óptica»). Son las de ursaos.json; si hay
# un curso.json (refrescar_curso), mandan las suyas
ASIGNATURAS = {c: n for c, n, _ in config.C["asignaturas"]}
CLAVES_ASIG = [(c, k) for c, _, k in config.C["asignaturas"]]


def _por_su_carpeta(puestas):
    """[(carpeta, nombre, claves)] de las asignaturas que nadie ha apuntado en los ajustes: una carpeta con su mapa (`estudio.md`) lo es. El
    nombre, el del título de su README. Así vale igual si la carpeta la ha creado la persona, o Claude sin la orden `ursa` (25 dic)."""
    out, nombres = [], [n for _, n, _ in puestas]
    for mapa in sorted(glob.glob(os.path.join(glob.escape(CUATRI), "*", "study.md"))) if config.C["estudios"] else ():
        carpeta = os.path.basename(os.path.dirname(mapa))
        if any(c == carpeta for c, _, _ in puestas):
            continue
        titulo = re.search(r"^#\s+[^\w¿¡]*(.+)$", leer(os.path.join(os.path.dirname(mapa), "README.md")) or leer(mapa), re.M)
        nombre = re.split(r"\s+[—–·|-]\s|\s*\(", titulo.group(1))[0].strip()[:50] if titulo else ""
        nombre = nombre or carpeta.replace("-", " ").capitalize()
        out.append((carpeta, nombre, config.claves(nombre, nombres)))
        nombres.append(nombre)
    return out


def refrescar_curso():
    """El cuatrimestre en curso, de curso.json (el de los scripts de organizar; 20 dic). Se mira en cada cálculo, así
    que el 26 ene el panel pasa solo al segundo, sin reiniciarlo. Si no se puede leer, se queda con lo que tenía."""
    global CUATRI, ASIGNATURAS, CLAVES_ASIG
    try:
        with open(os.path.join(ORG, "curso.json"), encoding="utf-8") as f:
            lista = sorted(json.load(f)["cuatrimestres"], key=lambda c: c["inicio"])
        dia = ahora().date().isoformat()
        c = ([x for x in lista if x["inicio"] <= dia] or lista[:1])[-1]
        asig = [(a["carpeta"], a["corto"], tuple(a["claves"])) for a in c["asignaturas"]]
        cuatri = os.path.join(UNI, *c["cuatri"].split("/"))
    except FileNotFoundError:      # sin curso.json: las de ursaos.json y las que se ven por su carpeta
        cuatri, asig = CUATRI, list(config.C["asignaturas"]) + _por_su_carpeta(config.C["asignaturas"])
    except (OSError, ValueError, KeyError, TypeError, IndexError) as e:
        print("%s curso.json: it can’t be read (%s); the previous term stays" % (
            datetime.now().strftime("%Y-%m-%d %H:%M"), e), file=sys.stderr)
        return
    CUATRI, ASIGNATURAS, CLAVES_ASIG = cuatri, {a: n for a, n, _ in asig}, [(a, k) for a, _, k in asig]


MES = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split()      # como se enseñan
MESES = {m.lower(): i for i, m in enumerate(MES, 1)}                  # y como se buscan en un texto
DIAS_SEMANA = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
DIAS_LARGOS = "Monday Tuesday Wednesday Thursday Friday Saturday Sunday".split()
MESES_LARGOS = "January February March April May June July August September October November December".split()


def ahora():
    """La hora "de verdad". URSA_AHORA="AAAA-MM-DD HH:MM" la fija, solo para probar el panel."""
    fija = os.environ.get("URSA_AHORA")
    return datetime.strptime(fija, "%Y-%m-%d %H:%M") if fija else datetime.now()


TILDES = re.compile("[\u0300-\u036f\u1ab0-\u1aff\u1dc0-\u1dff\u20d0-\u20ff\ufe00-\ufe0f\ufe20-\ufe2f]")


def normal(s):
    """Sin tildes y en minúsculas, para comparar ("Cálculo" == "calculo")."""
    return TILDES.sub("", unicodedata.normalize("NFD", s or "")).lower()


def corta(ruta):
    """~/dev/lo-que-sea, para los mensajes."""
    casa = os.path.expanduser("~")
    return "~" + ruta[len(casa):] if ruta.startswith(casa + os.sep) else ruta


def leer(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            return f.read()
    except (OSError, UnicodeDecodeError):
        return ""


def escribir(ruta, texto):
    """De una vez: o queda entero, o como estaba. Con los permisos que ya tuviera."""
    tmp = "%s.%d.tmp" % (ruta, os.getpid())
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(texto)
    if os.path.exists(ruta):
        os.chmod(tmp, os.stat(ruta).st_mode & 0o777)
    os.replace(tmp, ruta)


def sin_markdown(s):
    """El texto a secas. Lo que va entre comillas de código se queda tal cual: `__init__` no es «init» en negrita."""
    codigo = []
    s = re.sub(r"`([^`]+)`", lambda m: codigo.append(m.group(1)) or "\0%d\0" % (len(codigo) - 1), s)
    s = re.sub(r"~~(.*?)~~", r"\1", s)
    s = re.sub(r"\*\*|__|`", "", s)
    s = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"\1", s)   # *cursiva*
    s = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", s)                       # [texto](enlace)
    s = re.sub("\0(\\d+)\0", lambda m: codigo[int(m.group(1))], s)
    return re.sub(r"\s+", " ", s).strip()


# Al mover una tarea se escribe delante por qué: «🔀 **3 mar (cambio de planes): al sáb 8** · 🗺️ **Plan del final…**».
# Eso no es el nombre: con la nota de título, «marcar como hecho» no encontraba su recordatorio de Apple.
NOTA_DE_CAMBIO = re.compile(r"^(?:\d{1,2} (?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b|(?:on|mon|tue|wed|thu|fri|sat|sun) \d"
                            r"|moved\b|from \d|it was \d)", re.I)
TROZO_EN_NEGRITA = re.compile(r"(?:([^\w\s*~(\[`\"'¿¡«»·.,;:)—–-]+)\s*)?\*\*(.+?)\*\*")


def sin_notas(texto):
    """La fila desde su nombre, si empieza por notas de cambio; si no, tal cual. El nombre es la primera negrita con su
    emoji (que no sea 🔀 ni 🔁) o, si ninguna lo lleva, la primera que empieza en mayúscula y no es otra nota."""
    t = texto.strip()
    m = re.match(r"(?:[^\w\s*]+\s*)?[🔀🔁]\s*\*\*(.+?)\*\*", t)
    if not m or not NOTA_DE_CAMBIO.match(m.group(1)):
        return t
    trozos = [x for x in TROZO_EN_NEGRITA.finditer(t) if not NOTA_DE_CAMBIO.match(x.group(2))]
    con_emoji = [x for x in trozos if x.group(1) and not x.group(1).isascii() and not re.search("[🔀🔁🔄]", x.group(1))]
    sin_emoji = [x for x in trozos if not x.group(1) and x.group(2)[:1].isupper()]
    for x in con_emoji[:1] or sin_emoji[:1]:
        return t[x.start():]
    return t


def titulo_de(texto):
    """El título de una fila larga de RECORDATORIOS: lo primero que va en negrita.
    "📝 **Parcial 1 de Óptica** — vale 2 puntos…" → ("📝", "Parcial 1 de Óptica")"""
    t = sin_notas(texto)
    emoji = ""
    m = re.match(r"^([^\w\s*~(\[`\"'¿¡«]+)\s*", t)
    if m and not m.group(1).isascii():
        emoji = m.group(1).strip()
    b = re.search(r"\*\*(.+?)\*\*", t)
    if b:
        tit = b.group(1)
    else:
        tit = re.split(r" — | \(|\. ", sin_markdown(t[len(m.group(0)) if m else 0:]), 1)[0]
    tit = sin_markdown(tit).strip(" .:;—-")
    if len(tit) > 90:
        tit = tit[:88].rsplit(" ", 1)[0] + "…"
    return emoji, tit


ESTADOS = ("handed in", "submitted", "sent", "done", "finished", "downloaded", "printed", "asked", "solved",
           "closed", "checked", "uploaded", "decided", "answered", "confirmed", "noted")
NO_TITULO = ("⚠", "🚨", "🎯", "👉", "❗")


def titulo_hecho(texto):
    """El título de una tarea YA HECHA. En esas filas lo primero en negrita suele ser el estado
    ("✅ **ENTREGADO** … 🍊 **Entregar la práctica 1**"), y el nombre real va tachado
    (~~…~~) o en la negrita siguiente. Si no hay otra cosa, vale el propio estado."""
    m = re.search(r"~~(.+?)~~", texto)
    if m:
        return titulo_de(m.group(1))[1]
    negritas = [(mm.start(), mm.group(1)) for mm in re.finditer(r"\*\*(.+?)\*\*", texto)]
    if not negritas:
        return titulo_de(texto)[1]
    primera = sin_markdown(negritas[0][1])
    antes = texto[:negritas[0][0]]
    if "✅" in antes[-4:] or normal(primera).startswith(ESTADOS):
        for pos, t in negritas[1:]:
            previo = texto[max(0, pos - 4):pos]
            # Las notas de cambio (🔀 «3 mar: al sáb 8», 🆕 «Lun 7, 12:00…») tampoco son el nombre (23 dic)
            if not any(x in previo for x in NO_TITULO + ("🔀", "🔁", "🆕")) and not NOTA_DE_CAMBIO.match(t) \
                    and not normal(sin_markdown(t)).startswith(ESTADOS):
                return titulo_de("**%s**" % t)[1]
    return titulo_de(texto)[1]


@functools.lru_cache(maxsize=256)
def _clave(k):
    """Una palabra clave vale al empezar una palabra, y las cortas, enteras: «arte» no está en «carteles» ni en «artesanía»."""
    return re.compile((r"\b" if k[:1].isalnum() else "") + re.escape(k) + (r"s?\b" if len(k) < 5 else ""))


def asignatura_de(texto):
    """De qué asignatura habla un título, o None. Si nombra dos, la primera que nombra; y si empiezan igual («Cálculo I» y «Cálculo II»), la que
    se reconoce por algo más largo."""
    n = normal(texto)
    vistas = [(m.start(), -len(k), carpeta) for carpeta, claves in CLAVES_ASIG for k in claves for m in [_clave(k).search(n)] if m]
    return min(vistas)[2] if vistas else None


def fecha_iso(s):
    m = re.search(r"(\d{4})-(\d{2})-(\d{2})", s or "")
    if not m:
        return None
    try:
        return date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
    except ValueError:
        return None


def fecha_humana(d, hoy):
    """«hoy», «mañana», «jue 1 oct»…"""
    if d == hoy:
        return "today"
    if d == hoy + timedelta(days=1):
        return "tomorrow"
    return "%s %d %s" % (DIAS_SEMANA[d.weekday()], d.day, MES[d.month - 1])


def ejecutar(cmd, timeout=20, cwd=None, env=None):
    """Lanza un comando y devuelve su salida; si falla o tarda demasiado, None. `env`: variables que se añaden."""
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, cwd=cwd,
                           env=dict(os.environ, **env) if env else None)
        return r.stdout if r.returncode == 0 else None
    except (OSError, subprocess.SubprocessError):
        return None


CASILLAS = {"[ ]": "[ ]", "[]": "[ ]", "": "[ ]", "☐": "[ ]", "⬜": "[ ]", "[x]": "[x]", "☑": "[x]", "✅": "[x]", "✔": "[x]", "✓": "[x]"}


def casilla(c, en_lista=False):
    """«[ ]», «[x]» u otra marca entre corchetes, tal cual; None si no es una fila de pendientes. Quien escribe la tabla (una persona, o
    Claude) puede dejar la casilla vacía o poner un símbolo: vale, si al lado hay una fecha o la tabla es de pendientes (en_lista). Sin
    esto, a quien montó el curso con la casilla vacía no le salía ni un examen (25 dic)."""
    m = c[0].replace("\ufe0f", "").lower() if c else "-"
    if m.startswith("["):
        return CASILLAS.get(m, c[0])
    return CASILLAS.get(m) if len(c) > 3 and c[3] and (en_lista or fecha_iso(c[1])) else None


def filas_de_tabla(texto, estado=None):
    """Filas `| [ ] | fecha | hora | qué | dónde | aviso |` de una tabla markdown."""
    out, en_lista = [], False
    for linea in texto.splitlines():
        if not linea.startswith("|"):
            en_lista = False
            continue
        c = celdas(linea)   # respeta los «\|» escritos dentro de una celda (20 dic: antes partían la fila)
        if len(c) < 4:
            continue
        if c[1].lower() == "date":   # la cabecera
            en_lista = True
            continue
        marca = casilla(c, en_lista)
        if marca is None:
            continue
        if estado and marca != estado:
            continue
        out.append({"marca": marca, "fecha": c[1], "hora": c[2], "que": c[3],
                    "donde": c[4] if len(c) > 4 else "", "aviso": c[5] if len(c) > 5 else "", "linea": linea})
    return out


# Qué se tapa en Telegram, por palabras: el borrador y el calendario no dicen de qué área es cada cosa. En el panel sí se ve.
# Lo de salud sale con su nombre. En el bot se tapan el dinero, las áreas privadas y el diario; en el resumen de la mañana, solo las privadas y el diario.
_PRIVADAS = "|".join(re.escape(config.sin_tildes(a["nombre"])) for a in config.AREAS if a["privacidad"] == "privada") or r"(?!)"
_CALLADAS = "|".join(re.escape(config.sin_tildes(n)) for n in config.calladas()) or r"(?!)"
DE_MENTE = re.compile(r"\b(?:%s)[/:]|\bmy diary\b|\btoday.?s diary\b" % _PRIVADAS)
DELICADO = re.compile(DE_MENTE.pattern + (r"|" + config.C["delicado"] if config.C["delicado"] else ""))


def delicado(*textos):
    return bool(DELICADO.search(normal(" ".join(str(x or "") for x in textos))))


# Lo que no se le enseña a otra persona aunque en su Telegram sí salga: la salud y el dinero, estén en la lista que estén
SOLO_SUYO = re.compile(r"\b(?:medic(?:al|ine|ation)|doctor|psych|therap|blood test|urine test|dentist|gyna?ec|urolog|dermat|hospital|emergency room"
                       r"|prescription|\bpills?\b|treatment|vaccin|\bbank\b|payslip|payroll|wire transfer|\bloans?\b|mortgage|\bdebts?\b|parking ticket|speeding ticket|lawyer|solicitor|attorney)")


def solo_suyo(*textos):
    """¿Es algo que no saldría en un texto para otros? (el parte)"""
    return delicado(*textos) or bool(SOLO_SUYO.search(normal(" ".join(str(x or "") for x in textos))))


def tapar(x, solo_mente=False):
    """La misma cosa de una lista, sin decir qué es si no puede salir. `solo_mente`: el resumen de la mañana."""
    todo = normal(" ".join(str(x.get(k) or "") for k in ("titulo", "por", "etiqueta")))
    if solo_mente:
        fuera = x.get("de_mente") or DE_MENTE.search(todo)
    else:
        fuera = x.get("privada") or DELICADO.search(todo)
    return dict(x, titulo="Something personal (see it in the panel)", por="", etiqueta="", privada=True) if fuera else x


def huella(linea):
    """Lo que identifica una fila para marcarla desde el panel (hecho.py): si la fila cambia, cambia."""
    return hashlib.sha1(linea.rstrip().encode("utf-8")).hexdigest()[:12]


def celdas(linea):
    """Las celdas de una fila `| a | b |`, respetando los `\\|` escritos dentro de una celda."""
    partes = re.split(r"(?<!\\)\|", re.sub(r"^\||(?<!\\)\|$", "", linea.strip()))   # solo la de cada punta: «||» es una celda vacía
    return [x.replace("\\|", "|").strip() for x in partes]


def tablas(texto):
    """Cada tabla markdown del texto como (cabecera, filas), ya partidas en celdas."""
    out, lineas = [], texto.splitlines()
    i = 0
    while i < len(lineas) - 1:
        a, b = lineas[i].strip(), lineas[i + 1].strip()
        if a.startswith("|") and b.startswith("|") and set(b) <= set("|-: "):
            cab, filas, i = celdas(a), [], i + 2
            while i < len(lineas) and lineas[i].strip().startswith("|"):
                filas.append(celdas(lineas[i]))
                i += 1
            out.append((cab, filas))
        else:
            i += 1
    return out


VACIAS = {"the", "a", "an", "of", "in", "on", "at", "for", "and", "to", "with", "by", "is", "my"}


def palabras(s):
    return {p for p in re.findall(r"[a-z0-9]+", normal(s)) if p not in VACIAS and len(p) > 1}


def cuantos(n, que):
    """«1 cambio», «3 cambios»."""
    return "%d %s%s" % (n, que, "" if n == 1 else "s")


def recorta(s, n=70):
    s = s.strip()
    return s if len(s) <= n else s[:n - 1].rsplit(" ", 1)[0].rstrip(",;:") + "…"
