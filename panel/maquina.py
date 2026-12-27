# -*- coding: utf-8 -*-
"""
maquina.py — cómo está la propia máquina: las tareas automáticas, lo que dice el latido y el correo de hoy. Solo lee.
"""
import json
import os
import re
from datetime import datetime, timedelta

import nucleo


def _encendidas():
    """Lo que UrsaOS hace solo en este Mac: lo apunta el motor (automaticas/motor.py) en motor.json."""
    try:
        with open(os.path.join(os.path.dirname(nucleo.RUTAS["automaticas"]), "motor.json"), encoding="utf-8") as f:
            m = json.load(f)
        return list(m["encendidas"]) if m["dentro"] else []
    except (OSError, ValueError, KeyError, TypeError):
        return []


TAREAS_SOLAS = [("correo", "Correo", "9:05 · 15:30 · 20:00"), ("resumen", "Resumen de la mañana", "por la mañana"), ("borrador", "Borrador de mañana", "22:30"),
                ("revision", "Revisión semanal", "dom 20:00"), ("latido", "Latido", "9:15"), ("bot", "Bot de Telegram", "siempre")]


def automaticas():
    """Lo que corre solo: las que hay instaladas en este Mac, con la última vez de cada una (estado/automaticas.json)."""
    try:
        with open(nucleo.RUTAS["automaticas"], encoding="utf-8") as f:
            hechas = json.load(f)
    except (OSError, ValueError):
        hechas = {}
    puestas = _encendidas()
    estado = os.path.dirname(nucleo.RUTAS["automaticas"])
    # El latido (9:15, 10 oct): lo que la comprobación de la mañana dice que hay que mirar. «viejo» si no ha corrido
    # en más de 48 h (un día con el Mac apagado a las 9:15 es normal: esa vez se salta; dos, ya no).
    try:
        with open(os.path.join(estado, "latido.json"), encoding="utf-8") as f:
            la = json.load(f)
        edad = nucleo.ahora() - datetime.strptime(la["fecha"], "%Y-%m-%d %H:%M")
        latido = {"fecha": la["fecha"], "avisos": [str(a)[:200] for a in la.get("avisos", [])][:8],
                  "viejo": edad > timedelta(hours=48)}
    except (OSError, ValueError, KeyError, TypeError):
        latido = None
    # El correo normal, solo si es DE HOY (la fecha de su cabecera): una mañana «sin nada» dejaba a la vista lo de la noche
    # anterior («vence mañana» cuando ya era hoy, 11 oct). Lo urgente ya llega como aviso.
    correo = nucleo.leer(os.path.join(estado, "correo-ultimo.md"))
    m = re.match(r"# Correo · (\d{4}-\d{2}-\d{2})", correo)
    de_hoy = bool(m) and m.group(1) >= (nucleo.ahora() - timedelta(hours=5)).date().isoformat()     # hasta las 5 sigue siendo anoche
    return {
        "correo": [{"asunto": a.strip(), "que": q.strip()} for a, q in re.findall(r"(?m)^- NORMAL\|([^|\n]+)\|(.+)$", correo)] if de_hoy else [],
        "latido": latido,
        "lista": [dict({"nombre": n, "cuando": c, "ultima": hechas.get(k, "")},
                       **({"nota": "%d que mirar" % len(latido["avisos"]) if latido["avisos"] else "todo bien"} if k == "latido" and latido else {}))
                  for k, n, c in TAREAS_SOLAS if k in hechas or k in puestas],
    }
