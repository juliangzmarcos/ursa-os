# -*- coding: utf-8 -*-
"""
poner.py — la parte del instalador que escribe (24 dic 2026). Reglas, y las comprueba pruebas/test_instalar.py:

  · Nunca cambia ni borra un fichero que ya exista. Si algo ya está, se deja como está y se dice.
  · Antes de escribir, plan() enseña la lista entera de lo que va a hacer.
  · Lo único que sí se cambia es lo suyo: ursaos.json (con copia del anterior), su arranque automático y ~/Applications/UrsaOS.app.
"""
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import time
import urllib.request
from datetime import datetime

AQUI = os.path.dirname(os.path.abspath(__file__))
URSA = os.path.dirname(AQUI)
sys.path[:0] = [AQUI, os.path.join(URSA, "panel"), os.path.join(URSA, "automaticas")]
import config   # noqa: E402
import mirar    # noqa: E402
import motor    # noqa: E402
import perfiles   # noqa: E402

PUERTO = int(os.environ.get("URSA_PUERTO", "8765"))
PRUEBA = bool(os.environ.get("URSA_INSTALAR_PRUEBA"))      # ni construye ni abre la app: solo los ficheros
APP = os.path.join(mirar.CASA, "Applications", "UrsaOS.app")
ESTADO = os.environ.get("URSA_ESTADO", os.path.join(URSA, "estado"))
MUNDOS = ("Forest", "Paper", "City", "Newspaper", "Console", "Departures", "Film")      # los de app/fuentes/mundos/estilo.swift; de cada uno hay una foto en app/muestras


class No(Exception):
    """Algo que no cuadra en las respuestas, dicho para quien instala."""


# ---------------------------------------------------------------------------- las respuestas

def _linea(x, n=80):
    return " ".join(str(x or "").split())[:n]


def carpeta_nueva(nombre):
    """«Mi empresa» → «mi-empresa»: sin tildes ni espacios, para que valga en cualquier sitio."""
    return re.sub(r"-+", "-", re.sub(r"[^a-z0-9]+", "-", config.sin_tildes(nombre))).strip("-")[:40]


def revisar(r):
    """Las respuestas, limpias. Lanza No si con ellas no se puede seguir."""
    if not isinstance(r, dict):
        raise No("I don’t understand the answers.")
    raiz, mal = mirar.raiz_valida(r.get("raiz"))
    if mal:
        raise No(mal)
    s = {"nombre": _linea(r.get("nombre"), 40), "sobre": _linea(r.get("sobre")), "raiz": raiz, "app": bool(r.get("app")), "tiempo": {}, "areas": [], "asignaturas": []}
    vistas = set()
    for i, a in enumerate(r.get("areas") or []):
        if not isinstance(a, dict) or not _linea(a.get("nombre") or a.get("letrero")):
            continue
        antes = len(config.AVISOS)
        x = config._area(dict(a, nombre=_linea(a.get("nombre") or a.get("letrero"), 40), carpeta=a.get("carpeta") or carpeta_nueva(a.get("nombre") or a.get("letrero"))), i)
        if not x or len(config.AVISOS) > antes and "root" in config.AVISOS[-1]:
            raise No("The folder for “%s” has to be inside %s." % (_linea(a.get("nombre") or a.get("letrero"), 40), raiz))
        if x["carpeta"].lower() in vistas or any(v["nombre"] == x["nombre"] for v in s["areas"]):
            continue
        vistas.add(x["carpeta"].lower())
        s["areas"].append(x)
    org = next((a for a in s["areas"] if re.match(r"organi[sz]er", a["nombre"].lower())), None) or next((a for a in s["areas"] if a["sala"] == "recepcion"), None)
    if org:
        org.update(sala="recepcion", privacidad="normal", telegram=True)
        s["areas"].remove(org)
    else:
        org = dict(config._area(config.DEFECTO["areas"][0], 0))
    for a in s["areas"]:
        a["sala"] = "oficina" if a["sala"] == "recepcion" else a["sala"]      # recepción, solo una
    s["areas"].insert(0, org)
    s["organizador"] = org["carpeta"]
    est = config.carpeta_limpia(r.get("estudios"), "estudios")
    s["estudios"] = est if est in [a["carpeta"] for a in s["areas"]] else ""
    if s["estudios"]:
        for n in (r.get("asignaturas") or [])[:15]:
            n = _linea(n, 50)
            if n and carpeta_nueva(n) and carpeta_nueva(n) not in [x[0] for x in s["asignaturas"]]:
                s["asignaturas"].append([carpeta_nueva(n), n, []])
        for x in s["asignaturas"]:
            x[2] = config.claves(x[1], [y[1] for y in s["asignaturas"] if y is not x])
    t = r.get("tiempo") if isinstance(r.get("tiempo"), dict) else {}
    if all(isinstance(t.get(k), (int, float)) for k in ("lat", "lon")):
        s["tiempo"] = {"ciudad": _linea(t.get("ciudad"), 60), "lat": round(t["lat"], 3), "lon": round(t["lon"], 3), "zona": _linea(t.get("zona"), 40) or "auto"}
    cals = r.get("calendarios") if isinstance(r.get("calendarios"), dict) else {}
    s["calendarios"] = {_linea(k, 60): v if v in config.TIPOS else "personal" for k, v in list(cals.items())[:40]}
    s["cambiar"] = [c for c in (_linea(x, 60) for x in r.get("cambiar") or []) if s["calendarios"].get(c) not in (None, "clase", "festivo")]
    s["temas"] = [_linea(x, 40) for x in (r.get("temas") or [])[:12] if len(_linea(x, 40)) > 2]
    dice = r["perfiles"] if isinstance(r.get("perfiles"), list) else ["student"] if s["estudios"] else []      # unas respuestas de antes de los perfiles
    s["perfiles"] = [i for i, p in perfiles.todos().items() if i in dice and not p.get("siempre")]
    s["mundo"] = r.get("mundo") if r.get("mundo") in MUNDOS else ""
    return s


