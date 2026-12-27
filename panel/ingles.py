# -*- coding: utf-8 -*-
"""
ingles.py — practicar inglés en la conversación de la app (25 dic 2026): que conteste en inglés, corrija, y haya que seguirle en inglés.

Claude contesta en inglés y, aparte, dice qué estaba mal: una línea ARREGLO por fallo. Aquí se comprueba que el fallo esté de verdad en lo que
ha escrito (lo que no, se tira) y se guarda en estado/ingles.json. De ahí salen las tarjetas de «Repaso»: lo que ha fallado él, no una lista de libro.
"""
import json
import os
import re

import config
import nucleo

FICHERO = os.path.join(os.environ.get("URSA_ESTADO", os.path.join(config.URSA, "estado")), "ingles.json")
A_LA_VEZ = 2                     # correcciones por mensaje: con más, desanima
CABEN = 300
MODO = """

ENGLISH MODE. They want to practise their English with you (level “NIVEL”), and this overrides the above on the language and on how you finish:
- Answer in simple, natural English, 1 to 3 sentences, to what they tell you: a real conversation, not a lesson. End with ONE short question so they keep going.
- If they write in another language, tell them how to say it in English and encourage them to say it that way.
- If you propose a change, the sentence goes in English and the CAMBIO line, as always.
- Don’t comment in your answer on what they got wrong: put it at the end, each mistake on ONE separate line and TWO at most, only what really sounds wrong
  (not style, nor commas, nor capitals, nor words with several good options):
  ARREGLO {"mal": "the bit exactly as they wrote it", "bien": "how to say it", "por": "why, in ten simple words"}
  If there’s nothing to correct, no line at all."""
ARREGLO = re.compile(r"^[ \t`*\-]*ARREGLO:?\s*(\{.*?\})[ \t`*]*$", re.M)


def instrucciones():
    return MODO.replace("«NIVEL»", str(config.C["ingles"]))


def con_arreglos(sale, suyo):
    """Lo que ha dicho Claude → (texto sin las líneas ARREGLO, los arreglos que están de verdad en lo que él ha escrito)."""
    out, dicho = [], nucleo.normal(suyo)
    for j in ARREGLO.findall(sale):
        try:
            x = {k: re.sub(r"\s+", " ", str(json.loads(j).get(k) or "")).strip()[:200] for k in ("mal", "bien", "por")}
        except (ValueError, AttributeError):
            continue
        if x["mal"] and x["bien"] and nucleo.normal(x["mal"]) != nucleo.normal(x["bien"]) and nucleo.normal(x["mal"]) in dicho:
            out.append(x)
    return re.sub(r"\n{3,}", "\n\n", re.sub(r"^[ \t`*\-]*ARREGLO\b.*$", "", sale, flags=re.M)).strip(), out[:A_LA_VEZ]


def leer():
    try:
        with open(FICHERO, encoding="utf-8") as f:
            return [x for x in json.load(f) if isinstance(x, dict) and x.get("mal") and x.get("bien")]
    except (OSError, ValueError, TypeError):
        return []


def guardar(arreglos, t):
    """Se apuntan; si alguno ya estaba, cuenta una vez más y pasa delante."""
    if not arreglos:
        return
    l = leer()
    for a in arreglos:
        ya = next((x for x in l if nucleo.normal(x["bien"]) == nucleo.normal(a["bien"])), None)
        if ya:
            l.remove(ya)
        l.append(dict(a, veces=(ya or {}).get("veces", 0) + 1, cuando=t.strftime("%Y-%m-%d")))
    os.makedirs(os.path.dirname(FICHERO), exist_ok=True)
    nucleo.escribir(FICHERO, json.dumps(l[-CABEN:], ensure_ascii=False, indent=1) + "\n")


def cuantas():
    return len(leer())


def baraja():
    """Sus fallos, en tarjetas: delante lo que dijo; detrás, cómo se dice. Los que más repite, primero."""
    l = sorted(reversed(leer()), key=lambda x: -x.get("veces", 1))
    return {"asig": "ingles", "nombre": "My English", "lista": [
        {"q": x["mal"], "a": x["bien"] + (" · " + x["por"] if x.get("por") else ""), "di": x["bien"], "tipo": "arreglo", "tema": "How do you say it properly?"} for x in l]}
