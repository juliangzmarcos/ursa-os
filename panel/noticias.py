#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
noticias.py — el oso de las noticias (24 dic 2026). Cero tokens: baja titulares públicos (RSS) y elige aquí, con cuentas, los que le tocan.

- Fuera del Mac no sale nada suyo: solo se piden listas públicas, siempre las mismas, con un nombre de programa genérico.
- Lo que se lee es de fuera: se guarda el titular limpio, sin etiquetas, y solo enlaces http(s). **No se le pasa a Claude** (un titular
  podría llevar instrucciones): sale en la app y en el resumen de la mañana, y ya está.
- Cada una lleva su «porque»: el tema suyo con el que casa. Pesan más los temas en los que anda estos días, que salen de los títulos de
  sus sesiones (sin mente, salud ni dinero).

  python3 noticias.py             → las de ahora, con sus puntos
  python3 noticias.py --bajar     → las baja ya
"""
import html
import json
import os
import re
import sys
import threading
import time
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor, wait
from datetime import datetime, timedelta
from email.utils import parsedate_to_datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import config   # noqa: E402
import sesiones   # noqa: E402

ESTADO = os.environ.get("URSA_ESTADO") or os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "estado")
CADA_H = 4             # cada cuánto se bajan
DIAS_VALE = 4          # más viejas no salen
TOPE_BYTES = 3000000   # una lista más grande no es una lista
TOPE_S = 9

# (nombre, dirección, en español). Las que no contestan se saltan. Entre todas, medio mega: a veces va con los datos del móvil.
FUENTES = [
    ("Xataka", "https://www.xataka.com/tag/inteligencia-artificial/rss2.xml", True),
    ("Genbeta", "https://www.genbeta.com/index.xml", True),
    ("Applesfera", "https://www.applesfera.com/index.xml", True),
    ("El País", "https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/tecnologia/portada", True),
    ("Microsiervos", "https://www.microsiervos.com/index.xml", True),
    ("Claude Code", "https://github.com/anthropics/claude-code/releases.atom", False),
    ("Simon Willison", "https://simonwillison.net/atom/everything/", False),
    ("Hugging Face", "https://huggingface.co/blog/feed.xml", False),
    ("Hacker News", "https://news.ycombinator.com/rss", False),
]
# (tema, emoji, puntos, qué palabras, porque). Estos son los de por defecto: cada uno pone los suyos en ursaos.json
TEMAS = [
    ("claude", "🐻", 6, r"claude|anthropic", "es lo que mueve UrsaOS"),
    ("agentes", "🤖", 4, r"agentes? de ia|ai agents?|agentic|coding agents?|\bmcp\b|vibe coding", "UrsaOS va justo de esto"),
    ("ia", "🧠", 3, r"inteligencia artificial|\bia\b|\bai\b|\bllms?\b|chatgpt|openai|gemini|machine learning|deep learning|redes? neuronal|modelos? de lenguaje|language models?|hugging face",
     "va de IA"),
    ("codigo", "💻", 2, r"python|swift(ui)?\b|github|programador(es|as?)?\b|programar\b|lenguajes? de programacion|programming|codigo abierto|open[- ]source|desarrollador(es)?|developers?|\bapis?\b",
     "para tus proyectos"),
    ("apple", "🍎", 2, r"\bmac(os|book| mini)?\b|iphone|\bios\b|xcode", "es lo que usas"),
    ("seguridad", "🔐", 2, r"vulnerabilidad|ciberataque|phishing|malware|security flaw|data breach", "por si te afecta"),
]
# Si sale en los títulos de sus sesiones de estos días, ese tema pesa más: «anda con esto»
ANDA = {"claude": r"claude|ursa|bot|skill", "agentes": r"agente|ursa|mcp|automati", "codigo": r"python|swift|\bapp\b|codigo|script|github", "apple": r"mac|iphone|swift|widget", "ia": r"\bia\b|inteligencia"}


def _suyos(n):
    """Los temas y las fuentes de ursaos.json; lo que no se entienda se salta y se apunta."""
    temas, anda, fuentes = [], dict(n.get("anda") or {}), []
    for x in n.get("temas") or []:
        try:
            k, emoji, puntos, palabras, porque = x
            temas.append((str(k), str(emoji), float(puntos), config.regex(palabras, "noticias"), str(porque)))
        except (TypeError, ValueError):
            config.AVISOS.append("noticias: un tema es [nombre, emoji, puntos, palabras, porqué]; se salta %s" % str(x)[:40])
    for x in n.get("fuentes") or []:
        try:
            nombre, url, es = x
            if str(url).startswith("https://"):
                fuentes.append((str(nombre), str(url), bool(es)))
                continue
        except (TypeError, ValueError):
            pass
        config.AVISOS.append("noticias: una fuente es [nombre, https://…, true si está en español]; se salta %s" % str(x)[:60])
    return temas, {str(k): config.regex(v, "noticias") for k, v in anda.items()}, fuentes


_t, _a, _f = _suyos(config.C["noticias"])
TEMAS, FUENTES = _t or TEMAS, _f or FUENTES
ANDA = _a or ({} if _t else ANDA)
RUIDO = r"\bofertas?\b|\bchollos?\b|rebaj|black friday|mejor precio|\bdescuento|horoscopo|loteria|sorteo|por menos de|cupon"
_bajando = threading.Lock()


def _ruta():
    return os.path.join(ESTADO, "noticias.json")


def guardado():
    try:
        with open(_ruta(), encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def _guardar(d):
    os.makedirs(ESTADO, exist_ok=True)
    tmp = _ruta() + ".tmp%d" % os.getpid()
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False)
    os.replace(tmp, _ruta())


def limpio(s, n=170):
    """Un texto de fuera, en una línea y sin etiquetas ni caracteres raros."""
    s = re.sub(r"<[^>]*>", " ", html.unescape(html.unescape(str(s or ""))))
    s = " ".join("".join(c if c.isprintable() else " " for c in s).split())
    return s if len(s) <= n else s[:n - 1].rsplit(" ", 1)[0] + "…"


def _fecha(s):
    """A hora de aquí, sin zona; None si no se entiende."""
    s = (s or "").strip()
    try:
        t = datetime.fromisoformat(re.sub(r"\.\d+", "", s).replace("Z", "+00:00")) if re.match(r"\d{4}-", s) else parsedate_to_datetime(s)
    except (TypeError, ValueError, IndexError):
        return None
    return t if t.tzinfo is None else t.astimezone().replace(tzinfo=None)


def leer_lista(cuerpo, fuente, espanol, t):
    """Los titulares de una lista RSS o Atom. Con una declaración de entidades no se lee: una lista normal no las lleva."""
    if len(cuerpo) > TOPE_BYTES or b"<!ENTITY" in cuerpo[:4000] or b"<!DOCTYPE" in cuerpo[:4000]:
        raise ValueError("no parece una lista de noticias")
    raiz, out = ET.fromstring(cuerpo), []
    for x in raiz.iter():
        if x.tag.rsplit("}", 1)[-1] not in ("item", "entry"):
            continue
        d, enlace = {}, ""
        for h in x:
            k = h.tag.rsplit("}", 1)[-1]
            if k == "link":
                if not enlace or h.get("rel") == "alternate":
                    enlace = (h.get("href") or h.text or "").strip()
            elif k not in d:
                d[k] = h.text or ""
        titulo, f = limpio(d.get("title")), _fecha(d.get("pubDate") or d.get("published") or d.get("updated") or d.get("date"))
        if fuente == "Claude Code":
            titulo = "Claude Code %s: %s" % (titulo.lstrip("v"), limpio(re.sub(r"(?is)<h\d.*?</h\d>", " ", html.unescape(d.get("content") or "")), 120) or "versión nueva")
        if not titulo or not re.match(r"https?://[^\s\"'<>]+$", enlace) or not f or f > t + timedelta(days=1) or t - f > timedelta(days=DIAS_VALE):
            continue
        out.append({"titulo": titulo, "url": enlace, "fuente": fuente, "es": espanol, "fecha": f.strftime("%Y-%m-%d %H:%M")})
    out.sort(key=lambda n: n["fecha"], reverse=True)
    return out[:1 if fuente == "Claude Code" else 40]


def _baja(f, t):
    nombre, url, espanol = f
    r = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (compatible; lector-rss/1.0)", "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml"})
    with urllib.request.urlopen(r, timeout=TOPE_S) as x:
        return leer_lista(x.read(TOPE_BYTES + 1), nombre, espanol, t)


def bajar(t, fuentes=None):
    """Baja todas a la vez. Si ninguna contesta (sin internet), se queda lo que había."""
    fuentes = FUENTES if fuentes is None else fuentes
    with ThreadPoolExecutor(6) as ex:
        tareas = {ex.submit(_baja, f, t): f[0] for f in fuentes}
        wait(tareas)
    lista, fallan = [], []
    for x, nombre in tareas.items():
        if x.exception():
            fallan.append("%s: %s" % (nombre, type(x.exception()).__name__))
        else:
            lista += x.result()
    antes = guardado()
    if not lista:
        _guardar(dict(antes, intento=t.strftime("%Y-%m-%d %H:%M"), fallan=fallan))
        return False
    _guardar({"cuando": t.strftime("%Y-%m-%d %H:%M"), "intento": t.strftime("%Y-%m-%d %H:%M"), "lista": lista, "fallan": fallan,
              "mandadas": {u: d for u, d in (antes.get("mandadas") or {}).items() if d >= (t - timedelta(days=15)).strftime("%Y-%m-%d")}})
    return True


def viejas(t):
    f = _fecha(guardado().get("intento"))
    return f is None or not timedelta(0) <= t - f < timedelta(hours=CADA_H)


def al_dia(t, esperar=False, luego=None):
    """Las baja si hace rato que no. Sin `esperar`, por detrás: quien pregunta no se entera. `luego`: a quién avisar si hay nuevas."""
    if os.environ.get("URSA_NO_LANZAR") or not viejas(t) or not _bajando.acquire(blocking=False):
        return
    def hazlo():
        try:
            if bajar(t) and luego:
                luego()
        except Exception as e:      # el oso de las noticias nunca rompe nada
            print("noticias: %s: %s" % (type(e).__name__, str(e)[:120]), file=sys.stderr)
        finally:
            _bajando.release()
    if esperar:
        hazlo()
    else:
        threading.Thread(target=hazlo, daemon=True).start()


def en_que_anda(t, dias=10):
    """Los temas que salen en los títulos de sus sesiones de estos días. Lo privado ni se mira."""
    titulos = []
    for d in sesiones.fichas() or []:
        _, oculta, discreta = sesiones.area_de(d["cwd"])
        c = sesiones._fecha(d["lastActivityAt"])
        if not oculta and not discreta and c and (t - c).days < dias:
            titulos.append(sesiones.sin_tildes(d.get("title") or ""))
    todo = "\n".join(titulos)
    return {k for k, v in ANDA.items() if re.search(r"\b(?:%s)" % v, todo)}


def puntua(n, t, anda=()):
    """(puntos, tema) de una noticia, o (0, None) si no le toca."""
    s = sesiones.sin_tildes(n["titulo"])
    if re.search(RUIDO, s):
        return 0, None
    suyos = sorted(((p + (2 if k in anda else 0), k) for k, _, p, v, _ in TEMAS if re.search(r"\b(?:%s)" % v, s)), reverse=True)
    if not suyos:
        return 0, None
    horas = max(0, (t - (_fecha(n["fecha"]) or t)).total_seconds() / 3600)
    # El tema que más pesa, un poco por cada uno de los demás, y que sea reciente y en español
    return suyos[0][0] + 0.7 * (len(suyos) - 1) + (1 if n.get("es") else 0) - horas / 18, suyos[0][1]


def elegidas(t, n=12, sin_repetir=False, anda=None):
    d, out, vistos, por_fuente, por_tema = guardado(), [], set(), {}, {}
    anda, temas = en_que_anda(t) if anda is None else anda, {k: (e, por) for k, e, _, _, por in TEMAS}
    puntuadas = []
    for x in d.get("lista") or []:
        f = _fecha(x.get("fecha"))
        if f and t - f <= timedelta(days=DIAS_VALE) and not (sin_repetir and x["url"] in (d.get("mandadas") or {})):
            p, tema = puntua(x, t, anda)
            if tema:
                puntuadas.append((p, tema, x))
    for p, tema, x in sorted(puntuadas, key=lambda y: -y[0]):
        clave = " ".join(sorted(re.findall(r"\w{5,}", sesiones.sin_tildes(x["titulo"])))[:6])
        # Variado: no más de tres de la misma casa ni más de cuatro del mismo tema
        if clave in vistos or por_fuente.get(x["fuente"], 0) >= 3 or por_tema.get(tema, 0) >= 4:
            continue
        vistos.add(clave)
        por_fuente[x["fuente"]], por_tema[tema] = por_fuente.get(x["fuente"], 0) + 1, por_tema.get(tema, 0) + 1
        out.append({"titulo": x["titulo"], "url": x["url"], "fuente": x["fuente"], "fecha": x["fecha"], "es": bool(x.get("es")), "tema": tema, "emoji": temas[tema][0], "porque": temas[tema][1],
                    "anda": tema in anda, "puntos": round(p, 1)})
        if len(out) == n:
            break
    return out


def para_app(t):
    d = guardado()
    return {"cuando": d.get("cuando", ""), "lista": elegidas(t)}


def de_la_manana(t, n=2):
    """Las del resumen: pocas, las que más le tocan y que no hayan salido ya otro día. De temas distintos."""
    out = []
    for x in elegidas(t, 12, sin_repetir=True):
        if x["puntos"] >= 3 and x["tema"] not in [y["tema"] for y in out]:
            out.append(x)
    return out[:n]


def mandadas(urls, t):
    d = guardado()
    if d and urls:
        d["mandadas"] = dict(d.get("mandadas") or {}, **{u: t.strftime("%Y-%m-%d") for u in urls})
        _guardar(d)


if __name__ == "__main__":
    ahora = datetime.now()
    if "--bajar" in sys.argv:
        e = time.time()
        print("bajadas" if bajar(ahora) else "ninguna contesta", "en %.1f s" % (time.time() - e))
    g = guardado()
    print("de %s · %d titulares · fallan: %s · anda con: %s" % (g.get("cuando"), len(g.get("lista") or []), ", ".join(g.get("fallan") or []) or "ninguna", ", ".join(sorted(en_que_anda(ahora)))))
    for x in elegidas(ahora):
        print("%5.1f %s %-14s %s  [%s]" % (x["puntos"], x["emoji"], x["fuente"], x["titulo"][:110], x["porque"]))