def cajon(s, patron):
    """La carpeta que agrupa a otras («personal», «proyectos»), si alguna de sus áreas está dentro o si es una de ellas."""
    for a in s["areas"]:
        p = a["carpeta"].split("/")[0]
        if re.match(patron, config.sin_tildes(p)):
            return p
    return next((d for d in mirar._hijas(s["raiz"]) if re.match(patron, config.sin_tildes(d))), "")


def configuracion(s, antes=None):
    """El ursaos.json. Lo que no se pregunta (y lo que él haya puesto a mano) se queda como estaba."""
    c = dict(antes or {})
    casa = mirar.CASA
    c.update({"nombre": s["nombre"], "sobre": s["sobre"], "raiz": "~" + s["raiz"][len(casa):] if s["raiz"].startswith(casa + os.sep) else s["raiz"], "organizador": s["organizador"], "estudios": s["estudios"],
              "personal": cajon(s, r"^(personal|life)$"), "proyectos": cajon(s, r"^(projects?|code|repos|repositories|github|programming|development|apps|web(site)?s?)$"), "tiempo": s["tiempo"] or c.get("tiempo", {})})
    c.update(perfiles=s["perfiles"], instalado=datetime.now().strftime("%Y-%m-%d %H:%M"))
    c.setdefault("tareas", "TASKS.md")
    c.setdefault("captura", "CAPTURE.md")
    c.setdefault("dudas", "")
    if "diario" not in c:
        c["diario"] = next((a["carpeta"] for a in s["areas"] if re.search(r"(^|/)(journal|diary)$", a["carpeta"])), "")
        c.setdefault("ocultas", [])
    cl = config.claude()
    if os.path.isabs(cl):
        c["claude"] = cl
    if s["calendarios"]:
        c["calendarios"], c["calendarios_cambiar"] = s["calendarios"], s["cambiar"]
    if s["asignaturas"]:
        c["asignaturas"] = s["asignaturas"]
    if s["temas"]:
        n = dict(c.get("noticias") or {})
        n["temas"] = [[t, "⭐", 5, [t], "you asked for it when installing"] for t in s["temas"]] + [[k, e, p, w, q] for k, e, p, w, q in _temas_de_siempre()]
        c["noticias"] = n
    viejas = {a.get("carpeta"): a for a in c.get("areas") or [] if isinstance(a, dict)}
    c["areas"] = [dict(viejas.get(a["carpeta"], {}), **{k: a[k] for k in ("nombre", "letrero", "emoji", "carpeta", "para", "palabras", "sala", "privacidad", "ejemplos")}) for a in s["areas"]]
    return c


def _temas_de_siempre():
    import noticias
    return [(k, e, p, w, q) for k, e, p, w, q in noticias.TEMAS]


# ---------------------------------------------------------------------------- lo que se va a hacer

def _plantilla(nombre, de="plantillas", **k):
    with open(os.path.join(AQUI, de, nombre), encoding="utf-8") as f:
        t = f.read()
    for a, b in k.items():
        t = t.replace("{{%s}}" % a, b)
    return t


