# -*- coding: utf-8 -*-
"""
ampliar.py — añadir algo cuando UrsaOS ya está puesto (25 dic 2026): una asignatura, una carpeta con su habitación, qué es un calendario, o las skills
de otro perfil. Lo usan la orden `ursa` (panel/orden.py), que es a quien llaman las skills, y `instalar.py --skills`.

Las reglas son las del instalador: solo crea, nunca pisa, y de ursaos.json guarda una copia. El panel y el bot ven el cambio y se reinician solos.
"""
import fcntl
import json
import os
import re
import shutil
import sys
from datetime import date

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [AQUI, os.path.join(os.path.dirname(AQUI), "panel"), os.path.join(os.path.dirname(AQUI), "automaticas")]
import config    # noqa: E402
import nucleo    # noqa: E402
import perfiles  # noqa: E402
import poner     # noqa: E402

No = poner.No


def _cambia(que):
    """Lee ursaos.json, deja que `que(c)` lo cambie y lo guarda. De uno en uno: Claude puede añadir seis asignaturas a la vez."""
    os.makedirs(poner.ESTADO, exist_ok=True)
    with open(os.path.join(poner.ESTADO, "ajustes.cerrojo"), "w") as cerrojo:
        fcntl.flock(cerrojo, fcntl.LOCK_EX)
        try:
            with open(config.FICHERO, encoding="utf-8") as f:
                c = json.load(f)
        except (OSError, ValueError):
            raise No("Install UrsaOS first: double-click install.command.")
        sale = que(c)
        copia = "%s.antes-%s" % (config.FICHERO, date.today().strftime("%Y%m%d"))
        if not os.path.exists(copia):
            shutil.copy2(config.FICHERO, copia)
        poner.escribir_ajustes(c)
        return sale


def asignatura(nombre):
    """La carpeta y, para que la app la reconozca, su sitio en los ajustes. Devuelve lo que hay que decir."""
    n = " ".join(str(nombre).split())[:50]
    carpeta = poner.carpeta_nueva(n)
    if not carpeta:
        raise No("What’s it called? For example: ursa subject \"Art History\"")
    if os.path.exists(os.path.join(nucleo.ORG, "curso.json")):
        raise No("Your subjects come from %s. Change them there." % poner.corta(os.path.join(nucleo.ORG, "curso.json")))

    def pon(c):
        if not c.get("estudios"):
            raise No("You don’t have a studies folder. Create it first: ursa area \"Studies\" \"studying and exams\" --emoji 🎓 --studies")
        l = [list(x) for x in c.get("asignaturas") or []]
        if any(x[0] == carpeta for x in l):
            return False
        suyas = config.claves(n, [x[1] for x in l])
        for x in l:      # «Cálculo I» deja de reconocerse por «cálculo» cuando llega «Cálculo II»
            if x[2] == config.claves(x[1]):
                x[2] = config.claves(x[1], [n] + [y[1] for y in l if y is not x])
        c["asignaturas"] = l + [[carpeta, n, suyas]]
        return True
    nueva = _cambia(pon)
    donde = os.path.join(nucleo.CUATRI, carpeta)
    for d in poner.DE_UNA_ASIGNATURA:
        os.makedirs(os.path.join(donde, d), exist_ok=True)
    poner.escribir_nuevo(os.path.join(donde, "README.md"), poner._plantilla("asignatura.md", ASIGNATURA=n))
    return "🎓 %s %s in %s" % (n, "is set up" if nueva else "was already there,", poner.corta(donde))


