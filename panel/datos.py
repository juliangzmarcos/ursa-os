#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
datos.py — junta todo lo que enseña el panel de UrsaOS, a partir de los datos reales.

🔒 SOLO LEE. No escribe en ningún fichero de nadie ni en Apple (Calendario, Recordatorios,
   Notas). Las dos únicas escrituras del panel (la captura rápida y la carpetita de entrada) están
   en servidor.py, aparte.

Reutiliza lo que ya existe en vez de reescribirlo:
  · organizador/.claude/skills/organizar/scripts/estado-asignaturas.py  (clases y apuntes)
  · organizador/.claude/skills/organizar/scripts/estado-clases.sh       (conteo de clases)
    (la skill organizar vive en ~/dev/organizador desde el 24 nov; universidad la ve por un enlace)
  · lectores/calendario.js (propio: como clases.js, pero con hora de fin y en JSON)

Aquí solo se junta; cada tema está en su módulo:
  nucleo (rutas y textos) · agenda (lo que tiene fecha) · estudios · vida (tareas, ideas, proyectos) · maquina (las tareas automáticas)
  momento (qué toca ahora y en qué orden) · camino, repasar, sesiones y noticias

Cada bloque se calcula por separado y, si falla, devuelve {"error": ...} sin tumbar el resto:
un panel con una tarjeta rota es mejor que un panel en blanco.

  python3 datos.py            → todo el estado, en JSON
  python3 datos.py --resumen  → un resumen legible, para comprobar a mano
