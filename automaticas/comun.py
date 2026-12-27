# -*- coding: utf-8 -*-
"""
comun.py — lo que usan todas las piezas del bot (bot.py): apuntar en el registro, leer y guardar sus ficheros de estado/, lo que está encendido
en bot.json y mandar un mensaje. Se separó de bot.py el 25 dic 2026.
"""
import html
import json
import os
import re
import sys
from datetime import datetime

AQUI = os.path.dirname(os.path.abspath(__file__))
URSA = os.path.dirname(AQUI)
ESTADO = os.environ.get("URSA_ESTADO", os.path.join(URSA, "estado"))
sys.path[:0] = [p for p in (AQUI, os.path.join(URSA, "panel")) if p not in sys.path]
import config  # noqa: E402
import nucleo  # noqa: E402
import telegram  # noqa: E402

DIAS = ["lun", "mar", "mié", "jue", "vie", "sáb", "dom"]
PRIVADO = config.calladas()
OPCIONES = {"marcar": False, "empujon": False, "test": False}     # estado/bot.json las cambia


def log(texto):
    print("%s [bot] %s" % (datetime.now().strftime("%Y-%m-%d %H:%M:%S"), texto), flush=True)


def leer_json(nombre, por_defecto):
    try:
        with open(os.path.join(ESTADO, nombre), encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, type(por_defecto)) else por_defecto
    except (OSError, ValueError):
        return por_defecto


def guardar_json(nombre, d):
    ruta = os.path.join(ESTADO, nombre)
    os.makedirs(ESTADO, exist_ok=True)
    with open(ruta + ".tmp", "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    os.replace(ruta + ".tmp", ruta)


def opciones(hoy=None):
    """Lo encendido hoy en bot.json: true, o un día «AAAA-MM-DD» que ya haya llegado. Cualquier otra cosa, apagado."""
    d, hoy = leer_json("bot.json", {}), (hoy or nucleo.ahora().date()).isoformat()
    def vale(v):
        return v is True or (isinstance(v, str) and bool(re.fullmatch(r"\d{4}-\d\d-\d\d", v)) and v <= hoy)
    return {k: vale(d.get(k)) for k in OPCIONES}


def e(s, n=90):
    return html.escape(nucleo.recorta(str(s or ""), n))


def sin_html(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s))


def mandar(texto, botones=None):
    d = {"chat_id": telegram.chat_id(), "text": texto[:4000], "parse_mode": "HTML", "disable_web_page_preview": True}
    if botones:
        d["reply_markup"] = {"inline_keyboard": botones}
    try:
        return telegram.api("sendMessage", d)
    except telegram.ErrorTelegram as ex:
        if "parse" not in str(ex).lower():
            raise
        d.pop("parse_mode")
        d["text"] = html.unescape(re.sub(r"<[^>]+>", "", texto))[:4000]
        return telegram.api("sendMessage", d)
