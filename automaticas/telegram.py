#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
telegram.py — el bot de UrsaOS en Telegram. Solo habla con quien lo ha instalado.

  python3 telegram.py chat               → busca tu /start y apunta su chat (una vez)
  python3 telegram.py comprobar          → ¿está todo para que funcione? (no manda nada)
  python3 telegram.py enviar [--silencio] < texto   → le manda el texto (HTML de Telegram)

🔒 El token vive en el Llavero (servicio «ursaos-telegram», lo guardó él con `security`) y nunca se
   escribe en ningún sitio ni sale por pantalla. Su chat, en estado/telegram.json (fuera de git).

Sin abrir nada a internet: es el Mac quien pregunta a Telegram (getUpdates), no al revés.
"""
import html
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ESTADO = os.environ.get("URSA_TELEGRAM", os.path.join(URSA, "estado", "telegram.json"))
API = "https://api.telegram.org/bot%s/%s"


class ErrorTelegram(Exception):
    pass


def token():
    r = subprocess.run(["security", "find-generic-password", "-a", os.environ.get("USER", ""),
                        "-s", "ursaos-telegram", "-w"], capture_output=True, text=True)
    if r.returncode != 0 or not r.stdout.strip():
        raise ErrorTelegram("the token isn’t in the Keychain (service “ursaos-telegram”)")
    return r.stdout.strip()


def api(metodo, datos=None, timeout=30):
    """Llama a la Bot API. Los errores nunca llevan la URL (lleva el token dentro)."""
    req = urllib.request.Request(API % (token(), metodo), data=json.dumps(datos or {}).encode(),
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            res = json.load(r)
    except urllib.error.HTTPError as e:
        try:
            res = json.load(e)
        except ValueError:
            raise ErrorTelegram("%s: HTTP %d" % (metodo, e.code)) from None
    except (urllib.error.URLError, OSError) as e:
        raise ErrorTelegram("%s: no connection (%s)" % (metodo, getattr(e, "reason", e))) from None
    if not res.get("ok"):
        raise ErrorTelegram("%s: %s" % (metodo, res.get("description", "error")))
    return res["result"]


def bajar(file_id, destino, tope=20 * 1024 * 1024):
    """Baja un fichero que él ha mandado al bot (una nota de voz). Como en api(): la URL lleva el token y no sale en los errores."""
    f = api("getFile", {"file_id": file_id})
    if not f.get("file_path") or f.get("file_size", 0) > tope:
        raise ErrorTelegram("getFile: it can’t be downloaded")
    try:
        with urllib.request.urlopen("https://api.telegram.org/file/bot%s/%s" % (token(), f["file_path"]), timeout=60) as r, open(destino, "wb") as out:
            out.write(r.read(tope))
    except (urllib.error.URLError, OSError) as e:
        raise ErrorTelegram("the file didn’t download (%s)" % type(e).__name__) from None


def leer_estado():
    try:
        with open(ESTADO, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def guardar_estado(d):
    os.makedirs(os.path.dirname(ESTADO), exist_ok=True)
    tmp = ESTADO + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    os.replace(tmp, ESTADO)


def chat_id():
    c = leer_estado().get("chat_id")
    if not c:
        raise ErrorTelegram("I don’t know which chat is yours yet: `python3 telegram.py chat` after your /start")
    return c


def esperar_red(max_s=180):
    """Al despertar el Mac la red tarda: se espera a que conteste Telegram (cada 5 s, max_s como mucho).
    Devuelve los segundos esperados, o None si no contestó."""
    antes = time.time()
    while True:
        try:
            api("getMe", timeout=5)
            return int(time.time() - antes)
        except ErrorTelegram:
            if time.time() - antes >= max_s:
                return None
            time.sleep(5)


def enviar(texto, silencio=False):
    datos = {"chat_id": chat_id(), "text": texto, "parse_mode": "HTML",
             "disable_web_page_preview": True, "disable_notification": silencio}
    try:
        return api("sendMessage", datos)
    except ErrorTelegram as e:
        # 20 dic: si Telegram no entiende el HTML («can't parse entities»: un «<» o un «&» sin escapar), el mensaje no
        # salía y el resumen se reintentaba hasta las 13:00. Ahora va otra vez, en texto plano.
        if "parse" not in str(e).lower():
            raise
        datos.pop("parse_mode")
        datos["text"] = html.unescape(re.sub(r"<[^>]+>", "", texto))
        return api("sendMessage", datos)


def foto(ruta, pie="", silencio=False):
    """Le manda una imagen, con `pie` (HTML, hasta 1.024 letras). La Bot API pide multipart para subir ficheros."""
    with open(ruta, "rb") as f:
        imagen = f.read()
    raya = "ursa" + os.urandom(12).hex()
    campos = {"chat_id": str(chat_id()), "caption": pie, "parse_mode": "HTML", "disable_notification": "true" if silencio else "false"}
    cuerpo = b"".join(('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (raya, k, v)).encode() for k, v in campos.items() if v)
    cuerpo += ('--%s\r\nContent-Disposition: form-data; name="photo"; filename="dia.png"\r\nContent-Type: image/png\r\n\r\n' % raya).encode() \
        + imagen + ("\r\n--%s--\r\n" % raya).encode()
    req = urllib.request.Request(API % (token(), "sendPhoto"), data=cuerpo, headers={"Content-Type": "multipart/form-data; boundary=" + raya})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            res = json.load(r)
    except urllib.error.HTTPError as e:
        raise ErrorTelegram("sendPhoto: HTTP %d" % e.code) from None
    except (urllib.error.URLError, OSError, ValueError) as e:
        raise ErrorTelegram("sendPhoto: %s" % type(e).__name__) from None
    if not res.get("ok"):
        raise ErrorTelegram("sendPhoto: %s" % res.get("description", "error"))
    return res["result"]


def buscar_chat():
    """La primera vez: el chat privado que le mandó /start al bot. Si hay más de uno, no elige."""
    ups = api("getUpdates", {"timeout": 0, "allowed_updates": ["message"]})
    chats = {}
    for u in ups:
        m = u.get("message", {})
        if m.get("chat", {}).get("type") == "private" and m.get("text", "").startswith("/start"):
            chats[m["chat"]["id"]] = m["chat"].get("first_name", "")
    if len(chats) != 1:
        raise ErrorTelegram("there are %d chats with /start (%s): I’m not choosing" % (len(chats), ", ".join(chats.values()) or "none"))
    (cid, nombre), = chats.items()
    d = leer_estado()
    d.update(chat_id=cid, nombre=nombre, offset=ups[-1]["update_id"] + 1)
    guardar_estado(d)
    return nombre


if __name__ == "__main__":
    orden = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        if orden == "chat":
            print("chat saved: %s" % buscar_chat())
        elif orden == "comprobar":
            print("bot: @%s" % api("getMe").get("username", "?"))
            if not leer_estado().get("chat_id"):
                raise ErrorTelegram("your chat is missing: type /start to your bot and run “python3 automaticas/telegram.py chat”")
        elif orden == "enviar":
            enviar(sys.stdin.read(), silencio="--silencio" in sys.argv)
            print("sent")
        else:
            print(__doc__)
            sys.exit(2)
    except ErrorTelegram as e:
        print("telegram: %s" % e, file=sys.stderr)
        sys.exit(1)
