# -*- coding: utf-8 -*-
"""
rutas.py — qué contesta el panel a cada cosa que le pide la app.

Una función por ruta, y las dos tablas al final: LEER (lo que se enseña) y HACER (lo que se pide). Para añadir una: su función y su línea en
la tabla. Quién puede preguntar lo decide la puerta, servidor.py. Se separó de allí el 25 dic 2026.
"""
import base64
import json
import os
import re
import subprocess
import sys
import threading
from datetime import date, datetime, timedelta

import acciones
import adelanto
import agenda
import al_dia
import buscador
import buzon
import camino
import capturas
import cierre
import clases
import config
import constelacion
import cuatri
import cupo
import duda
import hecho
import hojas
import ingles
import momento
import nucleo
import parte
import sesiones
import ventanas

sys.path.insert(0, os.path.join(nucleo.URSA, "automaticas"))
import cambios   # noqa: E402
import preguntas   # noqa: E402
import recolocar   # noqa: E402

BOT = os.path.join(nucleo.URSA, "automaticas", "bot.py")
REORDENAR = os.path.join(nucleo.URSA, "automaticas", "reordenar.py")
_ordenando = threading.Lock()


def preguntar(texto, en_ingles=False):
    """Lo que contestaría el bot de Telegram, para la app del Mac: mismos datos y misma conversación (se puede empezar en
    un sitio y seguir en el otro). En otro proceso, para que un fallo del bot no tire el panel. → {ok, info, cambios?, ir?}"""
    texto = re.sub(r"[ \t]+", " ", texto or "").strip()[:2000]
    if not texto:
        return {"ok": False, "info": "vacío"}
    try:
        r = subprocess.run([sys.executable, BOT, "--app"] + (["--ingles"] if en_ingles and config.C["ingles"] else []), input=texto, capture_output=True, text=True, timeout=140)
        d = json.loads(r.stdout.strip().splitlines()[-1])
        return dict({k: d[k] for k in ("cambios", "ir", "fallo") if d.get(k)}, ok=True, info=str(d["texto"]))
    except (OSError, subprocess.TimeoutExpired):
        return {"ok": True, "info": "Claude ha tardado demasiado: prueba otra vez", "fallo": "tarda"}
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        return {"ok": True, "info": "Claude no ha podido contestar ahora", "fallo": "otro"}


def reordenar(hechas, estudiado):
    """El orden de hoy, rehecho por Claude con lo de ahora (automaticas/reordenar.py). En otro proceso, como la conversación. → {ok, info, fallo?}"""
    pide = json.dumps({"hechas": hechas, "estudiado": estudiado}, ensure_ascii=False)
    try:
        r = subprocess.run([sys.executable, REORDENAR, "--app"], input=pide, capture_output=True, text=True, timeout=110)
        sys.stderr.write(r.stderr[-1500:])                # si contesta algo raro, que quede en el registro del panel
        d = json.loads(r.stdout.strip().splitlines()[-1])
        return {k: d[k] for k in ("ok", "info", "fallo") if k in d}
    except (OSError, subprocess.TimeoutExpired):
        return {"ok": False, "info": "Claude ha tardado demasiado: prueba otra vez", "fallo": "tarda"}
    except (ValueError, KeyError, IndexError, TypeError):
        return {"ok": False, "info": "Claude no ha podido ordenarlo ahora", "fallo": "otro"}


def cambio(cid, que):
    """El «Sí», el «No» y el «Deshacer» de lo que le ha propuesto (cambios.py). `cid` puede ser varios: «a.b»."""
    if que not in ("si", "no", "deshacer") or not cid:
        return False, "petición rara"
    rs = cambios.varios(cid, que, nucleo.ahora())
    return any(ok for _, ok, _ in rs), " ".join(dict.fromkeys(info for _, _, info in rs))