def _comun(s):
    """Lo que se rellena en las plantillas."""
    filas = "\n".join("| %s %s | `%s` | %s |%s" % (a["emoji"], a["letrero"], a["carpeta"], a["para"] or "—", " 🔒" if a["privacidad"] == "privada" else "") for a in s["areas"])
    return dict(QUIEN=s["nombre"] or "the person who uses this Mac", SOBRE=" (%s)" % s["sobre"] if s["sobre"] else "", RAIZ=corta(s["raiz"]), AREAS=filas, ORGANIZADOR=s["organizador"], URSA=URSA,
                EN_ESTUDIOS=s["estudios"], ORDEN=orden(), ESTUDIOS="Studies (exams, assignments) go in `%s/00-general/DEADLINES.md`." % s["estudios"] if s["estudios"] else "")


def ficheros(s):
    """[(ruta desde la raíz, qué lleva, para qué)]. Las skills van aparte (skills)."""
    comun = _comun(s)
    out = [("CLAUDE.md", _plantilla("raiz.md", **comun), "so Claude knows who you are and what’s in each folder"),
           ("TASKS.md", _plantilla("tareas.md", **comun), "your tasks"),
           (s["organizador"] + "/CLAUDE.md", _plantilla("organizador.md", **comun), "your organizer’s instructions"),
           (s["organizador"] + "/updates.md", _plantilla("novedades.md", **comun), "what the other folders tell it"),
           (s["organizador"] + "/.claude/settings.json",
            _plantilla("ajustes.json", GANCHO=json.dumps("/usr/bin/python3 %s 2>/dev/null || true" % _comillas(os.path.join(URSA, "panel", "organizador.py")), ensure_ascii=False)),
            "so it knows what you talk about in the app and on Telegram")]
    out += [(a["carpeta"] + "/CLAUDE.md", instrucciones(a, **comun), "what Claude does in %s" % a["letrero"]) for a in s["areas"][1:]]
    if s["estudios"]:
        out.append((s["estudios"] + "/00-general/DEADLINES.md", _plantilla("recordatorios.md", **comun), "exams, assignments and deadlines"))
        out += [("%s/%s/README.md" % (s["estudios"], c), _plantilla("asignatura.md", ASIGNATURA=n), "the subject") for c, n, _ in s["asignaturas"]]
        for i, p in perfiles.de(s["perfiles"]):
            if p.get("skills_en") == "estudios":
                out += [("%s/%s" % (s["estudios"], rel), _texto_de(os.path.join(perfiles.CARPETA, i, "skills", de), comun), para) for rel, (de, para) in (p.get("ficheros") or {}).items()]
    return out


def instrucciones(a, **comun):
    """El CLAUDE.md de un área nueva."""
    return _plantilla("area.md", LETRERO="%s %s" % (a["emoji"], a["letrero"]), PARA=a["para"] or "whatever comes up", PRIVADA=PRIVACIDAD.get(a["privacidad"], ""),
                      DUDAS=DUDAS if a["carpeta"] == comun["EN_ESTUDIOS"] else "", **comun)


# Va aquí, y no solo en la skill «estudiar», porque una duda suelta no le hace abrirla: la explicaba de memoria, sin mirar los apuntes (probado el 26 dic)
DUDAS = """- **A question** (“I don’t get…”): if it comes on its own, first run `{{ORDEN}} question "their own words"`, which says which line of their notes has it. Answer
  with whatever will help them most to understand it right then and, if it’s easy to forget, tell them what to write down.
"""


PRIVACIDAD = {"privada": "**Private.** Nothing in here goes to external services, to other folders or to the automatic tasks.\n\n",
              "discreta": "**Discreet.** Outside this folder you can say it exists, but not what’s in it.\n\n"}


