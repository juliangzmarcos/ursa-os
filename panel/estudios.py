# -*- coding: utf-8 -*-
"""
estudios.py — cómo van los estudios: clases y apuntes, notas, vocabulario, tarjetas y tipos de ejercicio de cada mapa. Solo lee.
"""
import glob
import hashlib
import importlib.util
import json
import os
import re
import subprocess
import time

import hojas
import nucleo

_estado_mod = None


def _modulo_estado():
    """estado-asignaturas.py de universidad, importado tal cual (no se copia su código)."""
    global _estado_mod
    if _estado_mod is None:
        ruta = os.path.join(nucleo.ORG, "estado-asignaturas.py")
        spec = importlib.util.spec_from_file_location("estado_asignaturas", ruta)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        _estado_mod = mod
    return _estado_mod


COL_EN = ("ingles", "english", "word", "verb", "term", "termino")
COL_ES = ("espanol", "en espanol", "spanish", "significado", "meaning", "what it asks for")


def vocabulario(asig):
    """Las palabras de `apuntes/vocabulario.md`. Mira la cabecera de cada tabla para saber qué
    columna es el inglés y cuál la traducción (Álgebra tiene una "Español | Inglés"); las
    tablas que no son de vocabulario (p. ej. "Símbolo | Cómo se escribe") se ignoran."""
    out = []
    for cab, filas in nucleo.tablas(nucleo.leer(os.path.join(nucleo.CUATRI, asig, "apuntes", "vocabulario.md"))):
        n = [nucleo.normal(nucleo.sin_markdown(c)) for c in cab]
        en = next((i for i, c in enumerate(n) if c in COL_EN), None)
        candidatas = [(COL_ES.index(c), i) for i, c in enumerate(n) if c in COL_ES]
        if en is None or not candidatas:
            continue
        es = min(candidatas)[1]          # si hay varias, "español" gana a "meaning"
        for f in filas:
            if len(f) > max(en, es):
                a, b = nucleo.sin_markdown(f[en]), nucleo.sin_markdown(f[es])
                if a and b and a != b:
                    out.append({"en": a, "es": b})
    return out


def tarjetas_propias(asig):
    """Tarjetas de pregunta y respuesta que deje Claude al hacer los apuntes:
    `apuntes/tarjetas.md` con una tabla `| Pregunta | Respuesta |` (formato propuesto)."""
    out = []
    for cab, filas in nucleo.tablas(nucleo.leer(os.path.join(nucleo.CUATRI, asig, "apuntes", "tarjetas.md"))):
        if len(cab) < 2 or nucleo.normal(nucleo.sin_markdown(cab[0])) != "pregunta":
            continue
        out += [{"q": nucleo.sin_markdown(f[0]), "a": nucleo.sin_markdown(f[1])} for f in filas if len(f) >= 2 and f[0] and f[1]]
    return out


def asignaturas():
    if not os.path.exists(os.path.join(nucleo.ORG, "estado-asignaturas.py")):
        d = _cuenta_apuntes()
    else:
        d = _modulo_estado().datos()
    out = []
    for asig, nombre in nucleo.ASIGNATURAS.items():
        x = d.get(asig, {})
        clases = x.get("clases", [])
        con = sum(1 for _, e in clases if e.startswith("✅"))
        temas = []
        for fichero, _, _ in sorted(x.get("apuntes", []), key=lambda a: hojas.orden(a[0])):
            if fichero in hojas.NO_SON_TEMAS:
                continue
            md = nucleo.leer(os.path.join(nucleo.CUATRI, asig, "apuntes", fichero))
            # La línea "**Estado del tema:**" entera (estado-asignaturas.py la corta a 60 caracteres)
            m = re.search(r"\*\*Estado del tema:\*\*\s*(.+)", md)
            nota = nucleo.sin_markdown(m.group(1)) if m else ""
            if not m:
                est = "sin marcar"          # el apunte no dice cómo va: no se inventa
            elif nota.startswith("✅") or nucleo.normal(nota).startswith("cerrado"):
                est = "cerrado"
            else:
                est = "abierto"
            nota = re.sub(r"^(✅|🔄)\s*", "", nota)
            nota = re.sub(r"^(abierto|cerrado)\s*[—-]\s*", "", nota)
            temas.append({"tema": nucleo.recorta(hojas.nombre_tema(fichero, md.partition("\n")[0]), 60), "estado": est,
                          "nota": nucleo.recorta(nota, 120), "fichero": fichero})
        practica = [os.path.basename(p) for p in x.get("examenes", [])]
        out.append({
            "carpeta": asig, "nombre": nombre,
            "clases": len(clases), "con_apuntes": con, "sin_apuntes": len(clases) - con,
            "clases_detalle": [{"fecha": f, "estado": e} for f, e in clases],
            "temas": temas,
            "material": sum(len(v) for v in x.get("material", {}).values()),
            "ejercicios": len(x.get("ejercicios", [])),
            "examenes_practica": len([p for p in practica if "solution" not in p and "solucion" not in p]),
            "vocabulario": len(vocabulario(asig)), "hojas": hojas.cuantas(asig), "apuntes": len(hojas.apuntes(asig)),
        })
    return out


