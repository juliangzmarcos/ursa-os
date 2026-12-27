# -*- coding: utf-8 -*-
"""
entrada.py — lo que se suelta en la app o en el panel, a la carpeta de entrada: una copia, sin pisar ni borrar nada.
"""
import os
import secrets
import threading

import clases
import nucleo

# Lo que se arrastra a la carpetita del panel (11 oct) se COPIA a universidad/entrada/ con su nombre tal cual:
# los nombres los pone organizar, que además manda a la Papelera el duplicado de Descargas o el Escritorio.
# Es la segunda escritura del panel: solo en esa carpeta, sin pisar nunca un archivo y sin borrar nada.
ENTRADA = os.environ.get("URSA_ENTRADA", os.path.join(nucleo.UNI, "entrada"))
MAX_ENTRADA = 2 * 1024 ** 3   # 2 GB: un audio de clase de hora y media ronda los 100 MB
_cerrojo_entrada = threading.Lock()


def nombre_libre(carpeta, nombre):
    """El nombre tal cual o, si ya existe, con -2, -3… delante de la extensión: nunca se pisa nada."""
    base, ext = os.path.splitext(nombre)
    ruta, n = os.path.join(carpeta, nombre), 2
    while os.path.exists(ruta):
        ruta, n = os.path.join(carpeta, "%s-%d%s" % (base, n, ext)), n + 1
    return ruta


def guardar_en_entrada(nombre, largo, leer, clase=None):
    """`clase` (24 dic): None, a la entrada tal cual; un id, a la carpeta de esa clase; "auto", a la de su hora (la foto o el audio la llevan)."""
    nombre = os.path.basename(str(nombre).replace("\\", "/")).strip()
    if not nombre or nombre.startswith(".") or len(nombre) > 200 or "\x00" in nombre:
        return False, "nombre no válido"
    if not 0 < largo <= MAX_ENTRADA:
        return False, "vacío o de más de 2 GB"
    if not os.path.isdir(ENTRADA):        # recién instalado aún no está: se hace, si están sus estudios
        if not os.path.isdir(os.path.dirname(ENTRADA)):
            return False, "no existe la carpeta entrada/"
        os.makedirs(ENTRADA, exist_ok=True)
    tmp = os.path.join(ENTRADA, ".subiendo-" + secrets.token_hex(6))   # oculto: organizar no lo ve a medias
    try:
        with open(tmp, "wb") as f:
            quedan = largo
            while quedan:
                trozo = leer(min(quedan, 1 << 20))
                if not trozo:
                    raise OSError("la copia se cortó a medias")
                f.write(trozo)
                quedan -= len(trozo)
        carpeta = ENTRADA
        if clase is not None:
            cid = clases.carpeta_para("" if clase == "auto" else clase, tmp, nucleo.ahora(), nombre)
            if clase != "auto" and not cid:
                raise OSError("no sé qué clase es esa")
            if cid:
                carpeta = os.path.join(ENTRADA, cid)
                os.makedirs(carpeta, exist_ok=True)
        with _cerrojo_entrada:            # dos con el mismo nombre a la vez tampoco se pisan
            ruta = nombre_libre(carpeta, nombre)
            os.rename(tmp, ruta)
    except OSError as ex:
        try:
            os.unlink(tmp)                # solo el temporal de esta copia
        except OSError:
            pass
        return False, str(ex)
    return True, os.path.basename(ruta) if clase is None else os.path.relpath(ruta, ENTRADA)
