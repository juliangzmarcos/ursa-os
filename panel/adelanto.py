# -*- coding: utf-8 -*-
"""
adelanto.py — lo que el iPhone va a mirar, ya contestado (26 dic 2026).

Una petición del iPhone va y vuelve por iCloud: de 11 a 16 segundos, medidos con uno de verdad. Para pasar de semana o repasar unas tarjetas es
demasiado, así que las semanas de alrededor, los meses, las barajas, las hojas de fórmulas, «Tu cuatri» y los tests viajan hechos en su
propio sobre (cartero.swift). Se ven al momento, y también con el Mac apagado.

  todo(ahora, plazos, asignaturas, test)   → {"hecho": cuándo se empezó a leer, "rutas": {lo que pediría: lo que se le contestaría}}

`test` es rutas.leer_test: la lista y, de cada asignatura, sus preguntas.
"""
import time
from datetime import timedelta

import agenda
import cuatri
import hojas
import ingles
import nucleo
import ventanas

SEMANAS = range(-1, 6)       # de la pasada a dentro de cinco; de los meses, este y el que viene


def todo(ahora, plazos, asignaturas=(), test=None):
    hecho, hoy = time.time(), ahora.date()
    lunes = [hoy + timedelta(days=7 * i - hoy.weekday()) for i in SEMANAS]
    meses = [hoy.strftime("%Y-%m"), (hoy.replace(day=1) + timedelta(days=32)).strftime("%Y-%m")]
    rutas, bordes = {}, [d for m in meses for d in ventanas.semanas_del_mes(m)] + [lunes[0], lunes[-1] + timedelta(days=6)]
    evs = agenda.calendario(min(bordes), max(bordes))          # una sola lectura para todo
    if isinstance(evs, list):                                  # sin Calendario no se adelanta nada: que lo pida, y verá qué pasa
        rutas.update(("/api/semana?lunes=%s" % d.isoformat(), ventanas.semana(d.isoformat(), plazos, evs)) for d in lunes)
        rutas.update(("/api/mes?mes=" + m, ventanas.mes(m, plazos, evs)) for m in meses)
    for a in nucleo.ASIGNATURAS:
        rutas.update({"/api/baraja?asig=" + a: ventanas.baraja(a), "/api/baraja?asig=%s&de=hojas" % a: ventanas.baraja(a, "hojas"),
                      "/api/hojas?asig=" + a: hojas.de(a)})
    rutas["/api/baraja?asig=ingles"] = ingles.baraja()
    if asignaturas:
        rutas["/api/cuatri"] = cuatri.todo(asignaturas)
    if test:
        rutas["/api/test?que=lista"] = de = test({"que": "lista"})
        rutas.update(("/api/test?que=tandas&asig=" + a["asig"], test({"que": "tandas", "asig": a["asig"]})) for a in de["lista"])
    return {"hecho": hecho, "rutas": {k: v for k, v in rutas.items() if not k.startswith(("/api/baraja", "/api/hojas")) or v["lista"]}}
