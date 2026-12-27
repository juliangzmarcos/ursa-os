"""
camino.py — el camino hasta los finales (24 dic 2026): todos los bloques de estudio que quedan, de los planes de cada examen.

Lee la tabla «Día | … | Bloque | Tiempo | ✓» de cada plan-final.md (el original; lo escribe la skill preparar-examen) y la de detalle
(«# | Bloque | Tiempo»), de donde salen el nombre y lo que dura cada uno. Si un bloque está en el Calendario, manda su día y su hora: es lo
que cambia cuando él mueve algo hablando, y el plan se pone al día después.

  todo(examenes, hoy, eventos)      → {desde, hasta, bloques: [...], asignaturas: [...], libres: [...], simulacros: [...]}
  marcar(asig, id, hecho, hoy)      → pone o quita el ✓ de ese bloque en su plan (solo esa casilla; guarda antes una copia)
"""
import os
import re
import shutil
import threading

import nucleo
import repasar
import simulacros

ESTADO = os.environ.get("URSA_ESTADO", os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "estado"))
_cerrojo = threading.Lock()
DIA = re.compile(r"\b(\d{1,2})(?:\s+(ene|feb|mar|abr|may|jun|jul|ago|sep|oct|nov|dic)\b)?")
NUMERO = re.compile(r"(?:^|(?<=[·—\s]))(\d{1,2})\s*·\s*")
EN_CALENDARIO = re.compile(r"\b(?:paso|bloque)s?\s+(\d{1,2})\b", re.I)
HECHO = re.compile(r"^(?:✓|✅|\[x\])", re.I)


def minutos(s):
    """«1 h 30» → 90 · «45 min» → 45 · «17 h» → 1020 · lo demás, 0."""
    m = re.search(r"(\d+)\s*h(?:\s*(\d{1,2}))?|(\d+)\s*min", s or "")
    return 0 if not m else int(m.group(3)) if m.group(3) else int(m.group(1)) * 60 + int(m.group(2) or 0)


def celdas(linea):
    return [c.strip() for c in linea.strip().strip("|").split("|")]


