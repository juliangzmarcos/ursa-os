#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
resumen.py — el resumen de la mañana por Telegram. Cero tokens:
sale de lo mismo que el panel (panel/datos.py) y de lo que dejó preparado la noche.

  python3 resumen.py --hora     → a qué hora toca hoy, y por qué
  python3 resumen.py --toca     → sale con 0 si toca mandarlo ahora (ya es la hora y hoy no se mandó)
  python3 resumen.py --texto    → el mensaje, sin mandar nada (para probar)
  python3 resumen.py --enviar   → lo manda

La hora sale de lo que haya planeado, por orden:
  1. la que dijo en el Cierre del día («levantarse» en estado/hoy.json);
  2. lo primero del Calendario menos el trayecto: una clase, 1 h 45 antes (a las 9:00 se levanta a las
     7:15, lo que tarda en llegar); otra cosa fuera de casa, 1 h antes;
  3. si no hay nada: 9:30 entre semana y 10:30 el fin de semana.
Si el día anterior no hizo nada (ni bitácora, ni cierre, ni ✓, ni sesiones de Claude), el mensaje empieza
animándole y el día es más ligero, con lo pequeño primero: sin reproche ni recuento.

URSA_AHORA="AAAA-MM-DD HH:MM" hace como que es esa hora (como en el panel).
"""
import glob
import hashlib
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.request
from urllib.parse import quote
from datetime import datetime, timedelta

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ESTADO = os.environ.get("URSA_ESTADO", os.path.join(URSA, "estado"))
SESIONES = os.path.expanduser("~/.claude/projects")
HASTA = "13:00"        # después, ya no es «de la mañana»: ese día no se manda

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import telegram   # noqa: E402

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import agenda   # noqa: E402
import camino   # noqa: E402
import config   # noqa: E402
import estudios   # noqa: E402
import momento   # noqa: E402
import noticias   # noqa: E402
import nucleo   # noqa: E402
import recolocar   # noqa: E402
import repasar   # noqa: E402
import sesiones   # noqa: E402
import vida   # noqa: E402

DIARIO = config.en("diario")
DIAS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
MESES = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def leer_json(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def hhmm(t):
    return "%02d:%02d" % (t.hour, t.minute)


def menos(hora, minutos):
    h, m = map(int, hora.split(":"))
    t = datetime(2000, 1, 1, h, m) - timedelta(minutes=minutos)
    return hhmm(t)


def preparado(hoy):
    """Lo que dejó la noche para hoy: el Cierre del día (hoy.json) o, si no lo hubo, el borrador de las 22:30."""
    j = leer_json(os.path.join(ESTADO, "hoy.json")) or {}
    if j.get("fecha") == hoy.isoformat():
        return j
    b = leer_json(os.path.join(ESTADO, "borrador-%s.json" % hoy.isoformat())) or {}
    return b if b.get("fecha") == hoy.isoformat() else {}


def eventos_de_hoy(hoy):
    evs = agenda.calendario(hoy, hoy + timedelta(days=1))
    if not isinstance(evs, list):
        return []
    return sorted((e for e in evs if e["inicio"][:10] == hoy.isoformat() and not e.get("todoElDia")),
                  key=lambda e: e["inicio"])


def hora_valida(s):
    """«7:15», «07.15», «7h15» → «07:15»; None si no se entiende. 20 dic: la hora se compara como texto, y «7:15» (sin
    el cero) no llegaba nunca a «07:20»: ese día no habría salido el resumen; con «7.15», fallaba el despertar."""
    m = re.match(r"^\s*(\d{1,2})\s*[:.h]\s*(\d{2})", str(s or ""))
    if not m or int(m.group(1)) > 23 or int(m.group(2)) > 59:
        return None
    return "%02d:%02d" % (int(m.group(1)), int(m.group(2)))


def hora_de_hoy(t):
    """(HH:MM, por qué)."""
    hoy = t.date()
    p = preparado(hoy)
    if hora_valida(p.get("levantarse")):
        return hora_valida(p["levantarse"]), "you said so in End of the day"
    for e in eventos_de_hoy(hoy):
        if e["tipo"] == "clase":
            return menos(e["inicio"][11:16], 105), "1 h 45 before %s (%s)" % (e["titulo_corto"], e["inicio"][11:16])
        if e["tipo"] != "estudio" and e.get("lugar"):
            return menos(e["inicio"][11:16], 60), "1 h before %s (%s)" % (e["titulo_corto"], e["inicio"][11:16])
    if hoy.weekday() >= 5:
        return "10:30", "weekend with nothing early"
    return "09:30", "no classes or anything early"


def mandado_hoy(hoy):
    return (leer_json(os.path.join(ESTADO, "automaticas.json")) or {}).get("resumen", "")[:10] == hoy.isoformat()


def ayer_vacio(hoy):
    """True si ayer no hay rastro de nada: ni bitácora ni cierre en el diario, ni ✓ en el panel, ni sesiones
    de Claude (las tareas automáticas no dejan sesión). Solo mira si hay algo; no lee qué."""
    ayer = (hoy - timedelta(days=1)).isoformat()
    try:
        with open(os.path.join(DIARIO, ayer + ".md"), encoding="utf-8") as f:
            if any(l.lstrip().startswith("- ") for l in f):
                return False
    except OSError:
        pass
    if ayer in json.dumps(leer_json(os.path.join(ESTADO, "hechos.json")) or []):
        return False
    desde = datetime.fromisoformat(ayer).timestamp()
    marca = ('"timestamp":"%s' % ayer).encode()
    for f in glob.glob(os.path.join(SESIONES, "*", "*.jsonl")):
        try:
            if os.path.getmtime(f) >= desde:
                with open(f, "rb") as fh:
                    if marca in fh.read():
                        return False
        except OSError:
            continue
    return True


# Por si la noche no dejó frase y ayer fue un día de no tocar nada: cariño, sin reproche, lo pequeño primero.
ANIMOS = [
    "Yesterday was for recharging 🔋, and that counts too. Today, a little is enough:",
    "New day, clean slate 🌱. Let’s start with something short:",
    "Days when nothing works out happen, and today is a new one 💛. Just this:",
    "No rush and nothing owed from yesterday ☀️. One small thing and it’s already a good day:",
]

TIEMPO = [((0,), "☀️", "clear"), ((1, 2), "🌤️", "partly cloudy"), ((3,), "☁️", "cloudy"),
          ((45, 48), "🌫️", "fog"), ((51, 53, 55, 56, 57), "🌦️", "drizzle"),
          ((61, 63, 65, 66, 67), "🌧️", "rain"), ((71, 73, 75, 77, 85, 86), "❄️", "snow"),
          ((80, 81, 82), "🌦️", "showers"), ((95, 96, 99), "⛈️", "thunderstorm")]


def tiempo(hoy):
    """El centro de su ciudad (no su casa: nada personal en la URL). Open-Meteo, gratis y sin cuenta. None si falla o si no ha puesto ciudad."""
    sitio = config.C["tiempo"]
    if not sitio:
        return None
    url = ("https://api.open-meteo.com/v1/forecast?latitude=%s&longitude=%s"
           "&daily=weather_code,temperature_2m_max,temperature_2m_min"
           "&hourly=precipitation_probability&timezone=%s&start_date=%s&end_date=%s"
           % (sitio["lat"], sitio["lon"], quote(str(sitio.get("zona") or "auto"), safe=""), hoy.isoformat(), hoy.isoformat()))
    try:
        with urllib.request.urlopen(url, timeout=10) as r:
            w = json.load(r)
        codigo = w["daily"]["weather_code"][0]
        emoji, que = next(((e, q) for cs, e, q in TIEMPO if codigo in cs), ("🌡️", ""))
        linea = "%s %s, %d°–%d°" % (emoji, que, round(w["daily"]["temperature_2m_min"][0]),
                                     round(w["daily"]["temperature_2m_max"][0]))
        for h, p in zip(w["hourly"]["time"], w["hourly"]["precipitation_probability"]):
            if "07:00" <= h[11:16] <= "22:00" and (p or 0) >= 50:
                linea += " · rain around %s (%d %%): take an umbrella ☂️" % (h[11:16], p)
                break
        return linea
    except Exception:
        return None


def e(s, n=80):
    return html.escape(nucleo.recorta(str(s or ""), n))


def seguro(L, fn, *args):
    """Añade a L una parte del mensaje. Si esa parte falla, el resto sale igual (20 dic: un fallo en cualquier parte
    dejaba la mañana sin resumen, reintentándolo cada 5 min hasta las 13:00)."""
    try:
        L += fn(*args)
    except Exception as ex:
        print("summary: the part “%s” failed: %s: %s" % (fn.__name__, type(ex).__name__, ex), file=sys.stderr)


def parte_frase(p, vacio, hoy):
    frase = p.get("frase")
    if not frase and vacio:
        frase = ANIMOS[int(hashlib.md5(hoy.isoformat().encode()).hexdigest(), 16) % len(ANIMOS)]
    return ["<i>%s</i>" % html.escape(str(frase))] if frase else []


# La app (23 dic): dibuja la tarjeta del día. Si no está, o falla, el resumen sale igual, en texto.
APP = os.environ.get("URSA_APP", os.path.expanduser("~/Applications/UrsaOS.app/Contents/MacOS/UrsaOS"))
DE_VIAJE = re.compile(config.C["fuera"] or r"(?!)", re.I)


def fuera(hoy):
    """¿Está fuera de su ciudad? Entonces el tiempo de allí no le sirve (23 dic)."""
    evs = agenda.calendario(hoy, hoy)
    return isinstance(evs, list) and any(x.get("todoElDia") and DE_VIAJE.search(x.get("titulo", "")) for x in evs)


def tarjeta(t, destino):
    """La tarjeta del día en `destino` (PNG), con los mismos datos que el texto. True si ha salido."""
    if not os.access(APP, os.X_OK):
        return False
    hoy = t.date()
    pl = agenda.plazos(hoy)
    ex = agenda.examenes(pl, hoy) if isinstance(pl, dict) else []
    evs = agenda.calendario(hoy, hoy + timedelta(days=1))
    orden, _ = orden_de_hoy(t, preparado(hoy), pl, ex)
    d = {"generado": t.strftime("%Y-%m-%d %H:%M:%S"), "semana": {"eventos": evs if isinstance(evs, list) else []},
         "hoy_por_orden": orden, "examenes": ex, "estudiar_hoy": repasar.hoy_toca(ex, hoy)}
    with tempfile.TemporaryDirectory() as raiz:
        os.makedirs(os.path.join(raiz, "panel", "cache"))
        with open(os.path.join(raiz, "panel", "cache", "estado.json"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False)
        r = subprocess.run([APP, "--tarjeta", destino], env=dict(os.environ, URSA_APP_RAIZ=raiz), capture_output=True, text=True, timeout=30)
    if r.returncode:
        print("summary: no card: %s" % (r.stderr.strip()[-120:] or r.returncode), file=sys.stderr)
    return r.returncode == 0 and os.path.getsize(destino) > 5000


def enviar(t):
    """La tarjeta y, debajo, el texto. Lo que no puede faltar es el texto."""
    s = texto(t)
    como = _mandar(t, s)
    try:      # ya las ha visto: mañana, otras
        noticias.mandadas([html.unescape(u) for u in re.findall(r'<a href="([^"]+)">', s)], t)
    except Exception as ex:
        print("summary: news: %s: %s" % (type(ex).__name__, str(ex)[:120]), file=sys.stderr)
    return como


def _mandar(t, s):
    with tempfile.TemporaryDirectory() as c:
        png = os.path.join(c, "dia.png")
        try:
            if tarjeta(t, png):
                if len(html.unescape(re.sub(r"<[^>]+>", "", s))) <= 1000:
                    telegram.foto(png, s)
                    return "sent, with the card"
                telegram.foto(png, silencio=True)
        except Exception as ex:
            print("summary: no card: %s: %s" % (type(ex).__name__, str(ex)[:120]), file=sys.stderr)
    telegram.enviar(s)
    return "sent"


def parte_tiempo(hoy):
    if fuera(hoy):
        return []
    w = tiempo(hoy)
    return ["", w] if w else []


def parte_eventos(hoy):
    L = []
    evs = eventos_de_hoy(hoy)
    if evs:
        L += ["", "📅 <b>Today</b>"]
        for ev in evs[:7]:
            lugar = " · %s" % e(ev["lugar"], 20) if ev.get("tipo") == "clase" and ev.get("lugar") else ""
            L.append("%s  %s%s" % (ev["inicio"][11:16], e(ev["titulo_corto"], 45), lugar))
    return L


def texto(t):
    nucleo.refrescar_curso()
    hoy = t.date()
    p = preparado(hoy)
    try:
        vacio = ayer_vacio(hoy)
    except Exception:
        vacio = False
    L = ["☀️ <b>Good morning%s</b> · %s %d %s" % (", " + e(config.NOMBRE) if config.NOMBRE else "", DIAS[hoy.weekday()], hoy.day, MESES[hoy.month - 1])]
    seguro(L, parte_frase, p, vacio, hoy)
    seguro(L, parte_tiempo, hoy)
    seguro(L, parte_eventos, hoy)
    seguro(L, parte_dia, t, p, vacio)
    seguro(L, parte_promesa, hoy)
    seguro(L, parte_estudio, hoy)
    seguro(L, parte_atras, t)
    seguro(L, parte_espera)
    seguro(L, parte_noticias, t)
    return "\n".join(L)


def parte_estudio(hoy):
    """Por dónde empezar a estudiar (panel/repasar.py). Solo si hoy tiene un bloque de estudio en el calendario: los días que
    ha dejado libres no se le recuerda."""
    evs = agenda.calendario(hoy, hoy)
    if not isinstance(evs, list) or not any(x.get("tipo") == "estudio" for x in evs):
        return []
    pl = agenda.plazos(hoy)
    r = repasar.hoy_toca(agenda.examenes(pl, hoy) if isinstance(pl, dict) else [], hoy)
    return ["", "📖 To start with: %s <i>(%s)</i>" % (e(r[0]["primero"]["que"], 90), e(r[0]["nombre"], 30))] if r else []


def parte_atras(t):
    """Lo de estudiar de ayer que se quedó sin hacer (24 dic): una línea con su salida, y solo el día siguiente. Hoy, si es de los libres, no."""
    if not config.C["estudios"]:
        return []
    hoy = t.date()
    evs = agenda.calendario(hoy, hoy + timedelta(days=35))
    if not isinstance(evs, list) or any(x.get("todoElDia") and x["inicio"][:10] <= hoy.isoformat() <= x["fin"][:10] and "no study" in nucleo.normal(x["titulo"]) for x in evs):
        return []
    pl = agenda.plazos(hoy)
    c = camino.todo(agenda.examenes(pl, hoy) if isinstance(pl, dict) else [], hoy, evs)
    l = [b for b in recolocar.atrasados(c["bloques"], t) if b["fecha"] == (hoy - timedelta(days=1)).isoformat()]
    if not l:
        return []
    que = "%s, block %d," % (e(nucleo.ASIGNATURAS.get(l[0]["asig"], l[0]["asig"]), 30), l[0]["n"]) if len(l) == 1 else "%d blocks from yesterday" % len(l)
    return ["", "🧩 %s %s done. /reschedule finds %s a slot" % (que, "didn’t get" if len(l) == 1 else "didn’t get", "it" if len(l) == 1 else "them")]


def parte_noticias(t):
    """El oso de las noticias (24 dic): una o dos, las que más le tocan, con el porqué. Cero tokens."""
    noticias.al_dia(t, esperar=True)
    l = noticias.de_la_manana(t)
    return ["", "🗞️ <b>For you</b>"] + ['• <a href="%s">%s</a> <i>(%s; %s)</i>' % (html.escape(x["url"], quote=True), e(x["titulo"], 110), e(x["fuente"], 20), e(x["porque"], 40)) for x in l] if l else []


def parte_espera():
    """Una línea: cuántas sesiones de Claude esperan algo suyo (22 dic). Sin nada, no sale."""
    n = len(sesiones.bandeja().get("esperan", []))
    return ["", "🙋 %s in Claude" % ("A session is waiting for you" if n == 1 else "%d sessions are waiting for you" % n)] if n else []


def orden_de_hoy(t, p, pl, ex):
    """({origen, lista}, la lista ya sin lo de mente)."""
    orden = momento.hoy_por_orden(t, pl, ex, estudios.asignaturas(), estudios.estado_clases(), agenda.calendario(t.date(), t.date()))
    # Sin Cierre, el borrador de las 22:30 (lo pensó Claude con el calendario y los plazos) antes que el orden
    # automático del panel, que solo sabe leer hoy.json (4 nov: salió el automático habiendo borrador)
    if orden.get("origen") == "automatico" and p.get("lista"):
        orden = {"origen": "borrador", "lista": p["lista"][:5]}
    lista = [nucleo.tapar(x, solo_mente=True) for x in orden.get("lista", []) if isinstance(x, dict) and x.get("titulo")]   # el borrador lo escribe Claude
    return {"origen": orden.get("origen"), "lista": lista}, lista


def parte_dia(t, p, vacio):
    """Hoy por orden, los plazos de hoy y mañana y el examen más cercano."""
    hoy = t.date()
    L = []
    pl = agenda.plazos(hoy)
    ex = agenda.examenes(pl, hoy) if isinstance(pl, dict) else []
    orden, lista = orden_de_hoy(t, p, pl, ex)
    if vacio:
        lista = lista[:2]
    if lista:
        cab = "Just this today" if vacio else "Today, in order"
        nota = {"claude": "", "reordenado": "", "borrador": " <i>(Claude put it in order last night)</i>"}.get(
            orden.get("origen"), " <i>(ordered by date)</i>")
        L += ["", "✅ <b>%s</b>%s" % (cab, nota)]
        L += ["%d. %s" % (i, e(x["titulo"])) for i, x in enumerate(lista, 1)]

    ya = {x["titulo"] for x in lista}
    plazos = [x for x in (pl.get("lista", []) if isinstance(pl, dict) else [])
              if 0 <= x["dias"] <= 1 and not x.get("por_colocar") and x["titulo"] not in ya]
    if plazos:
        L += ["", "⏰ <b>Deadlines</b>"]
        L += ["· %s%s — %s" % ("today" if x["dias"] == 0 else "tomorrow", " " + e(x["hora"], 20) if x.get("hora") else "",
                               e(x["titulo"])) for x in plazos[:4]]

    cerca = [x for x in ex if 0 <= x["dias"] <= 14]
    if cerca:
        x = cerca[0]
        cuando = "" if nucleo.normal(x.get("cuando") or "") in ("", "today", "tomorrow") else " (%s)" % e(x["cuando"], 30)
        dentro = {0: "today", 1: "tomorrow"}.get(x["dias"], "in %d days" % x["dias"])   # no «hoy (hoy)» ni «en 1 días»
        L += ["", "📝 %s %s%s" % (e(x["titulo"], 60), dentro, cuando)]

    return L


def parte_promesa(hoy):
    pr = (vida.promesas(hoy) or {}).get("hoy")
    if pr and pr.get("estado") == "pendiente":
        return ["", "🤞 <b>Your promise</b>: %s%s" % (pr["hora"] + " · " if pr.get("hora") else "", e(pr["texto"], 160))]
    return []


if __name__ == "__main__":
    t = nucleo.ahora()
    orden = sys.argv[1] if len(sys.argv) > 1 else ""
    if orden == "--hora":
        h, por = hora_de_hoy(t)
        print("%s (%s)" % (h, por))
    elif orden == "--toca":
        h, _ = hora_de_hoy(t)
        sys.exit(0 if h <= hhmm(t) < HASTA and not mandado_hoy(t.date()) else 1)
    elif orden == "--despertar":
        # La próxima mañana (antes de las 4:00, la de hoy): «AAAA-MM-DD HH:MM», la primera vuelta de cada 5 min que
        # cae a la hora o después (lo usa resumen.sh, que despierta el Mac 30 s después). Al despertar, el motor lanza
        # la vuelta que se perdió durmiendo, y esa ya ve que es la hora. 4 nov: despertó a las 7:16, con la tapa
        # cerrada se volvió a dormir a los 10 s sin que tocara vuelta, y el resumen salió a las 7:31.
        dia = t.date() if t.hour < 4 else t.date() + timedelta(days=1)
        h, _ = hora_de_hoy(datetime.combine(dia, datetime.min.time()) + timedelta(hours=4))
        hh, mm = map(int, h.split(":"))
        print("%s %s" % (dia.isoformat(), menos(h, -((5 - mm % 5) % 5))))
    elif orden == "--texto":
        print(texto(t))
    elif orden == "--enviar":
        try:
            r = enviar(t)
        except telegram.ErrorTelegram as ex:
            print("telegram: %s" % ex, file=sys.stderr)
            sys.exit(1)
        print(r)
    else:
        print(__doc__)
        sys.exit(2)