def skills(s):
    """[{perfil, donde, lista: [{nombre, titulo, para, carpeta, ficheros: [(ruta, qué lleva)]}]}]: las de cada perfil elegido, con su sitio."""
    comun, out = _comun(s), []
    sitios = {"organizador": os.path.join(s["raiz"], s["organizador"], ".claude", "skills"), "siempre": os.path.join(mirar.CASA, ".claude", "skills"),
              "estudios": os.path.join(s["raiz"], s["estudios"], ".claude", "skills") if s["estudios"] else ""}
    for i, p in perfiles.de(s["perfiles"]):
        donde, lista = sitios.get(p.get("skills_en"), ""), []
        for x in perfiles.skills(i) if donde else ():
            n, de = x["nombre"], os.path.join(perfiles.CARPETA, i, "skills", x["nombre"])
            fs = sorted(os.path.relpath(os.path.join(d, f), de) for d, _, l in os.walk(de) for f in l if not f.startswith(".") and not f.endswith(".pyc"))
            lista.append(dict(x, carpeta=os.path.join(donde, n), ficheros= [(os.path.join(donde, n, f), _texto_de(os.path.join(de, f), comun)) for f in fs]))
        if lista:
            out.append({"perfil": p["nombre"], "donde": donde, "lista": lista})
    return out


def _texto_de(ruta, comun):
    """Un fichero de una skill. En las instrucciones, `ursa` se cambia por la ruta entera: a Claude no le hace falta tenerla en el PATH."""
    with open(ruta, encoding="utf-8") as f:
        t = f.read()
    return re.sub(r"`ursa (?=[a-z])", lambda _: "`%s " % comun["ORDEN"], t.replace("{{URSA}}", comun["URSA"])) if ruta.endswith(".md") else t


def corta(ruta):
    return "~" + ruta[len(mirar.CASA):] if ruta.startswith(mirar.CASA) else ruta


def orden():
    return _comillas(os.path.join(URSA, "ursa"))


def _comillas(ruta):
    return "'" + ruta.replace("'", "'\\''") + "'" if re.search(r"[^\w/.@+-]", ruta) else ruta


def plan(r):
    """[{que, texto, nuevo}] y las respuestas limpias. No escribe nada."""
    s = revisar(r)
    pasos = []

    def pon(que, ruta, texto, nuevo):
        pasos.append({"que": que, "ruta": corta(ruta), "texto": texto, "nuevo": nuevo})
    if not os.path.isdir(s["raiz"]):
        pon("carpeta", s["raiz"], "your main folder", True)
    for a in s["areas"]:
        p = os.path.join(s["raiz"], a["carpeta"])
        pon("carpeta", p, a["letrero"], not os.path.isdir(p))
    for c, n, _ in s["asignaturas"]:
        p = os.path.join(s["raiz"], s["estudios"], c)
        pon("carpeta", p, n, not all(os.path.isdir(os.path.join(p, d)) for d in DE_UNA_ASIGNATURA))
    for rel, _, para in ficheros(s):
        p = os.path.join(s["raiz"], rel)
        pon("fichero", p, para, not os.path.exists(p))
    for g in skills(s):
        for hay in (False, True):
            suyas = [x for x in g["lista"] if os.path.isdir(x["carpeta"]) == hay]
            if suyas:
                pon("skills", g["donde"], "%s: %s" % (g["perfil"], ", ".join(x["nombre"] for x in suyas)), not hay)
                pasos[-1]["lista"] = [[x["titulo"], x["para"]] for x in suyas]
    pon("ajustes", config.FICHERO, "what you’ve chosen here" + (" (I keep a copy of the one that’s there)" if os.path.exists(config.FICHERO) else ""), True)
    if s["app"]:
        pon("app", APP, "the app, built on this Mac (a few minutes)" + (". It replaces the one that’s there" if os.path.isdir(APP) else ""), True)
        pon("marcha", APP, "opens it, and with that UrsaOS is up and running", True)
    return pasos, s


# ---------------------------------------------------------------------------- hacerlo

def escribir_nuevo(ruta, texto):
    """True si lo ha creado; False si ya estaba. Con «x», ni por una carrera pisa uno."""
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    try:
        with open(ruta, "x", encoding="utf-8") as f:
            f.write(texto)
        return True
    except FileExistsError:
        return False


def guardar_configuracion(s):
    antes = None
    if os.path.exists(config.FICHERO):
        try:
            with open(config.FICHERO, encoding="utf-8") as f:
                antes = json.load(f)
        except ValueError:
            antes = None
        shutil.copy2(config.FICHERO, "%s.antes-%s" % (config.FICHERO, datetime.now().strftime("%Y%m%d-%H%M%S")))
    return escribir_ajustes(configuracion(s, antes if isinstance(antes, dict) else None))


def escribir_ajustes(nueva):
    """ursaos.json, entero o nada: se escribe aparte, se comprueba leyéndolo y se cambia de golpe. Devuelve lo que no se haya entendido."""
    tmp = config.FICHERO + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(nueva, f, ensure_ascii=False, indent=1)
        f.write("\n")
    config.leer(tmp)
    avisos = list(config.AVISOS)
    os.replace(tmp, config.FICHERO)
    return avisos


