# -*- coding: utf-8 -*-
"""
La captura rápida (CAPTURA.md): lo que se apunta al vuelo desde el panel, la app, Telegram o la terminal. Aquí solo se añade una línea al
final; quien lo coloca en su sitio y lo quita es el organizador.
"""
import os
import re
import threading

import nucleo

_cerrojo = threading.Lock()
CABECERA = "# Captura rápida\n\nLo que se apunta al vuelo desde el panel de UrsaOS. Claude lo coloca después\nen su sitio (tarea, idea, calendario…) y lo quita de aquí.\n\n"


def apuntar(texto):
    """(¿ha ido?, dónde o por qué no). Una línea, de 500 caracteres como mucho."""
    texto = re.sub(r"\s+", " ", texto or "").strip()[:500]
    if not texto:
        return False, "vacío"
    ruta = nucleo.RUTAS["captura"]
    with _cerrojo:            # dos capturas a la vez no escriben dos cabeceras
        nuevo = not os.path.exists(ruta)
        with open(ruta, "a", encoding="utf-8") as f:
            f.write((CABECERA if nuevo else "") + "- [ ] %s · %s\n" % (nucleo.ahora().strftime("%Y-%m-%d %H:%M"), texto))
    return True, os.path.relpath(ruta, nucleo.DEV) if ruta.startswith(nucleo.DEV) else ruta
