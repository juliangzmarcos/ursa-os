#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
timetable.py — turns a timetable written in a table into a file for the Calendar (25 Dec 2026).

  python3 timetable.py timetable.md [--zona Europe/London]     → leaves timetable.ics next to it and warns about anything that doesn’t add up

The format is in the set-up-course skill. A row with a day of the week repeats until classes end, except on days with no classes; one with a date happens
only once, and without times it takes the whole day. It doesn’t touch the Calendar: the person opens the .ics.
It stands on its own on purpose: it only needs Python 3.9, on Windows and Linux too.
"""
import hashlib
import os
import re
import sys
import unicodedata
from datetime import date, datetime, timedelta, timezone

DIAS = (("mon", "monday", "m"), ("tue", "tuesday", "t"), ("wed", "wednesday", "w"), ("thu", "thursday", "r"), ("fri", "friday", "f"),
        ("sat", "saturday", "s"), ("sun", "sunday", "u"))
NOMBRES = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
FECHA = r"(\d{4}-\d{2}-\d{2})"


class Mal(Exception):
    """Lo que no se entiende, dicho para quien lo ha escrito."""


def llano(s):
    return "".join(c for c in unicodedata.normalize("NFD", str(s)) if not unicodedata.combining(c)).lower().strip(" .*_")


def fecha(s):
    try:
        return date.fromisoformat(s)
    except ValueError:
        raise Mal("“%s” isn’t a real date." % s)


def dia_de_la_semana(s):
    """0 a 6, o None. Valen «Lunes», «lun», «L» y también en inglés."""
    p = llano(s)
    return next((i for i, (es, en, letra) in enumerate(DIAS) if p == letra or len(p) > 1 and (es.startswith(p) or en.startswith(p))), None)


def minutos(s):
    m = re.fullmatch(r"(\d{1,2})(?:[:.h](\d{2})?)?", llano(s).replace(" ", ""))
    if not m or int(m.group(1)) > 23 or int(m.group(2) or 0) > 59:
        raise Mal("“%s” isn’t a time." % s.strip())
    return int(m.group(1)) * 60 + int(m.group(2) or 0)


def leer(texto):
    """{desde, hasta, sin: {días}, filas: [{dia o fecha, de, a, que, aula}]}. Mal, con todo lo que no se entiende junto."""
    h, mal = {"desde": None, "hasta": None, "sin": set(), "filas": []}, []
    for linea in texto.splitlines():
        s = llano(linea)
        try:
            if s.startswith(("classes", "from 2", "term:")) and not h["desde"]:
                f = re.findall(FECHA, linea)
                if len(f) == 2:
                    h["desde"], h["hasta"] = fecha(f[0]), fecha(f[1])
            elif s.startswith(("no class", "holiday")):
                resto = linea
                for a, b in re.findall(FECHA + r"\s*(?:to|until|till|-|–|→)\s*" + FECHA, linea):
                    d, fin = fecha(a), fecha(b)
                    while d <= fin:
                        h["sin"].add(d)
                        d += timedelta(days=1)
                    resto = resto.replace(a, "").replace(b, "")
                h["sin"] |= {fecha(x) for x in re.findall(FECHA, resto)}
            elif linea.strip().startswith("|"):
                h["filas"] += fila([c.strip() for c in linea.strip().strip("|").split("|")])
        except Mal as e:
            mal.append("%s  (%s)" % (e, linea.strip()[:80]))
    if any("dia" in f for f in h["filas"]) and not h["desde"]:
        mal.append("It doesn’t say when classes start and end: **Classes:** from 2026-09-07 to 2026-12-18")
    if h["desde"] and h["hasta"] < h["desde"]:
        mal.append("Classes end before they start.")
    if not h["filas"] and not mal:
        mal.append("I can’t see any rows in the table.")
    if mal:
        raise Mal("\n".join(mal))
    return h


def fila(c):
    c += [""] * (5 - len(c))
    if not c[0] or set(c[0]) <= set("-: ") or llano(c[0]) in ("dia", "day"):
        return []
    if not c[3]:
        raise Mal("It doesn’t say what it is.")
    f = {"que": re.sub(r"[*_`]", "", c[3]), "aula": re.sub(r"[*_`]", "", c[4])}
    m = re.search(FECHA, c[0])
    if m and not c[1] and not c[2]:
        return [dict(f, fecha=fecha(m.group(1)), de=None, a=None)]
    f["de"], f["a"] = minutos(c[1]), minutos(c[2])
    if f["a"] <= f["de"]:
        raise Mal("It ends before it starts.")
    if m:
        return [dict(f, fecha=fecha(m.group(1)))]
    suyos = [dia_de_la_semana(x) for x in re.split(r"[,/+]|\by\b|\band\b", c[0]) if x.strip()]
    if not suyos or None in suyos:
        raise Mal("“%s” isn’t a day." % c[0])
    return [dict(f, dia=d) for d in suyos]


def hora(m):
    return "%d:%02d" % divmod(m, 60)


def avisos(h):
    """Lo que se entiende pero huele raro: dos cosas a la vez, algo suelto en fin de semana o en un día sin clase."""
    out, fs = [], [f for f in h["filas"] if f["de"] is not None]
    for i, x in enumerate(fs):
        for y in fs[i + 1:]:
            if ("dia" in x, x.get("dia"), x.get("fecha")) == ("dia" in y, y.get("dia"), y.get("fecha")) and x["de"] < y["a"] and y["de"] < x["a"]:
                out.append("%s: “%s” and “%s” are at the same time." % (NOMBRES[x["dia"]].capitalize() if "dia" in x else x["fecha"], x["que"], y["que"]))
    for f in h["filas"]:
        if "fecha" in f and f["fecha"].weekday() > 4:
            out.append("“%s” falls on a %s (%s). Are you sure?" % (f["que"], NOMBRES[f["fecha"].weekday()], f["fecha"]))
        if "dia" in f and not dias_de(h, f):
            out.append("“%s” doesn’t fall on any day between the start and the end of classes." % f["que"])
    return out


def dias_de(h, f):
    """Los días de verdad en los que hay esa clase, sin contar los festivos."""
    d = h["desde"] + timedelta(days=(f["dia"] - h["desde"].weekday()) % 7)
    out = []
    while d <= h["hasta"]:
        out += [d] if d not in h["sin"] else []
        d += timedelta(days=7)
    return out


# ---------------------------------------------------------------------------- el .ics

def _dobla(linea):
    """Las líneas de un .ics no pasan de 75 bytes: lo que sobra, debajo y con un espacio. Sin partir una letra por la mitad."""
    out, va = [], ""
    for c in linea:
        if len((va + c).encode("utf-8")) > (75 if not out else 74):
            out.append(va)
            va = ""
        va += c
    return "\r\n ".join(out + [va])


def _texto(s):
    return s.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace("\n", "\\n")


def _desfase(t):
    m = int(t.total_seconds() // 60)
    return "%s%02d%02d" % ("-" if m < 0 else "+", *divmod(abs(m), 60))


def _zona(nombre, desde, hasta):
    """Los cambios de hora de esas fechas. Sin esto, una clase de las nueve podría moverse una hora en octubre."""
    from zoneinfo import ZoneInfo
    z, t, fin = ZoneInfo(nombre), datetime(desde.year - 1, 1, 1, tzinfo=timezone.utc), datetime(hasta.year + 1, 12, 31, tzinfo=timezone.utc)
    antes, out = t.astimezone(z), ["BEGIN:VTIMEZONE", "TZID:" + nombre]

    def pon(tipo, cuando, de, a, sigla):
        out.extend(["BEGIN:" + tipo, "DTSTART:" + cuando, "TZOFFSETFROM:" + _desfase(de), "TZOFFSETTO:" + _desfase(a), "TZNAME:" + sigla, "END:" + tipo])
    pon("STANDARD", antes.strftime("%Y%m%dT%H%M%S"), antes.utcoffset(), antes.utcoffset(), antes.tzname())
    while t < fin:
        t += timedelta(hours=1)
        x = t.astimezone(z)
        if x.utcoffset() != antes.utcoffset():
            pon("DAYLIGHT" if x.dst() else "STANDARD", (t.replace(tzinfo=None) + antes.utcoffset()).strftime("%Y%m%dT%H%M%S"), antes.utcoffset(), x.utcoffset(), x.tzname())
        antes = x
    return out + ["END:VTIMEZONE"]


def ics(h, zona, ahora):
    sueltas = [f["fecha"] for f in h["filas"] if "fecha" in f]
    desde, hasta = min(sueltas + [h["desde"] or date.max]), max(sueltas + [h["hasta"] or date.min])
    L = ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//UrsaOS//timetable//EN", "CALSCALE:GREGORIAN", "X-WR-CALNAME:Classes", "X-WR-TIMEZONE:" + zona] + _zona(zona, desde, hasta)
    en = lambda d, m: ";TZID=%s:%sT%02d%02d00" % (zona, d.strftime("%Y%m%d"), *divmod(m, 60))      # noqa: E731
    for f in h["filas"]:
        suyos = dias_de(h, f) if "dia" in f else [f["fecha"]]
        if not suyos:
            continue
        # El mismo nombre siempre: si se corrige y se vuelve a abrir, cambia la clase en vez de repetirla
        quien = hashlib.sha1(("%s|%s|%s|%s" % (f["que"], f.get("dia"), f.get("fecha"), f["de"])).encode("utf-8")).hexdigest()[:20]
        L += ["BEGIN:VEVENT", "UID:%s-timetable" % quien, "DTSTAMP:" + ahora.strftime("%Y%m%dT%H%M%SZ"), "SUMMARY:" + _texto(f["que"])]
        L += ["LOCATION:" + _texto(f["aula"])] if f["aula"] else []
        if f["de"] is None:
            L += ["DTSTART;VALUE=DATE:" + suyos[0].strftime("%Y%m%d"), "DTEND;VALUE=DATE:" + (suyos[0] + timedelta(days=1)).strftime("%Y%m%d")]
        else:
            L += ["DTSTART" + en(suyos[0], f["de"]), "DTEND" + en(suyos[0], f["a"])]
        if "dia" in f and len(suyos) > 1:
            L.append("RRULE:FREQ=WEEKLY;COUNT=%d" % ((suyos[-1] - suyos[0]).days // 7 + 1))
            faltan = [suyos[0] + timedelta(days=7 * i) for i in range((suyos[-1] - suyos[0]).days // 7)]
            L += ["EXDATE" + en(d, f["de"]) for d in faltan if d in h["sin"]]
        L.append("END:VEVENT")
    return "\r\n".join(_dobla(x) for x in L + ["END:VCALENDAR"]) + "\r\n"


def zona_de_aqui():
    r = os.path.realpath("/etc/localtime")
    return r.split("zoneinfo/")[-1] if "zoneinfo/" in r else "Europe/Madrid"


def main(a):
    if not a or a[0].startswith("-"):
        print(__doc__.strip())
        return 2
    zona = a[a.index("--zona") + 1] if "--zona" in a[:-1] else zona_de_aqui()
    try:
        with open(a[0], encoding="utf-8") as f:
            h = leer(f.read())
        sale = ics(h, zona, datetime.now(timezone.utc))
    except (OSError, Mal) as e:
        print("\n".join("✗ " + x for x in str(e).splitlines()), file=sys.stderr)
        return 1
    ruta = os.path.splitext(a[0])[0] + ".ics"
    with open(ruta, "w", encoding="utf-8", newline="") as f:
        f.write(sale)
    clases = [f for f in h["filas"] if "dia" in f]
    print("✓ %s: %d classes a week%s%s" % (ruta, len(clases), " and %d one-off days" % (len(h["filas"]) - len(clases)) if len(h["filas"]) > len(clases) else "",
                                             ", from %s to %s" % (h["desde"], h["hasta"]) if h["desde"] else ""))
    for f in sorted(clases, key=lambda f: (f["dia"], f["de"])):
        print("  %-10s %5s–%-5s %s%s · %d days" % (NOMBRES[f["dia"]], hora(f["de"]), hora(f["a"]), f["que"], " (%s)" % f["aula"] if f["aula"] else "", len(dias_de(h, f))))
    for f in sorted((f for f in h["filas"] if "fecha" in f), key=lambda f: f["fecha"]):
        print("  %-10s %s %s%s" % (NOMBRES[f["fecha"].weekday()], f["fecha"], "%s–%s " % (hora(f["de"]), hora(f["a"])) if f["de"] is not None else "", f["que"]))
    for x in avisos(h):
        print("⚠️ " + x)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