DE_UNA_ASIGNATURA = ("notes", "material", "exercises", "exams")


def poner_skills(g):
    """Las de un grupo de skills(). La que ya esté, aunque sea a medias, no se toca. Devuelve los nombres de las nuevas."""
    nuevas = [x for x in g["lista"] if not os.path.isdir(x["carpeta"])]
    for x in nuevas:
        for ruta, texto in x["ficheros"]:
            escribir_nuevo(ruta, texto)
    return [x["nombre"] for x in nuevas]


def elegir_mundo(nombre):
    """Cómo se ve la app: lo mismo que deja escrito ella al elegirlo en Ajustes."""
    if nombre not in MUNDOS:
        return False
    os.makedirs(ESTADO, exist_ok=True)
    ruta = os.path.join(ESTADO, "estilo.json")
    with open(ruta + ".tmp", "w", encoding="utf-8") as f:
        json.dump({"tema": nombre, "tinte": ""}, f, ensure_ascii=False)
    os.replace(ruta + ".tmp", ruta)
    return True


def carpeta_de_la_app():
    """De qué UrsaOS es la app instalada. "" si no hay, o si no lo dice."""
    try:
        with open(os.path.join(APP, "Contents", "Info.plist"), "rb") as f:
            return str(plistlib.load(f).get("UrsaRaiz") or "")
    except (OSError, ValueError, plistlib.InvalidFileException):
        return ""


def otro():
    """La carpeta de otro UrsaOS que ya funciona en este Mac, o "". Dos a la vez se pisarían."""
    suya = carpeta_de_la_app()
    return suya if suya and not es_la_de_aqui() and motor.lee(os.path.join(suya, "estado", "motor.json")).get("dentro") is True else ""


def es_la_de_aqui():
    """¿La app instalada es la de esta carpeta?"""
    suya = carpeta_de_la_app()
    return bool(suya) and os.path.realpath(suya) == os.path.realpath(URSA)


def cerrar_app():
    """La instalada, por su ruta: la de pruebas y la del simulador se llaman igual."""
    subprocess.run(["pkill", "-U", str(os.getuid()), "-f", "^%s/Contents/MacOS/UrsaOS( |$)" % APP], capture_output=True)


def encender():
    """Abre la app recién puesta, y ella enciende lo demás. Lo que ya estaba encendido, sigue."""
    if PRUEBA:
        return
    motor.configurar(True, motor.encendidas())
    cerrar_app()      # si estaba abierta la de antes, «open» solo la enseñaría
    time.sleep(1)
    subprocess.run(["open", APP], capture_output=True)


def espera_panel(tope=90):
    if PRUEBA:
        return True
    fin = time.time() + tope
    while time.time() < fin:
        try:
            with urllib.request.urlopen("http://127.0.0.1:%d/clave" % PUERTO, timeout=5) as r:
                if r.status == 200:
                    return True
        except OSError:
            time.sleep(1)
    return False