def limpio(s):
    return re.sub(r"\s+", " ", re.sub(r"[*`💭]", "", re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", s))).strip(" .·—:")      # los __init__ se quedan como son


def _mayuscula(s):
    return s[:1].upper() + s[1:]


def tablas(texto):
    """[(cabecera, [(nº de línea, celdas)])] de todas las tablas del fichero."""
    out, L = [], texto.split("\n")
    i = 0
    while i < len(L):
        if L[i].startswith("|") and i + 1 < len(L) and re.match(r"^\|[\s:|-]+$", L[i + 1]):
            cab, filas, j = [nucleo.normal(limpio(c)) if c != "✓" else "✓" for c in celdas(L[i])], [], i + 2
            while j < len(L) and L[j].startswith("|"):
                filas.append((j, celdas(L[j])))
                j += 1
            out.append((cab, filas))
            i = j
        i += 1
    return out


def _col(cab, *nombres):
    return next((i for i, c in enumerate(cab) for n in nombres if c.startswith(n)), None)


def detalle(tabs):
    """{número: (nombre, minutos)} de la tabla de los bloques."""
    for cab, filas in tabs:
        q, t = _col(cab, "bloque", "paso"), _col(cab, "tiempo")
        if cab and cab[0] == "#" and q is not None and t is not None:
            return {int(limpio(c[0])): (limpio(c[q]), minutos(c[t])) for _, c in filas if len(c) > max(q, t) and limpio(c[0]).isdigit()}
    return {}


RESTO = "el resto"           # lo que va en la fila sin número: «10 · rellenar · víspera»


def _hechos(casilla, numeros):
    """Los números que da por hechos esa casilla (0 es «el resto»): «✓» son todos; «✓ 4 (app…)», solo el 4."""
    if not HECHO.match(casilla):
        return set()
    solo = re.match(r"^\S+\s+((?:\d{1,2}|el resto)(?:, (?:\d{1,2}|el resto))*)(?: \(app|$)", casilla)
    return {0 if x == RESTO else int(x) for x in solo.group(1).split(", ")} & set(numeros) or set(numeros) if solo else set(numeros)


def leer_plan(asig, texto, hoy):
    """Los bloques del plan, uno por número. `linea` es la de su fila, para poder marcarlo."""
    tabs = tablas(texto)
    det = detalle(tabs)
    for cab, filas in tabs:
        q = _col(cab, "bloque", "paso")
        if not cab or not cab[0].startswith("dia") or cab[-1] != "✓" or q is None:
            continue
        t, h, mes, antes, out = _col(cab, "tiempo") or q + 1, _col(cab, "hora"), None, 0, []
        for n_linea, c in filas:
            m = DIA.search(nucleo.normal(limpio(c[0]))) if len(c) == len(cab) else None
            if not m or "📝" in c[q]:
                continue
            d = int(m.group(1))
            mes = repasar.MESES[m.group(2)] if m.group(2) else mes % 12 + 1 if mes and d < antes else mes
            f = repasar._cerca(d, mes, hoy) if mes else None
            if not f:
                continue
            antes, que, total = d, limpio(c[q]), minutos(c[t])
            hora = re.search(r"\d{1,2}:\d\d", c[h]) if h is not None else None
            nums = [int(x) for x in NUMERO.findall(que)]
            hechos = _hechos(c[-1], nums + [0])
            base = {"asig": asig, "fecha": f.isoformat(), "hora": hora.group(0).zfill(5) if hora else "", "linea": n_linea}
            trozos = [x.strip(" ·—") for x in NUMERO.split(que)[2::2]]
            falta = total
            for n, corto in zip(nums, trozos):
                nombre, dura = det.get(n, (corto, 0))
                dura = min(dura or total // len(nums), falta) or 30
                falta -= dura
                out.append(dict(base, id="%s-%d" % (asig, n), n=n, que=_mayuscula(nombre or corto), min=dura, hecho=n in hechos))
            if not nums or falta >= 20:       # el simulacro, la víspera, o lo que va detrás de los números en la misma fila
                resto = re.split(r" · ", que)[-1] if nums else re.sub(r"\s*\(\d[^)]*\)", "", que)
                out.append(dict(base, id="%s-%s" % (asig, f.isoformat()), n=0, que=_mayuscula(re.sub(r"\s*\(\d[^)]*\)", "", resto).strip()), min=falta if nums else total,
                                hecho=0 in hechos))
        return out
    return []


def _planes(asig, hoy):
    """[(ruta, texto)] de los planes vigentes con tabla de días."""
    carpeta, out = os.path.join(nucleo.CUATRI, asig), []
    vigentes = repasar.planes(asig, hoy)
    for f in sorted(os.listdir(carpeta)) if os.path.isdir(carpeta) else []:
        if re.fullmatch(r"plan-[\w-]+\.md", f) and "soluciones" not in f:
            ruta = os.path.join(carpeta, f)
            texto = nucleo.leer(ruta) or ""
            if texto in vigentes:
                out.append((ruta, texto))
    return out


def todo(examenes, hoy, eventos=()):
    finales = {}
    for e in sorted(examenes or [], key=lambda e: e.get("dias", 0)):
        if e.get("asignatura") and e["dias"] >= 0:
            finales.setdefault(e["asignatura"], e)
    evs = eventos if isinstance(eventos, (list, tuple)) else []
    puesto = {}
    for x in evs:
        n = EN_CALENDARIO.search(x.get("titulo", ""))
        if x.get("tipo") == "estudio" and x.get("asignatura") and n:
            puesto.setdefault("%s-%s" % (x["asignatura"], n.group(1)), x)
    bloques, asigs, simus = [], [], []
    for asig, e in finales.items():
        suyos, plan = next(((b, texto) for _, texto in _planes(asig, hoy) for b in [leer_plan(asig, texto, hoy)] if b), ([], ""))
        if not suyos:
            continue
        for b in suyos:
            x = puesto.get(b["id"])
            if x and not b["hecho"]:
                ini, fin = x["inicio"], x["fin"]
                b.update(fecha=ini[:10], hora=ini[11:16], min=_entre(ini, fin) or b["min"])
            b.pop("linea")
        bloques += suyos
        simus += [s for s in [simulacros.de(asig, plan, suyos)] if s]
        hechos = [b for b in suyos if b["hecho"]]
        asigs.append({"asig": asig, "nombre": nucleo.ASIGNATURAS.get(asig, asig), "examen": (e.get("fecha") or "")[:10], "cuando": e.get("cuando", ""), "dias": e["dias"],
                      "total": len(suyos), "hechos": len(hechos), "min": sum(b["min"] for b in suyos), "min_hechos": sum(b["min"] for b in hechos)})
    bloques.sort(key=lambda b: (b["fecha"], b["hora"] or "99", b["asig"], b["n"] or 99))
    libres = sorted({x["inicio"][:10] for x in evs if x.get("todoElDia") and "sin estudi" in nucleo.normal(x.get("titulo", ""))})
    return {"desde": min([hoy.isoformat()] + [b["fecha"] for b in bloques]), "hasta": max([a["examen"] for a in asigs] or [""]), "bloques": bloques, "asignaturas": asigs, "libres": libres, "simulacros": simus}


def _entre(a, b):
    h = lambda s: int(s[11:13]) * 60 + int(s[14:16])
    return h(b) - h(a) if a[:10] == b[:10] else 0


def marcar(asig, bid, hecho, hoy=None):
    """(ok, info). Cambia solo la última casilla de la fila de ese bloque, si el fichero sigue igual."""
    hoy = hoy or nucleo.ahora().date()
    if asig not in nucleo.ASIGNATURAS or not str(bid).startswith(asig + "-"):
        return False, "ese bloque no lo conozco"
    with _cerrojo:
        for ruta, texto in _planes(asig, hoy):
            suyos = leer_plan(asig, texto, hoy)
            b = next((x for x in suyos if x["id"] == bid), None)
            if not b:
                continue
            if b["hecho"] == hecho:
                return True, "ya estaba así"
            misma = [x for x in suyos if x["linea"] == b["linea"]]
            si = [x for x in misma if (hecho if x is b else x["hecho"])]
            L = texto.split("\n")
            fila = L[b["linea"]].rstrip()
            corte = fila.rstrip("|").rindex("|") + 1 if fila.endswith("|") else None
            if corte is None:
                return False, "la fila del plan no está como espero"
            fecha = "app, %d %s" % (hoy.day, [k for k, v in repasar.MESES.items() if v == hoy.month][0])
            nuevo = "" if not si else "✓ (%s)" % fecha if len(si) == len(misma) else "✓ %s (%s)" % (", ".join(str(x["n"]) if x["n"] else RESTO for x in si), fecha)
            L[b["linea"]] = "%s %s |" % (fila[:corte], nuevo) if nuevo else fila[:corte] + " |"
            _copia(ruta, asig, hoy)
            if nucleo.leer(ruta) != texto:
                return False, "Claude está escribiendo en ese plan ahora mismo: prueba en un momento"
            tmp = ruta + ".panel-tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                f.write("\n".join(L))
            os.chmod(tmp, os.stat(ruta).st_mode & 0o777)
            os.replace(tmp, ruta)
            return True, "¡Bloque hecho! 💪" if hecho else "Vuelve a estar por hacer"
    return False, "no encuentro ese bloque en el plan"


def poner(estado, bid, hecho):
    """El mismo ✓ en lo ya calculado, para que no desaparezca unos segundos hasta el cálculo entero."""
    c = (estado or {}).get("camino") or {}
    for b in c.get("bloques") or []:
        if b["id"] == bid and b["hecho"] != hecho:
            b["hecho"] = hecho
            for a in c.get("asignaturas") or []:
                if a["asig"] == b["asig"]:
                    a["hechos"] += 1 if hecho else -1
                    a["min_hechos"] += b["min"] if hecho else -b["min"]
            for s in c.get("simulacros") or []:
                if s["bloque"] == bid:
                    s["hecho"] = hecho


def _copia(ruta, asig, hoy):
    """universidad no está en git: la primera vez que se toca un plan cada día, se guarda cómo estaba."""
    d = os.path.join(ESTADO, "planes")
    os.makedirs(d, exist_ok=True)
    a = os.path.join(d, "%s-%s.md" % (asig, hoy.isoformat()))
    if not os.path.exists(a):
        shutil.copy2(ruta, a)
