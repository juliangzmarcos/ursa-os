# -*- coding: utf-8 -*-
"""
cierre.py — el Cierre del día en dos minutos (25 dic 2026): lo hecho, el plan de mañana y a dormir. Sin Claude: no gasta nada.

El largo, con Claude (la skill cierre-del-dia), sigue estando: este es para las noches sin ganas. Los dos dejan lo mismo: el plan en
estado/hoy.json, con «confirmado», que es lo que enseña «Hoy, por orden» y de donde saca la hora el resumen de la mañana. El plan que se le
propone sale del borrador de las 22:30, si lo hay, o de las reglas de siempre (momento.py). Lo que no se ha hecho no se cuenta ni se menciona.
"""
import json
import os
import re
from datetime import datetime, time, timedelta

import agenda
import momento
import nucleo
import sesiones

TIPOS = ("examen", "plazo", "estudio", "apuntes", "audios", "colocar", "personal")
TOPE = 6                         # cosas como mucho: el plan de un día, no la lista de la vida


def noches(t):
    """(el día que se cierra, el que empieza). Hasta las 5 sigue siendo la noche de ayer."""
    d = t.date() if t.hour >= 5 else t.date() - timedelta(days=1)
    return d, d + timedelta(days=1)


def _json(ruta, por_defecto):
    try:
        with open(ruta, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return por_defecto


def hecho_hoy(dia, t):
    """Lo que ha marcado como hecho y lo que ha terminado con Claude, de las 5 de la mañana a ahora."""
    desde = datetime.combine(dia, time(5))
    out = [{"texto": nucleo.sin_markdown(str(x.get("titulo", ""))), "que": "hecho"} for x in _json(nucleo.RUTAS["hechos"], [])
           if desde.strftime("%Y-%m-%d %H:%M") <= str(x.get("cuando", "")) <= t.strftime("%Y-%m-%d %H:%M")]
    of = sesiones.oficina(t)
    out += [{"texto": x["titulo"], "que": "claude", "area": x["area"], "emoji": x["emoji"]} for x in of.get("hoy", [])]
    vistos, limpio = set(), []
    for x in out:
        k = nucleo.normal(x["texto"])
        if k and k not in vistos:
            vistos.add(k)
            limpio.append(x)
    return limpio[:12]


def cerrado(t):
    """¿Ha dejado ya el plan de mañana, aquí o con Claude? Para que la app no se lo vuelva a pedir."""
    j = _json(nucleo.RUTAS["hoy"], {})
    return {"hecho": bool(j.get("confirmado")) and j.get("fecha") == noches(t)[1].isoformat()}


def plan(manana, asigs=None, clases_=None):
    """(la lista para ese día, de dónde sale, el resto de lo que hubiera guardado): tuyo · borrador · reglas."""
    j = _json(nucleo.RUTAS["hoy"], {})
    if j.get("fecha") == manana.isoformat() and j.get("confirmado"):
        return [i for i in j.get("lista") or [] if isinstance(i, dict) and i.get("titulo")], "tuyo", j
    pl = agenda.plazos(manana)
    r = momento.hoy_por_orden(datetime.combine(manana, time(9)), pl, agenda.examenes(pl, manana), asigs, clases_, None)
    b = _json(os.path.join(os.path.dirname(nucleo.RUTAS["hoy"]), "borrador-%s.json" % manana.isoformat()), {})
    return r["lista"], "borrador" if r["origen"] == "borrador" else "reglas", b if b.get("fecha") == manana.isoformat() else {}


def _menos(hm, minutos):
    return (datetime.strptime(hm, "%H:%M") - timedelta(minutes=minutos)).strftime("%H:%M")


def levantarse(evs, manana):
    """A qué hora, si no dice otra: lo mismo que supone el resumen de la mañana (resumen.py)."""
    for e in evs:
        if e["tipo"] == "clase":
            return _menos(e["inicio"][11:16], 105)
        if e["tipo"] != "estudio" and e.get("lugar"):
            return _menos(e["inicio"][11:16], 60)
    return "10:30" if manana.weekday() >= 5 else "09:30"


def ruta_diario(dia):
    """Su fichero del diario, o None si no lleva diario."""
    d = nucleo.RUTAS.get("diario")
    return os.path.join(d, dia.isoformat() + ".md") if d and os.path.isdir(d) else None


def mira(t, estado=None):
    """Lo que enseña la app al abrir el cierre."""
    dia, manana = noches(t)
    e = estado or {}
    lista, de, guardado = plan(manana, e.get("asignaturas"), e.get("estado_clases"))
    s = e.get("semana") if isinstance(e.get("semana"), dict) else {}
    evs = [x for k in ("eventos", "siguiente") for x in (s.get(k) if isinstance(s.get(k), list) else [])]
    con_hora = sorted((x for x in evs if x["inicio"][:10] == manana.isoformat() and not x.get("todoElDia")), key=lambda x: x["inicio"])
    r = ruta_diario(dia)
    return {"dia": dia.isoformat(), "manana": manana.isoformat(), "hecho": hecho_hoy(dia, t), "lista": lista, "de": de,
            "levantarse": str(guardado.get("levantarse") or "") or levantarse(con_hora, manana),
            "eventos": [{"hora": x["inicio"][11:16], "titulo": x.get("titulo_corto") or x["titulo"], "tipo": x["tipo"]} for x in con_hora][:8],
            "diario": bool(r), "bien": _linea(nucleo.leer(r), "Bien") if r else ""}


def _linea(texto, que):
    m = re.search(r"^\*\*%s:\*\*[ \t]*(.*)$" % que, texto or "", re.M)
    return m.group(1).strip() if m else ""


def apunta_bien(dia, texto):
    """Su línea, en «## Cierre del día» de su diario. Lo que ya hubiera se queda: si hay otra, se añade detrás."""
    r, texto = ruta_diario(dia), re.sub(r"\s+", " ", texto or "").strip()[:300]
    if not r or not texto:
        return False
    s = nucleo.leer(r) or "# Diario · %s\n" % dia.isoformat()
    ya = _linea(s, "Bien")
    if nucleo.normal(texto) == nucleo.normal(ya):
        return True
    if re.search(r"^\*\*Bien:\*\*", s, re.M):
        s = re.sub(r"^\*\*Bien:\*\*[ \t]*(.*)$", lambda m: "**Bien:** " + "; ".join(x for x in (m.group(1).strip(), texto) if x), s, count=1, flags=re.M)
    elif re.search(r"^## Cierre del d[ií]a[ \t]*$", s, re.M):
        s = re.sub(r"^(## Cierre del d[ií]a[ \t]*)$", lambda m: m.group(1) + "\n**Bien:** " + texto, s, count=1, flags=re.M)
    else:
        s = s.rstrip("\n") + "\n\n## Cierre del día\n**Bien:** %s\n" % texto
    nucleo.escribir(r, s)
    return True


def _limpia(i):
    """Solo lo que tiene que llevar una cosa del plan: lo demás no entra en el fichero."""
    if not isinstance(i, dict):
        return None
    titulo = re.sub(r"\s+", " ", str(i.get("titulo") or "")).strip()[:200]
    if not titulo:
        return None
    x = {"titulo": titulo, "por": str(i.get("por") or "")[:300], "tipo": i.get("tipo") if i.get("tipo") in TIPOS else "colocar", "etiqueta": str(i.get("etiqueta") or "")[:40]}
    a = i.get("accion")
    if isinstance(a, dict) and a.get("accion"):
        x["accion"] = {str(k)[:30]: str(v)[:300] for k, v in a.items() if isinstance(v, (str, int, float))}
    for k in ("privada", "de_mente"):
        if i.get(k):
            x[k] = True
    return x


def guarda(p, t):
    """Su «Así está bien»: deja el plan de mañana confirmado y, si ha escrito algo, su línea del diario. → (ok, info)"""
    dia, manana = noches(t)
    if str(p.get("manana", "")) != manana.isoformat():
        return False, "Ha cambiado el día. Vuelve a abrirlo"
    lista = [x for x in (_limpia(i) for i in (p.get("lista") if isinstance(p.get("lista"), list) else [])) if x][:TOPE]
    hora = re.match(r"^([01]?\d|2[0-3]):([0-5]\d)$", str(p.get("levantarse", "")))
    _, _, guardado = plan(manana)
    j = {"fecha": manana.isoformat(), "confirmado": t.strftime("%H:%M"), "lista": lista}
    if guardado.get("frase"):
        j["frase"] = str(guardado["frase"])
    if hora:
        j["levantarse"] = "%02d:%s" % (int(hora.group(1)), hora.group(2))
    ruta = nucleo.RUTAS["hoy"]
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    nucleo.escribir(ruta, json.dumps(j, ensure_ascii=False, indent=1) + "\n")
    apunta_bien(dia, str(p.get("bien", "")))
    return True, "Buenas noches"