def area(nombre, para, emoji="", carpeta="", palabras="", sala="", privacidad="normal", estudios=False):
    """Una carpeta con sus instrucciones y su habitación en la oficina."""
    letrero = " ".join(str(nombre).split())[:40]
    corto = poner.carpeta_nueva(letrero)
    if not corto or not para.strip():
        raise No("Tell me what it’s called and what it’s for: ursa area \"Garden\" \"planting and watering\" --emoji 🥕")
    salas = dict(zip(("library", "gym", "infirmary", "bank", "study", "garage", "living-room", "workshop", "office"), config.SALAS[1:]))
    sala = salas.get(sala.lower().replace(" ", "-"), sala)
    if sala and (sala not in config.SALAS or sala == "recepcion"):
        raise No("There’s no such room. Choose from: %s." % ", ".join(salas))
    if carpeta and not config.carpeta_limpia(carpeta, "carpeta"):
        raise No("The folder has to be inside %s." % poner.corta(config.RAIZ))
    a = {"nombre": corto, "letrero": letrero, "emoji": emoji or "📁", "carpeta": config.carpeta_limpia(carpeta, "carpeta") or corto, "para": " ".join(para.split())[:80],
         "palabras": [p.strip() for p in palabras.split(",") if p.strip()] or [corto.replace("-", " ")], "sala": sala or ("biblioteca" if estudios else ""), "privacidad": privacidad}

    def pon(c):
        l = c.get("areas") or []
        ya = next((x for x in l if x.get("nombre") == corto or x.get("carpeta") == a["carpeta"]), None)
        if ya:
            raise No("There’s already one: %s, in %s." % (ya.get("letrero") or ya.get("nombre"), ya.get("carpeta") or ya.get("nombre")))
        c["areas"] = l + [a]
        if estudios:
            if c.get("estudios"):
                raise No("Your studies folder is already %s." % c["estudios"])
            c["estudios"] = a["carpeta"]
            c["perfiles"] = sorted(set(c.get("perfiles") or []) | {"student"})
    _cambia(pon)
    s = _ahora()
    donde = os.path.join(s["raiz"], a["carpeta"])
    os.makedirs(donde, exist_ok=True)
    x = config._area(dict(a), 0)
    poner.escribir_nuevo(os.path.join(donde, "CLAUDE.md"), poner.instrucciones(x, **poner._comun(s)))
    if estudios:
        for rel, texto, _ in poner.ficheros(s):
            if rel.startswith(a["carpeta"] + "/"):
                poner.escribir_nuevo(os.path.join(s["raiz"], rel), texto)
        poner_las_que_faltan(s)
    return "%s %s now has its folder (%s) and its room" % (x["emoji"], letrero, poner.corta(donde))


def calendario(nombre, tipo):
    """Qué es un calendario suyo: con eso la app sabe qué son clases, qué es un festivo y qué es de la familia."""
    dice, tipo = tipo, {"class": "clase", "classes": "clase", "family": "familia", "holiday": "festivo", "holidays": "festivo"}.get(tipo, tipo)
    if tipo not in config.TIPOS:
        raise No("What is that calendar for? One of: class, uni, personal, family, holidays.")
    n = " ".join(str(nombre).split())[:60]
    if not n:
        raise No("What’s the calendar called? Exactly as it appears in the Calendar app.")

    def pon(c):
        c["calendarios"] = dict(c.get("calendarios") or {}, **{n: tipo})
        if tipo in ("clase", "festivo"):      # esos los manda otro: ahí no se apunta nada
            c["calendarios_cambiar"] = [x for x in c.get("calendarios_cambiar") or [] if x != n]
    _cambia(pon)
    return "📅 “%s” is now marked as %s" % (n, dice)


# ---------------------------------------------------------------------------- las skills

def _ahora():
    """Lo que hay en ursaos.json, con la forma que usa poner.py."""
    c = config.leer()
    return {"nombre": c["nombre"], "sobre": c["sobre"], "raiz": c["raiz"], "areas": c["areas"], "organizador": c["organizador"], "estudios": c["estudios"], "perfiles": c["perfiles"],
            "asignaturas": [list(a) for a in c["asignaturas"]] if not c["cuatrimestre"] else []}


def poner_las_que_faltan(s):
    """[(nombre, dónde)] de las skills que se han puesto."""
    return [(n, g["donde"]) for g in poner.skills(s) for n in poner.poner_skills(g)]


def mas_skills(ids):
    """Las de sus perfiles que no tenga y, si nombra otro, también las de ese. Lo que ya hay no se toca."""
    hay = perfiles.todos()
    for i in ids:
        if i not in hay:
            raise No("There’s no profile called “%s”. Choose from: %s." % (i[:30], ", ".join(x for x, p in hay.items() if not p.get("siempre"))))
    if ids:
        _cambia(lambda c: c.update(perfiles=sorted(set(c.get("perfiles") or []) | {i for i in ids if not hay[i].get("siempre")})))
    s = _ahora()
    puestas = poner_las_que_faltan(s)
    if s["estudios"] and "student" in s["perfiles"]:      # el manual de los formatos, que las skills citan
        for rel, texto, _ in poner.ficheros(s):
            if re.search(r"/00-general/formats\.md$", rel):
                poner.escribir_nuevo(os.path.join(s["raiz"], rel), texto)
    return puestas