"""
import copy
import json
import os
import sys
import threading
import time
from datetime import datetime, timedelta

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # hay quien carga este fichero por su ruta
import agenda   # noqa: E402
import camino   # noqa: E402
import cierre   # noqa: E402
import config   # noqa: E402
import estudios   # noqa: E402
import ingles   # noqa: E402
import maquina   # noqa: E402
import momento   # noqa: E402
import noticias   # noqa: E402
import nuevo   # noqa: E402
import nucleo   # noqa: E402
import repasar   # noqa: E402
import sesiones   # noqa: E402
import vida   # noqa: E402


# Por su nombre de antes: los usa `examenes-sin-plan.py`, del organizador (test_ursa lo comprueba)
from agenda import examenes, plazos   # noqa: E402,F401
from nucleo import leer   # noqa: E402,F401


class _DeCadaHilo(threading.local):
    """Cada cálculo lleva lo suyo: desde el 24 dic hay uno exprés que puede ir a la vez que el entero."""
    def __init__(self):
        self.tiempos, self.reusar = {}, {}


_hilo = _DeCadaHilo()


def _apagado(nombre):
    """Lo que esta persona no usa, según ursaos.json: su parte sale vacía, sin leer nada y sin decir que falta (24 dic)."""
    c = config.C
    if nombre in DE_ESTUDIOS and not c["estudios"]:
        return DE_ESTUDIOS[nombre]
    if nombre == "ideas" and not c["ideas"]:
        return {"lista": []}
    return None


DE_ESTUDIOS = {"plazos": {"lista": [], "abiertas": 0, "sin_fecha": 0, "por_colocar": 0}, "asignaturas": [], "estado_clases": {},
               "estudio": {"total": 0}, "notas": [], "repaso": {"lista": []}, "estudiar_hoy": []}


def _seguro(nombre, fn, *args):
    vacio = _apagado(nombre)
    if vacio is not None:
        return copy.deepcopy(vacio)
    if nombre in _hilo.reusar:          # calculado hace poco por el servidor: no se repite
        return _hilo.reusar[nombre]
    t0 = time.time()
    try:
        r = fn(*args)
    except Exception as ex:  # una tarjeta rota no tumba el panel
        r = {"error": "%s: %s" % (type(ex).__name__, ex)}
    _hilo.tiempos[nombre] = round(time.time() - t0, 2)
    if _hilo.tiempos[nombre] > 10:   # al registro del panel (cache/servidor.log), para saber cuándo pasa
        sys.stderr.write("%s lento: %s tardó %.0f s\n" % (datetime.now().strftime("%Y-%m-%d %H:%M:%S"), nombre,
                                                           _hilo.tiempos[nombre]))
    return r


# Lo que tarda (git, GitHub): el servidor lo recalcula cada 15 min en vez de cada vez.
CAROS = ("hecho_semana", "proyectos")

# Lo que el cálculo exprés deja como estaba: ni es de «ahora» ni sale en menos de un segundo (24 dic).
LENTOS = CAROS + ("estado_clases", "consumo_claude", "asignaturas", "bandeja", "estudio_semana", "camino")


def _camino(ex, hoy):
    return camino.todo(ex, hoy, agenda.calendario(hoy, hoy + timedelta(days=35)))


def al_momento(base):
    """Lo de hoy (agenda, plazos, tareas, qué toca) sobre lo ya calculado: medio segundo en vez de 14."""
    reusar = {k: base[k] for k in LENTOS if k in base and not (isinstance(base[k], dict) and "error" in base[k])}
    hoy = nucleo.ahora().date().isoformat()
    a = base.get("actividad") or {}
    reusar["actividad"] = a if a.get("fecha") == hoy else {"fecha": hoy, "minutos": 0, "areas": [], "primero": None, "ultimo": None}
    return todo(reusar=reusar)


def todo(lunes=None, reusar=None):
    """Todo el estado del panel. `reusar` = {bloque: valor} ya calculados que no hay que repetir."""
    nucleo.refrescar_curso()
    _hilo.reusar = reusar or {}
    _hilo.tiempos = {}
    t = nucleo.ahora()
    hoy = t.date()
    lunes = lunes or agenda.semana_de(hoy)
    domingo = lunes + timedelta(days=6)
    # Se lee de hoy al final de la semana que se enseña (para el modo del momento y la semana)
    desde = min(hoy, lunes)
    evs = _seguro("calendario", agenda.calendario, desde, domingo + timedelta(days=7))   # +7: la próxima clase, aunque sea el lunes
    pl = _seguro("plazos", agenda.plazos, hoy)
    ex = agenda.examenes(pl, hoy) if isinstance(pl, dict) else []
    _seguro("nuevo", nuevo.apunta, t, pl, evs)
    asigs = _seguro("asignaturas", estudios.asignaturas)
    clases_ = _seguro("estado_clases", estudios.estado_clases)
    semana_evs = [e for e in evs if lunes.isoformat() <= e["inicio"][:10] <= domingo.isoformat()] \
        if isinstance(evs, list) else evs
    return {
        "generado": t.strftime("%Y-%m-%d %H:%M:%S"),
        "persona": config.para_app(),
        "hoy": hoy.isoformat(),
        "semana": {"lunes": lunes.isoformat(), "domingo": domingo.isoformat(), "eventos": semana_evs,
                   "plazos": [p for p in pl.get("lista", []) if lunes.isoformat() <= p["fecha"] <= domingo.isoformat()]
                   if isinstance(pl, dict) else [],
                   # Para la app: el domingo, lo de «mañana» ya es de la semana siguiente (23 dic)
                   "siguiente": [e for e in evs if e["inicio"][:10] > domingo.isoformat()] if isinstance(evs, list) else []},
        "modo": _seguro("modo", momento.modo_del_momento, evs, t),
        "hoy_por_orden": _seguro("hoy_por_orden", momento.hoy_por_orden, t, pl, ex, asigs, clases_, evs),
        "cierre": _seguro("cierre", cierre.cerrado, t),
        "plazos": pl,
        "promesas": _seguro("promesas", vida.promesas, hoy),
        "examenes": ex,
        "asignaturas": asigs,
        "estado_clases": clases_,
        "estudio": _seguro("estudio", estudios.estudio),
        "estudiar_hoy": _seguro("estudiar_hoy", repasar.hoy_toca, ex, hoy),   # un tipo de ejercicio por examen (22 dic)
        "notas": _seguro("notas", estudios.notas),
        "tareas": _seguro("tareas", vida.tareas, hoy),
        "captura": _seguro("captura", vida.captura),
        "ideas": _seguro("ideas", vida.ideas),
        "diario": _seguro("diario", vida.diario, hoy),
        "proyectos": _seguro("proyectos", vida.proyectos),
        "hecho_semana": _seguro("hecho_semana", vida.hecho_semana, hoy),
        "repaso": _seguro("repaso", estudios.repaso, hoy, 6, ex),
        "ingles": _seguro("ingles", ingles.cuantas),
        "automaticas": _seguro("automaticas", maquina.automaticas),
        "consumo_claude": _seguro("consumo_claude", sesiones.tokens, hoy),
        "bandeja": _seguro("bandeja", sesiones.bandeja),         # qué sesiones de Claude le esperan (22 dic)
        "actividad": _seguro("actividad", sesiones.actividad),   # el rato de hoy con cada área
        "estudio_semana": _seguro("estudio_semana", sesiones.estudio_semana),
        "camino": _seguro("camino", _camino, ex, hoy),           # todos los bloques hasta los finales (24 dic)
        "noticias": _seguro("noticias", noticias.para_app, t),   # solo lee lo que ya se bajó (24 dic)
        "tiempos": dict(_hilo.tiempos),
    }


def resumen(d):
    L = ["UrsaOS · %s" % d["generado"], ""]
    for k, v in d.items():
        if isinstance(v, dict) and "error" in v:
            L.append("  ✗ %-16s %s" % (k, v["error"]))
    m = d["modo"]
    L.append("Modo: %s" % m.get("modo"))
    L.append("Hoy (%s):" % d["hoy_por_orden"].get("origen"))
    for i in d["hoy_por_orden"].get("lista", []):
        L.append("  · %s — %s" % (i["titulo"], i["por"]))
    L.append("Semana %s: %d eventos, %d plazos" % (d["semana"]["lunes"], len(d["semana"]["eventos"]) if isinstance(d["semana"]["eventos"], list) else -1, len(d["semana"]["plazos"])))
    L.append("Exámenes próximos: " + ", ".join("%s (%s)" % (e["titulo"], e["cuando"]) for e in d["examenes"][:4]))
    pl = d["plazos"]
    if isinstance(pl, dict) and "lista" in pl:
        L.append("Plazos: %d abiertas · %d por colocar · %d sin fecha" % (pl["abiertas"], pl["por_colocar"], pl["sin_fecha"]))
    if isinstance(d["asignaturas"], list):
        for a in d["asignaturas"]:
            L.append("  %-26s %d clases · %d con apuntes · %d temas · vocab %d" % (a["nombre"], a["clases"], a["con_apuntes"], len(a["temas"]), a["vocabulario"]))
    L.append("Proyectos: " + ", ".join("%s(%d)" % (r["nombre"], r["cambios"]) for r in d["proyectos"].get("lista", [])))
    L.append("Ideas: %d · Tareas: %d · Captura: %d" % (len(d["ideas"].get("lista", [])), len(d["tareas"].get("lista", [])),
                                                       len(d["captura"].get("lista", []))))
    L.append("Hecho esta semana: %d · commits %s" % (d["hecho_semana"].get("total", 0), d["hecho_semana"].get("commits")))
    L.append("Repaso: %d tarjetas de %d · palabra: %s" % (len(d["repaso"].get("lista", [])), d["repaso"].get("total", 0),
                                                          (d["repaso"].get("palabra") or {}).get("q")))
    L.append("Claude hoy: %s tokens · semana %s" % (d["consumo_claude"].get("hoy"), d["consumo_claude"].get("semana")))
    L.append("Tiempos: %s" % d["tiempos"])
    return "\n".join(L)


if __name__ == "__main__":
    datos = todo()
    if "--resumen" in sys.argv:
        print(resumen(datos))
    else:
        print(json.dumps(datos, ensure_ascii=False, indent=1))