def notas_asignatura(asig):
    """Sección "## Notas" del README de la asignatura (formato propuesto, decidido el 27 sep):

    | Parte | Peso | Nota | Mínimo |
    |---|---|---|---|
    | Labs | 20 % | 8,5 | |
    | Final | 50 % | | 4 |

    Si no hay sección con ese nombre, vale la primera tabla del README que tenga su peso y su nota (25 dic). Mientras no exista, la
    tarjeta dice "sin notas todavía"."""
    texto = nucleo.leer(os.path.join(nucleo.CUATRI, asig, "README.md"))
    m = re.search(r"^##\s+Notas\s*$(.*?)(?=^##\s|\Z)", texto, re.M | re.S)
    tablas = nucleo.tablas(m.group(1)) if m else [t for t in nucleo.tablas(texto) if [nucleo.normal(x)[:4] for x in t[0][1:3]] == ["peso", "nota"]][:1]
    num = lambda s: float(s.replace(",", ".")) if re.match(r"^\d+([.,]\d+)?$", s or "") else None
    partes = []
    for _, filas in tablas:
        for c in filas:
            c = [nucleo.sin_markdown(x) for x in c] + ["", "", ""]
            peso = num(re.sub(r"\s*%\s*$", "", c[1]))
            if c[0] and peso is not None:
                partes.append({"n": c[0], "peso": peso, "nota": num(c[2]), "minimo": num(c[3])})
    return partes or None


def notas():
    out = []
    for asig, nombre in nucleo.ASIGNATURAS.items():
        out.append({"carpeta": asig, "nombre": nombre, "partes": notas_asignatura(asig)})
    return out


CLASES_VALE = 24 * 3600   # lo que vale el último recuento bueno si ahora falla


def _cuenta_apuntes():
    """Sin los scripts del organizador: de cada asignatura, los apuntes que hay en su carpeta `apuntes/`."""
    out = {}
    for asig in nucleo.ASIGNATURAS:
        fs = sorted(os.path.basename(f) for f in glob.glob(os.path.join(nucleo.CUATRI, asig, "apuntes", "*.md")))
        out[asig] = {"clases": [], "apuntes": [(f, "", 0) for f in fs], "examenes": glob.glob(os.path.join(nucleo.CUATRI, asig, "examenes", "*"))}
    return out


def estado_clases():
    """El recuento de clases. Si falla, el último bueno de hace menos de un día, sin error. Hasta el 22 dic valía 30
    min y en memoria, y no bastaba: con la tapa cerrada el Mac se despierta solo unos segundos (pmset: el 21 dic a las
    9:31:58, 6 s) y el recuento no acaba, después de toda la noche sin uno bueno. Ahora se guarda en
    cache/estado_clases.json. Si lleva más de un día fallando, sale el error (y el latido avisa)."""
    guardado = os.path.join(nucleo.CACHE, "estado_clases.json")
    v = _estado_clases_ahora()
    if "error" not in v:
        try:
            with open(guardado + ".nuevo", "w", encoding="utf-8") as f:
                json.dump({"cuando": time.time(), "valor": v}, f, ensure_ascii=False)
            os.replace(guardado + ".nuevo", guardado)
        except OSError:
            pass
        return v
    try:
        with open(guardado, encoding="utf-8") as f:
            g = json.load(f)
        if 0 <= time.time() - g["cuando"] < CLASES_VALE:
            return dict(g["valor"])
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return v


