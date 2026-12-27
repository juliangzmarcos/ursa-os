#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
repasar.py — qué tipo de ejercicio toca hoy, sacado de los mapas de estudio (22 dic 2026). Cero tokens. SOLO LEE.

Por qué: lo aprendido se apunta en <asignatura>/estudio.md, pero nada avisaba de lo que se va olvidando hasta que llegaba el examen.
Aquí se junta lo que ya hay escrito: estado, cuánto cae y última vez.

  python3 repasar.py                 qué toca, por examen (para él y para la skill estudiar)
  python3 repasar.py algebra-lineal  solo esa, con más tipos
  python3 repasar.py --json

Cómo elige, de 0 a 1: cuánto cae × cuánta falta le hace (🔴 y ⬜ mucha; 🟡 y 🟢 según los días sin tocarlo).
No sustituye al plan del examen (preparar-examen): si hay plan, manda el plan. Y una sola cosa cada vez, sin contar lo que
falta: ver el montón entero agobia y no ayuda a empezar.
"""
import json
import os
import re
import sys
from datetime import date

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import agenda   # noqa: E402
import nucleo   # noqa: E402

MESES = nucleo.MESES
FALTA = {"🔴": 1.0, "⬜": 0.85, "🟡": 0.6, "🟢": 0.15}
AGUANTA = {"🟡": 7, "🟢": 21}            # días que aguanta sin repaso, más o menos
HORIZONTE = 45                          # exámenes a tantos días o menos
SEGURO = re.compile(r"always comes up|always the problem|for sure|every exam|almost every|(?<![\d,.])\d(?: \+ \d)? points?\b", re.I)
MUCHO = re.compile(r"very (?:common|likely|typical)|quite common|exam favou?rite|🎯", re.I)
POCO = re.compile(r"(?:^|\W)rarely\b|not in the exam|never comes? up|hasn.?t come up", re.I)


def ultima_fecha(texto, hoy):
    """La fecha más reciente, no futura, de las escritas como «2 dic». Sin año: el último 2 de diciembre que pasó."""
    mejor = None
    texto = re.sub(r"(?:exam|final|test|midterm)(?: \w+)? (?:on |of )?(?:\w{3} )?\d{1,2} \w{3}\b", " ", texto, flags=re.I)   # la del examen no es un repaso
    for d, m in re.findall(r"\b(\d{1,2}) (jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b", texto.lower()):
        for anio in (hoy.year, hoy.year - 1):
            try:
                f = date(anio, MESES[m], int(d))
            except ValueError:
                continue
            if f <= hoy:
                mejor = max(mejor, f) if mejor else f
                break
    return mejor


def peso(texto):
    """Cuánto cae, de 0,2 a 1: «11 de 15» si está escrito; si no, por lo que dice la fila."""
    if SEGURO.search(texto):
        return 1.0
    m = re.search(r"\b(\d{1,2}) (?:out )?of (\d{1,2})\b", texto)
    if m and 0 < int(m.group(1)) <= int(m.group(2)) and int(m.group(2)) >= 3:
        return max(0.2, int(m.group(1)) / int(m.group(2)))
    return 0.8 if MUCHO.search(texto) else 0.2 if POCO.search(texto) else 0.5


def tipos(texto, hoy):
    """Los tipos de ejercicio de un estudio.md: [{estado, que, practicar, peso, dias, valor}], lo que más falta hace primero."""
    out, cabecera = [], []
    for linea in (texto or "").splitlines():
        if re.match(r"^\| *Status *\|", linea):
            cabecera = [nucleo.normal(c) for c in nucleo.celdas(linea)]
            continue
        if not re.match(r"^\| (🔴|🟡|🟢|⬜) \|", linea):
            continue
        c = nucleo.celdas(linea)
        estado, que = c[0], c[1]
        b = re.match(r"\*\*(.+?)\*\*", que)
        nombre = nucleo.recorta(nucleo.sin_markdown(b.group(1) if b else que).strip(" .:*"), 90)
        i = next((n for n, x in enumerate(cabecera) if x.startswith(("practi", "notes"))), None)
        practicar = nucleo.sin_markdown(c[i]) if i is not None and i < len(c) else ""
        f = ultima_fecha(linea, hoy)
        dias = (hoy - f).days if f else None
        falta = FALTA[estado]
        if estado in AGUANTA:            # cuanto más tiempo sin tocarlo, más falta (y sin fecha, como si hiciera mucho)
            falta += (0.95 - falta) * min(1.0, (dias if dias is not None else 60) / (3.0 * AGUANTA[estado]))
        p = peso(" ".join(c[2:]))
        out.append({"estado": estado, "que": nombre, "practicar": nucleo.recorta(practicar, 110), "peso": round(p, 2), "dias": dias,
                    "valor": round(p * falta, 3)})
    out.sort(key=lambda x: -x["valor"])          # estable: a igual valor, el orden del mapa, que es el del temario
    return out


def por_que(x):
    cae = "it comes up a lot" if x["peso"] >= 0.7 else "it usually comes up" if x["peso"] >= 0.45 else "it rarely comes up"
    if x["estado"] in AGUANTA and x["dias"] is not None and x["dias"] > AGUANTA[x["estado"]]:
        return "%s and you haven’t touched it for %d days" % (cae, x["dias"])
    return cae + {"🔴": " and you still get stuck", "⬜": " and you haven’t seen it yet", "🟡": " and you’ve almost got it", "🟢": " and you’ve got it: a quick review"}[x["estado"]]


NADA = re.compile(r"nothing\b|(?:to|not) (?:do|be decided|decided)")
DIA = re.compile(r"\b(\d{1,2}) (%s)[a-z]*\b" % "|".join(MESES))
PASO = re.compile(r"\b(step|block)s? (\d+)\b", re.I)


def planes(asig, hoy):
    """El texto de los planes de examen vigentes de esa asignatura (plan-*.md con un **Examen:** de hoy en adelante)."""
    carpeta = os.path.join(nucleo.CUATRI, asig)
    try:
        fs = sorted(f for f in os.listdir(carpeta) if re.fullmatch(r"plan-[\w-]+\.md", f) and "solutions" not in f)
    except OSError:
        return []
    textos = [nucleo.leer(os.path.join(carpeta, f)) or "" for f in fs]
    return [t for t in textos for m in [re.search(r"^\*\*Exam:\*\* *(\d{4}-\d\d-\d\d)", t, re.M)] if m and m.group(1) >= hoy.isoformat()]


def del_plan(asig, hoy):
    """Lo de «▶️ Hoy toca» del plan del examen, si hay uno vigente: {que, fecha}; None si no hay o si dice «nada».
    Lo escribe la skill estudiar y no siempre igual («**Sáb 26 dic: pasos 1 y 2** · 4 h», «**Bloque 1** · jue 24 dic, 16:30…»),
    así que se busca el día y el número, y el nombre sale de la tabla del plan: «paso 1» solo no dice nada."""
    for texto in planes(asig, hoy):
        toca = re.search(r"^## ▶️ Today *\n+(.+)", texto, re.M)
        if not toca or NADA.match(nucleo.normal(toca.group(1).lstrip("* "))):
            continue
        linea = re.split(r"\**(?:left over from before|after that)\b", toca.group(1), flags=re.I)[0]
        d, n = DIA.search(nucleo.normal(linea)), PASO.search(linea)
        fila = n and re.search(r"^\| *\**%s\** *\| *([^|\n]+?) *\|" % n.group(2), texto, re.M)
        if fila:
            que = "%s (%s %s)" % (nucleo.sin_markdown(fila.group(1)).strip(" .:"), n.group(1).lower(), n.group(2))
        else:
            b = re.search(r"\*\*(.+?)\*\*", linea)
            que = nucleo.sin_markdown(b.group(1) if b else linea).strip(" .:*")
        if que:
            return {"que": nucleo.recorta(que, 110), "fecha": _cerca(int(d.group(1)), MESES[d.group(2)], hoy) if d else None}
    return None


def _cerca(dia, mes, hoy):
    """El 3 ene, visto en diciembre, es el del año que viene."""
    fs = []
    for a in (hoy.year - 1, hoy.year, hoy.year + 1):
        try:
            fs.append(date(a, mes, dia))
        except ValueError:
            pass
    return min(fs, key=lambda f: abs((f - hoy).days)) if fs else None


def cuando(f, hoy):
    n = (f - hoy).days if f else 0
    dia = "on %s %d" % ("Mon Tue Wed Thu Fri Sat Sun".split()[f.weekday()], f.day) if f else ""
    return "today, according to your plan" if n == 0 else "tomorrow, according to your plan" if n == 1 else "%s, according to your plan" % dia if n > 0 else "left over from %s" % dia


def hoy_toca(examenes, hoy, leer=None, plan=del_plan):
    """Por cada examen cercano, lo primero que toca y dos más. El primero de la lista es el que se propone: el examen que
    antes llega, salvo que otro a 4 días o menos de él tenga algo que valga bastante más. Con plan del examen, manda el plan:
    va primero lo que antes toque, sea de la asignatura que sea."""
    leer = leer or (lambda asig: nucleo.leer(os.path.join(nucleo.CUATRI, asig, "study.md")))
    out, vistas = [], set()
    for e in sorted(examenes or [], key=lambda e: e["dias"]):
        asig = e.get("asignatura")
        if not asig or asig in vistas or not 0 <= e["dias"] <= HORIZONTE:
            continue
        vistas.add(asig)
        ts = tipos(leer(asig), hoy)
        p = plan(asig, hoy)
        if ts or p:
            out.append({"asignatura": asig, "nombre": nucleo.ASIGNATURAS.get(asig, asig), "examen": e["titulo"], "dias": e["dias"],
                        "primero": {"que": p["que"], "por": cuando(p["fecha"], hoy), "practicar": "", "estado": "📅", "valor": 0} if p
                        else dict(ts[0], por=por_que(ts[0])), "plan": (p["fecha"] or hoy).isoformat() if p else None, "luego": [t["que"] for t in ts[1:3]],
                        "salen": sum(t["estado"] in "🟢🟡" for t in ts), "total": len(ts)})
    if any(x["plan"] for x in out):
        return sorted(out, key=lambda x: x["plan"] or "9")
    if len(out) > 1 and out[1]["dias"] - out[0]["dias"] <= 4 and out[1]["primero"]["valor"] > out[0]["primero"]["valor"] * 1.25:
        out[0], out[1] = out[1], out[0]
    return out


def en_texto(lista):
    if not lista:
        return "No exams in the next %d days with a study map." % HORIZONTE
    L = []
    for x in lista:
        p = x["primero"]
        L += ["%s — %s, in %d days" % (x["nombre"], x["examen"], x["dias"]), "  👉 %s %s (%s)" % (p["estado"], p["que"], p["por"])]
        L += ["     practise: " + p["practicar"]] if p["practicar"] else []
        L += ["     then: " + " · ".join(x["luego"])] if x["luego"] else []
    return "\n".join(L)


if __name__ == "__main__":
    hoy = nucleo.ahora().date()
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    nucleo.refrescar_curso()
    if args:
        ts = tipos(nucleo.leer(os.path.join(nucleo.CUATRI, os.path.basename(args[0]), "study.md")), hoy)
        print(json.dumps(ts, ensure_ascii=False, indent=1) if "--json" in sys.argv else
              "\n".join("%s %.2f  %s — %s" % (t["estado"], t["valor"], t["que"], por_que(t)) for t in ts[:12]) or "No study map.")
    else:
        r = hoy_toca(agenda.examenes(agenda.plazos(hoy), hoy), hoy)
        print(json.dumps(r, ensure_ascii=False, indent=1) if "--json" in sys.argv else en_texto(r))