def proponer(p):
    """Lo que pide con el ratón en la semana: arrastrar algo a otra hora o crear algo en un hueco. Pasa por lo mismo que lo que se pide
    hablando (cambios.py): se comprueba, se escribe en cristiano y no se toca nada hasta su «Sí»."""
    t, que, mapa = nucleo.ahora(), str(p.get("que", "")), {}
    if que not in ("mover", "crear"):
        return {"ok": False, "info": "petición rara"}
    if que == "mover":
        ini, titulo = str(p.get("inicio", "")), str(p.get("titulo", ""))
        try:
            d = datetime.strptime(ini, "%Y-%m-%d %H:%M").date()
        except ValueError:
            return {"ok": False, "info": "petición rara"}
        evs = agenda.calendario(d, d)
        suyos = [x for x in (evs if isinstance(evs, list) else []) if x["inicio"] == ini and titulo in (x["titulo"], x.get("titulo_corto"))]
        if len(suyos) != 1:
            return {"ok": False, "info": "Eso ya no está donde estaba. Mira otra vez la semana"}
        mapa = {"E1": suyos[0]}
    try:
        return {"ok": True, "cambio": cambios.proponer(dict(p, evento="E1"), mapa, t)}
    except cambios.No as ex:
        return {"ok": False, "info": str(ex).rstrip(".")}


_tandas = {}              # asignatura → el proceso que le prepara más preguntas


def test(p):
    """El /test del bot, para la app: las mismas preguntas y el mismo repaso (se guardan juntas)."""
    nucleo.refrescar_curso()
    hoy, que, asig = nucleo.ahora().date(), str(p.get("que", "")), str(p.get("asig", ""))
    if que == "lista":
        return {"ok": True, "lista": preguntas.app_lista(hoy)}
    if que == "empezar" and asig not in nucleo.ASIGNATURAS:
        return {"ok": False, "info": "no conozco esa asignatura"}
    r = preguntas.app(que, p, hoy)
    if r is None:
        return {"ok": False, "info": "esa pregunta ya ha pasado"}
    if que == "empezar":
        r["preparando"] = _preparar(asig, hoy)
    return dict(r, ok=True)


def leer_test(q):
    """El test para llevárselo: la lista o, de una asignatura, varios con sus respuestas. Los corrige el iPhone: por carta serían quince segundos por toque."""
    nucleo.refrescar_curso()
    hoy, asig = nucleo.ahora().date(), q.get("asig", "")
    if q.get("que") == "lista":
        return {"lista": preguntas.app_lista(hoy)}
    ts = preguntas.tandas(asig, hoy) if asig in nucleo.ASIGNATURAS else []
    return {"tandas": ts, "espera": not ts and preguntas.permitidas(asig, hoy) is not None}


def hacer_test_hecho(p):
    """Una contestada en el iPhone. Con el Mac apagado llega días después: cuenta el día en que la contestó. O «mas»: allí ya no le quedan."""
    hoy = nucleo.ahora().date()
    if p.get("que") == "mas":
        nucleo.refrescar_curso()
        return {"ok": True, "preparando": p.get("asig") in nucleo.ASIGNATURAS and _preparar(p["asig"], hoy)}
    try:
        dia = min(max(date.fromisoformat(str(p.get("dia", ""))), hoy - timedelta(days=8)), hoy)
    except ValueError:
        dia = hoy
    asig = preguntas.anotar(str(p.get("id", "")), p.get("n"), p.get("como"), dia)
    if asig:
        _preparar(asig, hoy)
    return {"ok": bool(asig), "info": "" if asig else "esa pregunta ya no está"}


