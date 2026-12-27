#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
voz.py — pasa a texto una nota de voz del bot, en el Mac y sin internet (23 dic 2026). Lo lanza bot.py con el Python del
transcriptor de clases, que es el que tiene mlx-whisper y el modelo ya bajado.

  <un Python con mlx-whisper> voz.py nota.oga   →  {"texto": "..."}  («» si no se oye nada)
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import config   # noqa: E402

MODELO = "mlx-community/whisper-large-v3-turbo"
# Lo que se le suele decir («pista_voz» en ursaos.json): sin esto, las palabras raras de una asignatura salen mal escritas. Corto a propósito: con una lista larga,
# Whisper mete palabras que nadie ha dicho.
PISTA = config.C["pista_voz"] or "¿Qué tengo hoy? Recuérdame llamar mañana a las diez. Apunta: comprar pan." + "".join(" Hazme un test de %s." % a[1] for a in config.C["asignaturas"][:3])
# Lo que Whisper se inventa cuando no hay voz
INVENTOS = re.compile(r"^\W*(gracias por ver(?: el v[ií]deo)?|subt[ií]tulos? (?:realizados )?por.*|suscr[ií]bete.*|amara\.org.*|m[uú]sica|gracias)\W*$", re.I)
SILENCIO = 0.003          # volumen medio del trozo más alto, de 0 a 1


def hay_voz(audio, trozo=8000):
    """¿Suena algo en algún medio segundo? Una nota en silencio no se transcribe."""
    n = len(audio)
    return any(float((audio[i:i + trozo] ** 2).mean()) ** 0.5 > SILENCIO for i in range(0, n, trozo) if n)


def es_eco(texto):
    """¿Ha repetido la pista en vez de lo que se oye? Pasa con audios malos. Las frases cortas no cuentan: puede haberlas dicho."""
    p = lambda s: re.findall(r"\w+", s.lower())
    t, pista = p(texto), p(PISTA)
    if len(t) < 8:
        return False
    tres = lambda x: [tuple(x[i:i + 3]) for i in range(len(x) - 2)]
    de_pista = set(tres(pista))
    return sum(x in de_pista for x in tres(t)) > 0.5 * len(tres(t))


def limpiar(texto):
    texto = re.sub(r"\s+", " ", texto or "").strip()
    return "" if INVENTOS.match(texto) else texto


if __name__ == "__main__":
    import mlx_whisper
    import numpy as np
    from mlx_whisper.audio import load_audio
    audio = np.array(load_audio(sys.argv[1]))
    texto = ""
    if hay_voz(audio):
        oir = lambda pista: limpiar(mlx_whisper.transcribe(audio, path_or_hf_repo=MODELO, language="es", initial_prompt=pista,
                                                           condition_on_previous_text=False, verbose=None)["text"])
        texto = oir(PISTA)
        if es_eco(texto):
            texto = oir(None)
    print(json.dumps({"texto": texto}, ensure_ascii=False))
