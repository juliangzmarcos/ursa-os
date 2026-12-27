#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
sesion.py — cuándo pedirá Claude que se vuelva a entrar, dicho antes de que pase (25 dic 2026).

La sesión del `claude` de la Terminal caduca más o menos cada mes, y entonces fallan a la vez el correo, el plan de mañana y la conversación
de la app. Dos veces (20 nov y 20 dic) se supo al fallar, y la siguiente caía en mitad de los exámenes. La comprobación de cada mañana
(latido.sh) lo mira y avisa UNA vez, unos días antes.

  python3 sesion.py            → «dentro, hasta el 2027-01-19» · «dentro, más o menos hasta el 2027-01-19» · «dentro» · «fuera»
  python3 sesion.py --avisar   → además lo apunta y, si le queda poco, avisa

Lo dice `claude auth status`: `loginExpiresAt`, en las versiones nuevas. En una vieja se calcula: DURA días desde que volvió a entrar. No gasta
nada. De lo que contesta Claude Code solo se leen esos dos datos: también trae el correo y la organización, y ni se guardan ni se enseñan.
"""
import json
import os
import re
import subprocess
import sys
from datetime import date, datetime, timedelta, timezone

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [AQUI, os.path.join(os.path.dirname(AQUI), "panel")]
import avisos   # noqa: E402
import config   # noqa: E402

DURA = 30     # días que ha durado cada vez
ANTES = 3     # con cuántos días se avisa


def fecha(x):
    """El día de `loginExpiresAt`, venga como venga: texto ISO, segundos o milisegundos. None si no se entiende."""
    try:
        if re.fullmatch(r"\d{9,14}(\.\d+)?", str(x)):
            n = float(x)
            return datetime.fromtimestamp(n / 1000 if n > 1e11 else n).date()
        m = re.fullmatch(r"(\d{4}-\d\d-\d\d)(?:[T ](\d\d:\d\d)(?::\d\d(?:\.\d+)?)?(Z)?.*)?", str(x).strip())
        if not m:
            return None
        if not m.group(3):
            return date.fromisoformat(m.group(1))
        return datetime.strptime(m.group(1) + m.group(2), "%Y-%m-%d%H:%M").replace(tzinfo=timezone.utc).astimezone().date()
    except (ValueError, OverflowError, OSError):
        return None


def pregunta():
    """Lo que dice Claude Code, solo con lo que hace falta: {"dentro": True, "caduca": fecha o None}. None si no contesta."""
    try:
        r = subprocess.run([config.claude(), "auth", "status"], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20)
        d = json.loads(r.stdout)
        return {"dentro": bool(d["loggedIn"]), "caduca": fecha(d.get("loginExpiresAt"))}
    except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired):
        return None


def _ultimo_fallo():
    """El último día que una tarea falló por la sesión (lo apunta lib.sh), o "". Después de ese día se volvió a entrar."""
    try:
        with open(os.path.join(avisos.ESTADO, "aviso-sesion.txt"), encoding="utf-8") as f:
            s = f.read().strip()
        return s if re.fullmatch(r"\d{4}-\d\d-\d\d", s) else ""
    except OSError:
        return ""


def cuando(dice, g, hoy):
    """(hasta qué día vale, si es seguro, desde cuándo). `g`: lo guardado la última vez."""
    if not dice["dentro"]:
        return None, False, ""
    desde = max(g.get("desde") or "", _ultimo_fallo()) or (hoy.isoformat() if g.get("fuera") else "")
    if dice["caduca"]:
        return dice["caduca"], True, desde
    return (date.fromisoformat(desde) + timedelta(days=DURA) if desde else None), False, desde


def texto(quedan, seguro):
    en = {0: "Today", 1: "Tomorrow"}.get(quedan) or ("In %s days" % (quedan if seguro else "about %d" % quedan))
    return "🔑 %s Claude will ask you to sign in again" % en, (
        "If you do it now, nothing stops. Open the Terminal, type <code>claude auth login</code> and sign in with your account: it takes a minute.")


def mirar(hoy, avisar=False):
    dice, g = pregunta(), avisos.leer("sesion.json", {})
    if dice is None:
        return "not answering"
    hasta, seguro, desde = cuando(dice, g, hoy)
    dicho = g.get("avisado", "")
    if avisar:
        quedan = (hasta - hoy).days if hasta else None
        if quedan is not None and 0 <= quedan <= ANTES and dicho != hasta.isoformat():
            avisos.mandar("roto", *texto(quedan, seguro))
            dicho = hasta.isoformat()
        avisos.guardar("sesion.json", {"desde": desde, "fuera": not dice["dentro"], "caduca": hasta.isoformat() if hasta else "", "avisado": dicho})
    if not dice["dentro"]:
        return "signed out"
    return "signed in" + (", %suntil %s" % ("" if seguro else "roughly ", hasta.isoformat()) if hasta and hasta >= hoy else "")


if __name__ == "__main__":
    print(mirar(date.today(), "--avisar" in sys.argv[1:]))