def _preparar(asig, hoy):
    """Si quedan pocas, más preguntas por detrás (dos llamadas a Claude; preguntas.py pone el tope del día). ¿Las está sacando?"""
    if preguntas.permitidas(asig, hoy) is not None or preguntas.quedan(asig, hoy)[0] >= preguntas.QUEDAN_POCAS or os.environ.get("URSA_NO_LANZAR"):
        return False
    if asig not in _tandas or _tandas[asig].poll() is not None:
        _tandas[asig] = subprocess.Popen([sys.executable, preguntas.__file__, "--preparar", asig], stdin=subprocess.DEVNULL,
                                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return True


def sin_mente(x):
    """Lo que sale de este Mac hacia el iPhone, aunque vaya cerrado (cartero.swift): de Mente, nada. También cada respuesta suelta (servidor.py)."""
    if isinstance(x, dict):
        return {k: sin_mente(v) for k, v in x.items()}
    return [sin_mente(v) for v in x if not (isinstance(v, dict) and v.get("de_mente"))] if isinstance(x, list) else x


def sin_lo_privado(d):
    """El sobre con todo, además sin el diario ni las promesas."""
    return sin_mente(dict(d, estado={k: v for k, v in (d["estado"] or {}).items() if k not in ("promesas", "diario")}))


PARA_LA_APP = {k: os.path.join(cambios.ESTADO, f) for k, f in (("charla", "bot-historial.json"), ("cambios", "cambios.json"),
                                                               ("avisos", "avisos.json"), ("estudio", "estudio-app.json"), ("estilo", "estilo.json"))}


def foto_del_carrete(q):
    """Una de las fotos del mundo Carrete, en pequeño: los widgets y el iPhone no ven esta carpeta (carrete/fotos.swift)."""
    i = q.get("id", "")
    if not re.fullmatch(r"[0-9a-f]{16}", i):
        return {"ok": False}
    try:
        with open(os.path.join(cambios.ESTADO, "carrete", i + "-chica.jpg"), "rb") as f:
            return {"ok": True, "jpg": base64.b64encode(f.read()).decode()}
    except OSError:
        return {"ok": False}


def leer_json(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return []


def leer_estado(q):
    if al_dia.estado["datos"] is None:   # recién arrancado: espera al primer cálculo, sin repetirlo
        al_dia.primer_calculo()
    return al_dia.estado["datos"]


def leer_app(q):
    """Todo junto para la app del iPhone, que no ve los ficheros del Mac; sin lo privado si es para un sobre de iCloud."""
    if al_dia.estado["datos"] is None:
        al_dia.primer_calculo()
    d = dict({k: leer_json(f) for k, f in PARA_LA_APP.items()}, estado=al_dia.estado["datos"], clases=clases.lista(nucleo.ahora()),
             discreto=os.path.exists(os.path.join(cambios.ESTADO, "discreto")),      # para los widgets del Mac (discreto.swift)
             cupo=cupo.sabido(nucleo.ahora()))
    return sin_lo_privado(d) if q.get("para") == "sobre" else d


def hacer_abrir(p):
    accion = str(p.get("accion", ""))
    ok, info = acciones.lanzar(accion, p, lejos=p["_lejos"], repos=[r["ruta"] for r in al_dia.trozo("proyectos", "lista")])
    if ok:
        acciones.contar_uso(accion)
    return {"ok": ok, "info": info}


def hacer_abrir_fichero(p):
    ok, info = buscador.abrir_fichero(str(p.get("ruta", "")))
    return {"ok": ok, "info": info}


def hacer_hecho(p, fn=hecho.marcar):
    ok, r = fn(str(p.get("fichero", "")), str(p.get("id", "")))
    if ok:
        al_dia.luego("hecho_semana")
    return dict(r, ok=ok)


def hacer_recolocar(p):
    """Sitio para los bloques que se quedaron sin hacer. Solo lo propone."""
    cs, info = recolocar.proponer(nucleo.ahora(), bool(p.get("otro")))
    return {"ok": True, "info": info, "cambios": cs}


def hacer_cierre(p):
    """El plan de mañana, con su visto bueno."""
    ok, info = cierre.guarda(p, nucleo.ahora())
    if ok:
        al_dia.luego("cierre", "hoy_por_orden")
    return {"ok": ok, "info": info}


def hacer_reordenar(p):
    """El botón «Reordenar» de Hoy, y el «Deshacer» de después. Contesta con lo de hoy ya rehecho: quien lo pulsa lo ve al momento."""
    if not _ordenando.acquire(blocking=False):
        return {"ok": False, "info": "Ya lo estoy ordenando"}
    try:
        if p.get("quitar"):
            try:
                os.remove(momento.ruta_reordenado())
            except FileNotFoundError:
                pass
            r = {"ok": True, "info": ""}
        else:
            a = (al_dia.estado["datos"] or {}).get("actividad")
            suya = next((x for x in (a.get("areas") if isinstance(a, dict) else None) or [] if x.get("area") == config.area_de_estudios()), {})
            r = reordenar([x for x in p.get("hechas") or [] if isinstance(x, str)][:20], suya.get("minutos") or 0)
        if r["ok"]:
            al_dia.al_momento()
        return r
    finally:
        _ordenando.release()


def hacer_cambio(p):
    """Lo que se propuso en la conversación: sí, no o deshacer."""
    ok, info = cambio(str(p.get("id", "")), str(p.get("que", "")))
    if ok and p.get("que") != "no":
        al_dia.luego("hecho_semana")
    return {"ok": ok, "info": info}


def hacer_bloque(p):
    """El ✓ de un bloque del camino a los finales, en su plan."""
    ok, info = camino.marcar(str(p.get("asig", "")), str(p.get("id", "")), bool(p.get("hecho")))
    if ok:
        camino.poner(al_dia.estado["datos"], p["id"], bool(p.get("hecho")))
        al_dia.luego()
    return {"ok": ok, "info": info}


def hacer_clases(p):
    """Coger el audio de una clase y pasarlo a texto; o la lista que ve la app en Notas de Voz, si macOS no deja al panel."""
    if p.get("que") == "grabaciones":
        ok, info = clases.guardar_grabaciones(p.get("lista"))
        return {"ok": ok, "info": info}
    ok, info = clases.preparar(str(p.get("id", "")), nucleo.ahora(), p.get("que") == "es-esta")
    return {"ok": ok, "info": info}


def hacer_buzon(p):
    ok, info, enlace = buzon.guardar(str(p.get("tipo", "")), str(p.get("texto", "")), str(p.get("version", "")))
    return {"ok": ok, "info": info, "enlace": enlace, "hay": len(buzon.pendientes())}


def hacer_captura(p):
    ok, info = capturas.apuntar(str(p.get("texto", "")))
    if ok:
        al_dia.luego()
    return {"ok": ok, "info": info}


# Lo que además puede pedir el iPhone está en Carta.vale (app/fuentes/nucleo/cartero.swift)
LEER = {
    "/api/estado": leer_estado,
    "/api/app": leer_app,
    "/api/adelanto": lambda q: sin_mente(adelanto.todo(nucleo.ahora(), al_dia.trozo("plazos", "lista"), al_dia.trozo("asignaturas"), leer_test)),
    "/api/carrete": foto_del_carrete,
    "/api/cuatri": lambda q: cuatri.todo(al_dia.trozo("asignaturas")),      # se pide al abrirlo, no cada 3 minutos
    "/api/oficina": lambda q: sesiones.oficina(nucleo.ahora()),      # cada pocos segundos, mientras se mira
    "/api/clases": lambda q: clases.lista(nucleo.ahora()),
    "/api/test": leer_test,
    "/api/semana": lambda q: ventanas.semana(q.get("lunes", ""), al_dia.trozo("plazos", "lista")),
    "/api/mes": lambda q: ventanas.mes(q.get("mes", ""), al_dia.trozo("plazos", "lista")),
    "/api/baraja": lambda q: ingles.baraja() if q.get("asig") == "ingles" else ventanas.baraja(q.get("asig", ""), q.get("de", "")),
    "/api/cierre": lambda q: cierre.mira(nucleo.ahora(), al_dia.estado["datos"]),
    "/api/constelacion": lambda q: constelacion.mira(),
    "/api/cupo": lambda q: cupo.mira(nucleo.ahora()),      # al momento; si es viejo, lo pregunta aparte
    "/api/hojas": lambda q: hojas.de(q.get("asig", "")),
    "/api/actividad": lambda q: ventanas.actividad(al_dia.trozo("proyectos", "lista"), buscador.es_privada),
    "/api/parte": lambda q: parte.de(q.get("de", "hoy"), nucleo.ahora(), al_dia.trozo("proyectos", "lista")),
    "/api/revision": lambda q: ventanas.revision(q.get("de", "")),
    "/api/buscar": lambda q: {"resultados": buscador.buscar(q.get("q", "")[:100])},
    "/api/duda": lambda q: duda.buscar(q.get("q", "")[:200], q.get("mas", "")[:300], q.get("asig", "")),      # en qué apunte está
    "/api/apunte": lambda q: duda.apunte(q.get("ruta", ""), q.get("linea", ""), q.get("q", "")[:200]),
}
HACER = {
    "/api/abrir": hacer_abrir,
    "/api/abrir-fichero": hacer_abrir_fichero,
    "/api/hecho": hacer_hecho,
    "/api/hecho-deshacer": lambda p: hacer_hecho(p, hecho.deshacer),
    "/api/preguntar": lambda p: preguntar(str(p.get("texto", "")), bool(p.get("ingles"))),
    "/api/proponer": proponer,
    "/api/recolocar": hacer_recolocar,
    "/api/reordenar": hacer_reordenar,
    "/api/cambio": hacer_cambio,
    "/api/cierre": hacer_cierre,
    "/api/bloque": hacer_bloque,
    "/api/clases": hacer_clases,
    "/api/test": test,
    "/api/test-hecho": hacer_test_hecho,
    "/api/buzon": hacer_buzon,
    "/api/captura": hacer_captura,
}
