# -*- coding: utf-8 -*-
"""
al_dia.py — lo que el panel tiene calculado, y cómo lo mantiene al día.

Está en memoria y en cache/estado.json, que es lo que lee la app. Lo barato se rehace cada 3 minutos y lo caro (Notas, GitHub, los registros de
Claude) cada 15. `al_momento` pone al día solo lo de hoy, en medio segundo: al arrancar, al abrir la tapa del Mac y al marcar algo.
Los datos los calcula datos.py. Se separó de servidor.py el 25 dic 2026.
"""
import ctypes
import json
import os
import sys
import threading
import time

import datos
import noticias
import nucleo

CACHE = nucleo.CACHE
CADA_BARATO, CADA_CARO = 180, 900   # segundos
estado = {"datos": None, "hora": 0, "empezado": 0, "caros": {}, "hora_caros": 0}
_cerrojo, _cerrojo_rapido, _al_publicar = threading.Lock(), threading.Lock(), threading.Lock()
despierta = threading.Event()


def recalcular(caros_tambien=False, rehacer=(), solo_si_falta=False):
    """`rehacer`: bloques caros que hay que volver a calcular ya (p. ej. «hecho esta semana» al marcar algo).
    `solo_si_falta`: no hace nada si ya hay datos (el primer cálculo, pedido dos veces a la vez)."""
    with _cerrojo:
        if solo_si_falta and estado["datos"] is not None:
            return estado["datos"]
        empezado = time.time()
        reusar = {} if caros_tambien or empezado - estado["hora_caros"] > CADA_CARO \
            else {k: v for k, v in estado["caros"].items() if k not in rehacer}
        d = datos.todo(reusar=reusar)
        if not reusar:
            estado["caros"] = {k: d[k] for k in datos.CAROS}
            estado["hora_caros"] = time.time()
        else:
            estado["caros"].update({k: d[k] for k in rehacer if k in d})
        return publicar(d, empezado)


def publicar(d, empezado):
    """Lo deja en memoria y en disco. Si entretanto ha salido uno que empezó después (el exprés, al abrir el Mac: este
    estaba a medias cuando se durmió), de este solo vale lo lento: su agenda es de antes."""
    with _al_publicar:
        if empezado < estado["empezado"] and estado["datos"] is not None:
            d = dict(estado["datos"], **{k: d[k] for k in datos.LENTOS if k in d})
        else:
            estado["empezado"] = empezado
        estado["datos"], estado["hora"] = d, time.time()
        try:  # copia en disco: la leen la app y el botón "¿qué hago ahora?" (Claude la abre como contexto)
            os.makedirs(CACHE, exist_ok=True)
            tmp = os.path.join(CACHE, "estado.json.tmp")
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(d, f, ensure_ascii=False, indent=1)
            os.replace(tmp, os.path.join(CACHE, "estado.json"))
        except OSError:
            pass
        return d


def al_momento():
    """Lo de hoy en medio segundo, con lo lento como estaba (al arrancar, lo del disco). No espera al cálculo entero."""
    with _cerrojo_rapido:
        base = estado["datos"]
        if base is None:
            try:
                with open(os.path.join(CACHE, "estado.json"), encoding="utf-8") as f:
                    base = json.load(f)
            except (OSError, ValueError):
                base = None
        if not isinstance(base, dict) or not all(k in base for k in datos.LENTOS):
            return None
        empezado = time.time()
        return publicar(datos.al_momento(base), empezado)


def tras_cambiar(rehacer=()):
    """Después de marcar o mover algo: que se vea ya, y luego lo demás."""
    for f in (al_momento, lambda: recalcular(rehacer=rehacer)):
        try:
            f()
        except Exception as ex:
            sys.stderr.write("after a change: %s\n" % ex)


def primer_calculo():
    """El primer cálculo, una sola vez aunque lo pidan dos a la vez (el arranque y la app, que ya pregunta)."""
    if estado["datos"] is None and al_momento() is None:
        recalcular(caros_tambien=True, solo_si_falta=True)


def datos_de_fondo():
    """Al arrancar: lo de hoy enseguida y lo lento detrás. Después, cada pocos minutos. Si algo falla, el bucle sigue igual."""
    for f in (al_momento, lambda: recalcular(caros_tambien=True)):
        try:
            f()
        except Exception as ex:
            sys.stderr.write("first calculation: %s\n" % ex)
    threading.Thread(target=vigilar_pantalla, daemon=True).start()
    noticias.al_dia(nucleo.ahora(), luego=despierta.set)
    bucle()


def bucle():
    while True:
        despierta.wait(CADA_BARATO)
        despierta.clear()
        try:
            recalcular()
        except Exception as ex:  # el bucle no se muere por un fallo puntual
            sys.stderr.write("recalculate: %s\n" % ex)
        noticias.al_dia(nucleo.ahora(), luego=despierta.set)      # cada 4 h, por detrás


def pantalla():
    """¿Está encendida? Con la tapa cerrada el Mac se despierta solo cada minuto o dos, y ahí no hay nadie mirando."""
    try:
        cg = ctypes.CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
        cg.CGMainDisplayID.restype, cg.CGDisplayIsAsleep.argtypes = ctypes.c_uint32, [ctypes.c_uint32]
        return not cg.CGDisplayIsAsleep(cg.CGMainDisplayID())
    except (OSError, AttributeError):
        return True


def vigilar_pantalla(cada=3):
    """Al abrir el Mac, lo de hoy al momento. Antes esperaba a la vuelta siguiente (hasta 3 min) o a que acabara el
    cálculo que se quedó a medias al dormirse (24 dic)."""
    antes, dormido = time.time() - time.monotonic(), False       # el segundo reloj se para cuando el Mac duerme
    while True:
        time.sleep(cada)
        encendida, salto = pantalla(), time.time() - time.monotonic()
        dormido = dormido or not encendida or salto - antes > 20
        antes = salto
        if dormido and encendida:
            dormido = False
            if time.time() - estado["hora"] > 45:
                try:
                    al_momento()
                except Exception as ex:
                    sys.stderr.write("when the Mac woke up: %s\n" % ex)
                despierta.set()


def trozo(bloque, clave=None):
    """Un trozo de lo último que se calculó, o una lista vacía."""
    b = (estado["datos"] or {}).get(bloque)
    return ((b or {}).get(clave) if clave else b) or []


def luego(*rehacer):
    """Rehace los datos por detrás: quien ha pulsado no espera."""
    threading.Thread(target=tras_cambiar, args=(rehacer,), daemon=True).start()
