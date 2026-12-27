"""
hecho.py — marcar como hecho desde el panel (12 oct).

Una tarea de RECORDATORIOS.md (la uni) o de TAREAS.md (lo demás) pasa de [ ] a [x]: solo esa fila, buscada
por su huella; si ya no está igual, no se toca nada. Después se completa en Recordatorios de Apple, pero
solo si hay UNO que case (fecha cercana y las mismas palabras clave): los títulos de Apple no son los del
fichero y no se adivina. Y se apunta en estado/hechos.json, para que organizar o el Cierre del día le
pregunten qué tal fue (solo de lo importante) y comprueben que todo cuadra: fichero, Apple e historial.

Se puede deshacer: la fila vuelve a [ ], el recordatorio se reabre y se quita de hechos.json.
"""

import json
import os
import re
import threading
from datetime import date, datetime

import agenda
import config
import nucleo

HECHOS = nucleo.RUTAS["hechos"]
RJS = nucleo.RECORDATORIOS_JS
# Para las pruebas: solo se miran los recordatorios de Apple cuyo título lleve esta marca
APPLE_SOLO = os.environ.get("URSA_APPLE_SOLO", "")
_cerrojo = threading.Lock()
# En qué listas de Apple se busca: lo de TAREAS.md, en las `listas_fuera` de ursaos.json; lo de los estudios, en las demás. «UrsaOS» son avisos del correo, no tareas: nunca. (12 oct: en la prueba,
# una tarea de TAREAS casó con un recordatorio de la uni solo por compartir palabras.)
LISTAS_FUERA = tuple(config.C["listas_fuera"])
LISTAS_NUNCA = ("UrsaOS",)


def _lista_vale(clave, lista):
    if lista in LISTAS_NUNCA:
        return False
    return lista in LISTAS_FUERA if clave == "tareas" else lista not in LISTAS_FUERA


def _ruta(clave):
    return {"recordatorios": nucleo.RUTAS["recordatorios"], "tareas": nucleo.RUTAS["tareas"]}.get(clave)


def _cambiar_fila(ruta, huella, de, a):
    """Cambia la marca de la ÚNICA fila con esa huella, de `de` a `a`. → (ok, info, fila nueva)."""
    for _ in range(2):   # si el fichero cambia mientras tanto (una sesión de Claude), se intenta otra vez
        texto = nucleo.leer(ruta)
        if not texto:
            return False, "no encuentro el fichero", None
        lineas = texto.split("\n")
        donde = [i for i, l in enumerate(lineas) if l.startswith("|") and nucleo.huella(l) == huella]
        if len(donde) != 1:
            return False, "esa tarea ya no está igual en el fichero: recarga el panel", None
        i = donde[0]
        if nucleo.casilla(nucleo.celdas(lineas[i]), True) != de:
            return False, "esa tarea ya está %s" % ("hecha" if de == "[ ]" else "pendiente"), None
        lineas[i] = re.sub(r"^\|[^|]*\|", "| %s |" % a, lineas[i])   # venga como venga la casilla, queda bien puesta
        if nucleo.leer(ruta) != texto:
            continue
        tmp = ruta + ".panel-tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write("\n".join(lineas))
        os.chmod(tmp, os.stat(ruta).st_mode & 0o777)
        os.replace(tmp, ruta)
        return True, "ok", lineas[i]
    return False, "el fichero estaba cambiando: prueba otra vez", None


def _apple_pendientes():
    """Los pendientes de Apple vencidos o de los próximos 10 días: [{fecha, lista, titulo}]."""
    out = nucleo.ejecutar(["osascript", "-l", "JavaScript", RJS, "10"], timeout=25) or ""
    lista = []
    for linea in out.splitlines():
        m = re.match(r"^(\d{4}-\d{2}-\d{2}) \S+ \| (.+?) \| (.+?)(?: ⚠ vencido)?$", linea)
        if m and (not APPLE_SOLO or APPLE_SOLO in m.group(3)):
            lista.append({"fecha": m.group(1), "lista": m.group(2), "titulo": m.group(3)})
    return lista