def construir_app(di):
    """La app, hecha aquí mismo. (bien, qué decir)."""
    if PRUEBA:
        time.sleep(float(os.environ.get("URSA_INSTALAR_TARDA", 0)))      # en el ensayo (pruebas/demo.py), lo justo para elegir el mundo como en uno de verdad
        return True, "test"
    fallo = ""
    p = subprocess.Popen(["/bin/zsh", os.path.join(URSA, "app", "construir.sh"), "--instalar"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    for linea in p.stdout:
        if "error:" in linea or linea.startswith("✗"):
            fallo = linea.strip()[:300]
        elif linea.strip():
            di(None, linea.strip()[:120])
    return (True, "") if p.wait() == 0 else (False, fallo or "The app couldn’t be built.")


def hacer(r, di=lambda paso, texto: None):
    """Lo del plan, en orden. di(paso, texto) va contando. Devuelve {bien, avisos, hecho}."""
    pasos, s = plan(r)
    avisos, hecho = [], 0
    for i, p in enumerate(pasos):
        if p["que"] == "carpeta" and p["nuevo"]:
            di(i, p["ruta"])
            os.makedirs(p["ruta"] if p["ruta"].startswith("/") else os.path.expanduser(p["ruta"]), exist_ok=True)
            hecho += 1
    for c, _, _ in s["asignaturas"]:
        for d in DE_UNA_ASIGNATURA:
            os.makedirs(os.path.join(s["raiz"], s["estudios"], c, d), exist_ok=True)
    for rel, texto, _ in ficheros(s):
        if escribir_nuevo(os.path.join(s["raiz"], rel), texto):
            hecho += 1
    n = lambda que: next((i for i, p in enumerate(pasos) if p["que"] == que), None)
    di(n("skills"), "The skills")
    hecho += sum(len(poner_skills(g)) for g in skills(s))
    di(n("ajustes"), "ursaos.json")
    avisos += guardar_configuracion(s)
    if s["mundo"]:
        elegir_mundo(s["mundo"])
    bien = True
    if s["app"]:
        ajeno = otro()
        if ajeno:           # antes de construir nada: la app de ese es la que se abriría
            return {"bien": False, "avisos": avisos + ["There’s already another UrsaOS in %s. Remove it from there first, with: python3 instalar/instalar.py --uninstall" % ajeno], "hecho": hecho}
        di(n("app"), "Building the app")
        bien, porque = construir_app(lambda _, t: di(n("app"), t))
        avisos += [] if bien else [porque]
        if bien or os.path.isdir(APP):          # la de antes sigue valiendo
            di(n("marcha"), "Getting it running")
            encender()
            if not espera_panel():
                bien = False
                avisos.append("The panel isn’t answering yet. See panel/cache/servidor.log")
    return {"bien": bien, "avisos": avisos, "hecho": hecho}


def quitar():
    """Lo para todo y manda la app a la Papelera. Las carpetas, las listas y ursaos.json se quedan: son suyas."""
    if otro():
        return []
    fuera, dentro = [], motor.dentro() and not PRUEBA
    if dentro:                       # la app lo lee y lo para. Si estaba cerrada, no hay nada que parar
        motor.configurar(False, motor.encendidas())
        fuera.append("what it did on its own")
    fin = time.time() + 15
    while dentro and motor.lista()["vivo"] and time.time() < fin:
        time.sleep(0.3)
    if os.path.isdir(APP) and (fuera or es_la_de_aqui()):
        if not PRUEBA:
            cerrar_app()
        os.makedirs(os.path.join(mirar.CASA, ".Trash"), exist_ok=True)
        shutil.move(APP, os.path.join(mirar.CASA, ".Trash", "UrsaOS-%s.app" % datetime.now().strftime("%Y%m%d-%H%M%S")))
        fuera.append("the app")
    return fuera


def _git(*a):
    r = subprocess.run(["git", *a], cwd=URSA, capture_output=True, text=True)
    return r.returncode, (r.stdout if r.returncode == 0 else r.stderr).strip()


def version_del_codigo():
    """La huella del código de la app, igual que la calcula construir.sh."""
    r = subprocess.run([os.path.join(URSA, "app", "huella.sh")], capture_output=True, text=True)
    return r.stdout.strip()


def version_de_la_app():
    try:
        with open(os.path.join(APP, "Contents", "Resources", "version.txt"), encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


def actualizar(di=print):
    """Trae lo nuevo y, si cambia la app, la vuelve a construir. Ni los ajustes ni las carpetas se tocan. True si todo ha ido bien."""
    mal, suya = _git("rev-parse", "--show-toplevel")      # la suya, no la de una carpeta de más arriba que también sea un repositorio
    if mal or os.path.realpath(suya) != os.path.realpath(URSA) or not _git("remote")[1]:
        di("This folder doesn’t come from GitHub, so I don’t know where to get the new version from. Download it again with “git clone” and copy your ursaos.json into it.")
        return False
    cambiados = _git("status", "--porcelain", "--untracked-files=no")[1]
    if cambiados:
        di("You’ve changed some UrsaOS files, and I don’t want to overwrite them:\n%s\nSave them in git or undo them, and try again." % cambiados)
        return False
    antes = _git("rev-parse", "HEAD")[1]
    mal, dice = _git("pull", "--ff-only", "--quiet")
    if mal:
        di("I couldn’t get the new version: %s" % dice[:300])
        return False
    nuevos = _git("log", "--format=· %s", "%s..HEAD" % antes)[1]
    di("What’s new:\n" + nuevos if nuevos else "You already had the latest.")
    if os.path.isdir(APP) and version_de_la_app() != version_del_codigo():
        di("Building the app again (a few minutes)…")
        ok, porque = construir_app(lambda _, t: None)
        if not ok:
            di("The new app didn’t build, so the old one stays: " + porque)
            return False
        di("Done. If you have it open, press “Try it now” in Today; or quit it with ⌘Q and open it again.")
    return True
