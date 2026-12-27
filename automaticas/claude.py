# -*- coding: utf-8 -*-
"""
claude.py — preguntarle algo a Claude y nada más: sin herramientas, sin conectores, sin memoria y desde una carpeta vacía.

Lo usan el bot (conversar) y las preguntas del /test. Lo que Claude contesta es texto: lo que haya que cambiar lo valida y lo hace `cambios.py`,
y solo con un «Sí».
"""
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import config   # noqa: E402

CLAUDE = config.claude()
MODELO_TEST = os.environ.get("URSA_MODELO_TEST", "opus")      # las preguntas de examen: que no se equivoque


def log(texto):
    print("%s [bot] %s" % (datetime.now().strftime("%Y-%m-%d %H:%M:%S"), texto), flush=True)


class Fallo(str):
    """Lo que se le dice cuando Claude no contesta, y por qué (`que`): cupo · red · sesion · tarda · otro. Con eso, la app sabe si puede
    contestarle la IA del propio Mac (ia-local.swift)."""
    que = "otro"


def fallo(que, texto):
    f = Fallo(texto)
    f.que = que
    return f


CUPO = re.compile(r"(?:hit|reached) your .{0,20}limit|(?:usage|session|weekly|hour) limit|limit reached|out of (?:extra )?usage", re.I)
VUELVE = re.compile(r"resets? (?:(?:on )?([a-z]{3})[a-z]* (\d{1,2}),? )?(?:at )?(\d{1,2})(?::(\d{2}))?\s?([ap])m", re.I)
MESES = dict(zip("jan feb mar apr may jun jul aug sep oct nov dec".split(), "ene feb mar abr may jun jul ago sep oct nov dic".split()))
RED = re.compile(r"ENOTFOUND|ECONNREFUSED|ECONNRESET|ETIMEDOUT|EAI_AGAIN|connection error|fetch failed|network|unable to connect", re.I)


def cuando_vuelve(sale):
    """«resets 5:30pm» → «, vuelve a las 17:30»; «resets Dec 28 at 1am» → «, vuelve el 28 dic a la 1:00». Si no lo dice: « por ahora»."""
    m = VUELVE.search(sale)
    if not m:
        return " por ahora"
    mes, dia, h, minutos, tarde = m.groups()
    h = int(h) % 12 + (12 if tarde.lower() == "p" else 0)
    return ", vuelve%s a la%s %d:%s" % (" el %s %s" % (dia, MESES.get(mes.lower(), mes)) if mes else "", "" if h == 1 else "s", h, minutos or "00")


DICHO = re.compile(r"vuelve (?:el (\d{1,2}) ([a-z]{3}) )?a las? (\d{1,2}):(\d{2})")


def a_que_hora(sale, t=None):
    """Sin cupo, cuándo se puede repetir: «2026-12-26 23:31», un minuto después de que vuelva. "" si no es por el cupo o no lo dice.
    Vale lo que escribe Claude Code y también la frase de aquí arriba, que es la que llega de reordenar.py."""
    t = t or datetime.now()
    m = DICHO.search(cuando_vuelve(sale) if VUELVE.search(sale) else sale) if CUPO.search(sale) or "el cupo de Claude" in sale else None
    if not m:
        return ""
    dia, mes, h, minutos = m.groups()
    try:
        cuando = t.replace(hour=int(h), minute=int(minutos), second=0, microsecond=0)
        if dia:
            cuando = cuando.replace(month=list(MESES.values()).index(mes) + 1, day=int(dia))
            if cuando < t - timedelta(days=180):          # en diciembre, «vuelve el 3 ene»
                cuando = cuando.replace(year=t.year + 1)
        elif cuando < t - timedelta(hours=1):             # a las 23:00, «vuelve a la 1:00»
            cuando += timedelta(days=1)
    except ValueError:
        return ""
    return max(cuando + timedelta(minutes=1), t + timedelta(minutes=5)).strftime("%Y-%m-%d %H:%M")


def por_que(sale):
    """Lo que ha escrito Claude Code al fallar → el Fallo, en cristiano."""
    if CUPO.search(sale):
        return fallo("cupo", "🪫 Se ha acabado el cupo de Claude%s. /ahora, /hoy y /espera no lo necesitan." % cuando_vuelve(sale))
    if re.search(r"authenticat|oauth|/login|not logged in|api key", sale, re.I):
        return fallo("sesion", "🔑 Claude no tiene la sesión iniciada en el Mac: en la Terminal, claude auth login.")
    if RED.search(sale):
        return fallo("red", "📡 El Mac no tiene internet ahora mismo. /ahora, /hoy y /espera no lo necesitan.")
    return fallo("otro", "⚠️ Claude no ha podido contestar. /ahora, /hoy y /espera sí funcionan.")


def llamar(instrucciones, encargo, modelo, tope):
    """(texto, error): uno de los dos, None. El error ya va escrito para él, y es un Fallo."""
    # Sin herramientas (--tools ""), sin conectores (--strict-mcp-config), sin skills, sin ajustes y sin memoria automática
    # (sin apagarla, veía los títulos de MEMORY.md). Desde una carpeta vacía, para que no cargue ningún CLAUDE.md
    vacia = os.path.join(tempfile.gettempdir(), "ursaos-bot")
    os.makedirs(vacia, exist_ok=True)
    try:
        r = subprocess.run([CLAUDE, "-p", "--tools", "", "--strict-mcp-config", "--disable-slash-commands", "--setting-sources", "",
                            "--no-session-persistence", "--permission-mode", "manual", "--model", modelo,
                            "--system-prompt", instrucciones], input=encargo, capture_output=True, text=True, timeout=tope, cwd=vacia,
                           env=dict(os.environ, URSA_AUTOMATICA="1", CLAUDE_CODE_DISABLE_AUTO_MEMORY="1"))
    except subprocess.TimeoutExpired:
        return None, fallo("tarda", "⌛ Claude ha tardado demasiado. Prueba otra vez, o /ahora, que no lo necesita.")
    except OSError as ex:
        log("no arranca claude: %s" % ex)
        return None, fallo("otro", "⚠️ No he podido arrancar Claude en el Mac. /ahora, /hoy y /espera sí funcionan.")
    sale = r.stdout.strip()
    if r.returncode != 0 or not sale:
        log("claude falló: %s" % (sale + " " + r.stderr).strip()[:200])
        return None, por_que(sale + " " + r.stderr)
    return sale, None


def para_preguntas(instrucciones, encargo, tope):
    return llamar(instrucciones, encargo, MODELO_TEST, tope)[0]


if __name__ == "__main__":      # claude.py vuelve «lo que ha dicho» (lib.sh, `sin_cupo`)
    print(a_que_hora(sys.argv[2]) if len(sys.argv) == 3 and sys.argv[1] == "vuelve" else "")