def apple_buscar(clave, titulo, fecha, pendientes):
    """El recordatorio de Apple que es esta tarea, o None si no hay uno claro. Casa si la fecha está a 3 días
    o menos y comparten al menos 2 palabras clave y la mitad de las del fichero; si empatan dos, ninguno."""
    p = nucleo.palabras(titulo)
    cand = []
    for r in pendientes:
        if not _lista_vale(clave, r["lista"]):
            continue
        if fecha and abs((date.fromisoformat(r["fecha"]) - date.fromisoformat(fecha)).days) > 3:
            continue
        comunes = len(p & nucleo.palabras(r["titulo"]))
        if comunes >= 2 and comunes >= len(p) / 2:
            cand.append((comunes, r["titulo"]))
    cand.sort(key=lambda x: -x[0])
    if not cand or (len(cand) > 1 and cand[0][0] == cand[1][0]):
        return None
    return cand[0][1]


CADA_DIA = re.compile(r"cada d[ií]a|todos los d[ií]as", re.I)


def _leer_hechos():
    try:
        with open(HECHOS, encoding="utf-8") as f:
            l = json.load(f)
        return l if isinstance(l, list) else []
    except (OSError, ValueError):
        return []


def _guardar_hechos(lista):
    os.makedirs(os.path.dirname(HECHOS), exist_ok=True)
    with open(HECHOS + ".tmp", "w", encoding="utf-8") as f:
        json.dump(lista, f, ensure_ascii=False, indent=1)
    os.replace(HECHOS + ".tmp", HECHOS)


def marcar(clave, huella):
    """[ ] → [x], Apple y hechos.json. → (ok, {info, id, titulo, apple})."""
    ruta = _ruta(clave)
    if not ruta or not re.fullmatch(r"[0-9a-f]{12}", huella or ""):
        return False, {"info": "petición rara"}
    # Lo de cada día (una pastilla) no se cierra con un toque: marcar la de hoy cerraría el tratamiento entero
    f = next((x for x in nucleo.filas_de_tabla(nucleo.leer(ruta) or "", "[ ]") if nucleo.huella(x["linea"]) == huella), None)
    if f and CADA_DIA.search(nucleo.titulo_de(f["que"])[1]):
        return False, {"info": "eso es de cada día y así lo cerrarías del todo; si ya ha terminado, díselo a Claude"}
    with _cerrojo:
        ok, info, fila = _cambiar_fila(ruta, huella, "[ ]", "[x]")
        if not ok:
            return False, {"info": info}
        f = nucleo.filas_de_tabla(fila)[0]
        emoji, tit = nucleo.titulo_de(f["que"])
        d = nucleo.fecha_iso(f["fecha"])
        apple = apple_buscar(clave, tit, d.isoformat() if d else "", _apple_pendientes())
        if apple:
            r = nucleo.ejecutar(["osascript", "-l", "JavaScript", RJS, "completar", apple], timeout=25) or ""
            if not r.startswith("Hecho"):
                apple = None
        tipo = ("tarea" if clave == "tareas" else "examen" if agenda.es_examen(emoji, tit, f["que"])
                else "entrega" if agenda.es_entrega(emoji, tit, f["que"]) else "plazo")
        hechos = _leer_hechos()
        hechos.append({"id": nucleo.huella(fila), "fichero": clave, "cuando": datetime.now().strftime("%Y-%m-%d %H:%M"),
                       "titulo": tit, "fecha": d.isoformat() if d else "", "tipo": tipo,
                       "asignatura": nucleo.asignatura_de(tit) if clave == "recordatorios" else None,
                       "apple": {"estado": "hecho" if apple else "sin cuadrar", "titulo": apple},
                       "preguntado": False, "cuadrado": False})
        _guardar_hechos(hechos)
    return True, {"info": "hecho", "id": nucleo.huella(fila), "titulo": tit, "apple": apple}


def deshacer(clave, huella):
    """[x] → [ ], reabre en Apple lo que se completó y lo quita de hechos.json."""
    ruta = _ruta(clave)
    if not ruta or not re.fullmatch(r"[0-9a-f]{12}", huella or ""):
        return False, {"info": "petición rara"}
    with _cerrojo:
        ok, info, _ = _cambiar_fila(ruta, huella, "[x]", "[ ]")
        if not ok:
            return False, {"info": info}
        hechos = _leer_hechos()
        e = next((x for x in reversed(hechos) if x.get("id") == huella and x.get("fichero") == clave), None)
        if e and e["apple"]["estado"] == "hecho" and e["apple"]["titulo"]:
            nucleo.ejecutar(["osascript", "-l", "JavaScript", RJS, "reabrir", e["apple"]["titulo"]], timeout=25)
        if e:
            hechos.remove(e)
            _guardar_hechos(hechos)
    return True, {"info": "deshecho"}