def _estado_clases_ahora():
    if not os.path.exists(os.path.join(nucleo.ORG, "estado-clases.sh")):
        return {}
    # Si falla, con el motivo que da el script (10 nov): «no respondió» a secas, dos veces (6 y 10 nov) y
    # bien al repetirlo, no dejaba saber si era el Calendario, el tiempo o otra cosa. La tercera, el 29 nov a las
    # 9:30 (al despertar el Mac), avisó al iPhone y a las 18:10 tardaba 4 s: si no responde, se repite una vez.
    for intento in (1, 2):
        try:
            r = subprocess.run(["bash", os.path.join(nucleo.ORG, "estado-clases.sh"), "--resumen"],
                               capture_output=True, text=True, timeout=15)
            break
        except subprocess.TimeoutExpired:
            if intento == 2:
                return {"error": "estado-clases.sh no respondió en 15 s, dos veces seguidas"}
        except (OSError, subprocess.SubprocessError):
            return {"error": "estado-clases.sh no arrancó"}
    out = r.stdout if r.returncode == 0 else None
    if not out:
        motivo = (r.stdout.strip() or r.stderr.strip() or "sin salida").splitlines()[0][:150]
        return {"error": "estado-clases.sh falló: %s" % motivo}
    m = re.search(r"(\d+) sin audio", out.strip().splitlines()[0])
    return {"sin_audio": int(m.group(1)) if m else 0}


def estudio():
    """Tipos de ejercicio por estado en los mapas de estudio (<asignatura>/estudio.md).
    Sustituye al antiguo POR-EXPLICAR.md (10 oct 2026). Solo cuenta: no lee nada más."""
    cuenta = {"rojo": 0, "amarillo": 0, "verde": 0, "gris": 0}
    marca = {"🔴": "rojo", "🟡": "amarillo", "🟢": "verde", "⬜": "gris"}
    por_asig = {}   # lo mismo, por asignatura (12 oct: sustituye a las barras de «clases con apuntes», siempre llenas)
    for f in sorted(glob.glob(os.path.join(nucleo.CUATRI, "*", "estudio.md"))):
        una = {"rojo": 0, "amarillo": 0, "verde": 0, "gris": 0}
        for e in re.findall(r"^\| (🔴|🟡|🟢|⬜) \|", nucleo.leer(f) or "", re.M):
            cuenta[marca[e]] += 1
            una[marca[e]] += 1
        una["total"] = sum(una.values())
        por_asig[os.path.basename(os.path.dirname(f))] = una
    cuenta["total"] = sum(cuenta.values())
    cuenta["por_asignatura"] = por_asig
    return cuenta


def repaso(hoy, n=6, exs=()):
    """Las tarjetas de hoy: preguntas de `tarjetas.md` (si las hay) y vocabulario. Salen siempre las mismas durante el
    día (semilla = la fecha) y cambian cada día. Con exámenes a la vista, solo de esas asignaturas (23 dic: a tres semanas
    de los finales salían palabras de las que ya no tenían)."""
    con_examen = {e.get("asignatura") for e in exs if e["dias"] <= 60} - {None, ""}
    r = _repaso(hoy, n, con_examen) if con_examen else {"lista": []}
    return r if r["lista"] else _repaso(hoy, n, set(nucleo.ASIGNATURAS))


def _repaso(hoy, n, cuales):
    fondo = []
    for asig, nombre in nucleo.ASIGNATURAS.items():
        if asig not in cuales:
            continue
        for t in tarjetas_propias(asig):
            fondo.append({"asig": nombre, "q": t["q"], "a": t["a"], "tipo": "pregunta"})
        for v in vocabulario(asig):
            fondo.append({"asig": nombre, "q": v["en"], "a": v["es"], "tipo": "vocabulario"})
    if not fondo:
        return {"lista": [], "palabra": None, "total": 0}
    orden = sorted(fondo, key=lambda t: hashlib.md5((hoy.isoformat() + t["q"]).encode()).hexdigest())
    preguntas = [t for t in orden if t["tipo"] == "pregunta"]
    lista = (preguntas[:3] + [t for t in orden if t["tipo"] == "vocabulario"])[:n]
    vocab = [t for t in orden if t["tipo"] == "vocabulario"]
    palabra = vocab[-1] if vocab else None   # distinta de las tarjetas del día
    return {"lista": lista, "palabra": palabra, "total": len(fondo)}
