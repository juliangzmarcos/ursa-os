#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
lanzar.py ORDEN… — se convierte en ese programa, con los permisos de macOS a su propio nombre (25 dic 2026).

macOS apunta el permiso del calendario a quien ha abierto el programa. Si fuera la app, que no lleva una firma de Apple, habría que volver a darlo
cada vez que se actualiza. Así cada pieza tiene el suyo, igual que cuando las arrancaba launchd. El permiso se sigue pidiendo: solo cambia a quién.
"""
import ctypes
import os
import sys


def ser(orden):
    try:
        c, at = ctypes.CDLL(None), ctypes.c_void_p()
        c.posix_spawnattr_init(ctypes.byref(at))
        c.posix_spawnattr_setflags(ctypes.byref(at), ctypes.c_short(0x40))       # SETEXEC: en vez de abrir otro proceso, este pasa a serlo
        c.responsibility_spawnattrs_setdisclaim(ctypes.byref(at), 1)
        lista = lambda xs: (ctypes.c_char_p * (len(xs) + 1))(*xs, None)      # noqa: E731
        c.posix_spawn(None, os.fsencode(orden[0]), None, ctypes.byref(at), lista([os.fsencode(x) for x in orden]), lista([k + b"=" + v for k, v in os.environb.items()]))
    except AttributeError:          # un macOS que ya no lo tenga
        pass
    os.execv(orden[0], orden)       # solo se llega aquí si no ha podido: sin lo del nombre, pero en marcha


if __name__ == "__main__":
    ser(sys.argv[1:])
