# -*- coding: utf-8 -*-
"""
hojas.py — lo que hay que saberse de cada tema (25 dic 2026): el resumen que ya llevan los apuntes, sin el resto. Solo lee; no gasta nada.

De cada apunte coge los apartados «##» que se llaman como un resumen («Resumen para el examen», «Lo que hay que saber», «Fórmulas»…). De sus tablas
y de sus listas («**palabra**: lo que es») salen además tarjetas para repasarlo sin mirar. Y junto a ellas, lo que haya hecho a mano: sus esquemas y chuletas.
"""
import glob
import os
import re
import unicodedata

import nucleo

# Cómo se tiene que llamar el apartado, sin emojis ni número delante. Al principio: «Hash: las funciones resumen» no lo es
ES_RESUMEN = re.compile(r"^(resumen|en una hoja|lo que hay que saber|para el examen|lo que sale en el examen|formulas?\b|formulario|chuleta|puntos clave|"
                        r"summary|on one page|cheat ?sheet|what you need to know|key (points|formulas|ideas))")
A_MANO = re.compile(r"^(esquema|formulario|tabla|chuleta|resumen|mapa)", re.I)
SE_ABREN = (".pdf", ".jpg", ".jpeg", ".png", ".heic", ".html")
LARGO = 260                      # una tarjeta con más letras que esto no se lee: se queda en la hoja


def _nombre(titulo):
    """«0. 🎯 Resumen para el examen *(3 mar 2027)*» → «Resumen para el examen»."""
    s = nucleo.sin_markdown(titulo)
    s = re.sub(r"\s*\([^)]*\d{4}\)\s*$", "", s)
    s = re.sub(r"^[^\w¿¡]*\d+(\.\d+)*[.)]?\s+", "", s)
    while s and s[0] not in "¿¡(\"«“" and unicodedata.category(s[0]) in ("So", "Sk", "Zs", "Mn", "Cf", "Po", "Pd"):   # dibujos y adornos
        s = s[1:]
    return re.sub(r"^([①-⑳]) [\U0001F300-\U0001FAFF\u2600-\u27BF\ufe0f]+ ", r"\1 ", s).strip()


def apartados(texto):
    """[(título, markdown)] de los apartados que son un resumen. Lo que va entre ``` no cuenta como título."""
    out, dentro, codigo = [], None, False
    for linea in (texto or "").splitlines():
        if linea.lstrip().startswith("```"):
            codigo = not codigo
        m = None if codigo else re.match(r"^(#{1,2})\s+(.+?)\s*$", linea)
        if m:
            n = _nombre(m.group(2))
            dentro = (n, []) if len(m.group(1)) == 2 and ES_RESUMEN.match(nucleo.normal(n)) else None
            if dentro:
                out.append(dentro)
        elif dentro:
            dentro[1].append(linea)
    limpios = [(n, re.sub(r"(^|\n+)-{3,}\s*$", "", "\n".join(ls).strip()).strip()) for n, ls in out]
    return [(n, md) for n, md in limpios if md]


SUELTA = re.compile(r"^([^\w*`¿¡(]*(?:\*{2,3}.+?\*{2,3}|`[^`]+`|\*[^*]+\*))\s*(?:\([^)]*\)\s*)?(?::|—|–|→|⟹|=)\s*(.{4,})$")
SOLO_DONDE = re.compile(r"^(donde|aqui|§|slide|pag|apartado|ref|where)")
SIN_PREGUNTA = re.compile(r"^(part-?\d+|[\d\s.,·–§-])+$", re.I)      # «12, 15» o «part-1 · 2, 4»: números de ejercicio, no preguntas


def _sin_enlaces(s):
    """Un enlace a otro fichero no lleva a ningún sitio dentro de la app: se queda su texto."""
    s = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", s)
    s = re.sub(r"\[([^\]]+)\]\([^)\s]+\)", r"\1", s)
    s = re.sub(r"</?code>", "`", re.sub(r"</?(?:i|b|u|em|strong|sub|sup|kbd|mark)>", "", s))
    return re.sub(r"\s*<br\s*/?>\s*", " · ", s).strip()


def _se_tapan(cab, filas):
    """(qué columna pregunta, cuáles contestan). Las que solo dicen dónde está no cuentan; si la primera numera las filas, pregunta la
    segunda; y si son números de página o de ejercicio, no pregunta ninguna."""
    if len(cab) > 2 and [f[0] for f in filas] == [str(i + 1) for i in range(len(filas))]:
        return 1, [i for i in range(2, len(cab)) if not SOLO_DONDE.match(nucleo.normal(nucleo.sin_markdown(cab[i])))]
    if sum(1 for f in filas if SIN_PREGUNTA.match(nucleo.sin_markdown(f[0]) or "0")) * 2 > len(filas):
        return 0, []
    return 0, [i for i, c in enumerate(cab) if i and not SOLO_DONDE.match(nucleo.normal(nucleo.sin_markdown(c)))]


def bloques(md):
    """El markdown ya partido, para que la app solo tenga que pintarlo: [{t, …}] con t = titulo · texto · punto · tabla · codigo · cita · tapado.
    Lo de dentro de un <details> («la solución: hazlo tú primero») va en `dentro`, y la app no lo enseña hasta que se toca.
    Los puntos que son «**palabra**: lo que es» llevan además q y a, para poder tapar la respuesta."""
    out, lineas, i = [], md.splitlines(), 0
    while i < len(lineas):
        cruda, l = lineas[i], lineas[i].strip()
        i += 1
        sigue = out[-1] if out and lineas[i - 2].strip() and i > 1 else None      # sin una línea en blanco en medio, es el mismo párrafo
        punto = re.match(r"^([-*•]|\d+[.)])\s+(.+)$", l)
        if l.startswith("```"):
            codigo = []
            while i < len(lineas) and not lineas[i].strip().startswith("```"):
                codigo.append(lineas[i].rstrip())
                i += 1
            i += 1
            if any(codigo):
                out.append({"t": "codigo", "x": "\n".join(codigo).strip("\n")})
        elif l.startswith("<details"):
            hondo, suyas = l.count("<details") - l.count("</details>"), [l[l.index(">") + 1:] if ">" in l else ""]      # puede ir entera en una línea
            while i < len(lineas) and hondo:
                hondo += lineas[i].count("<details") - lineas[i].count("</details>")
                suyas.append(lineas[i])
                i += 1
            suyo = re.sub(r"</details>\s*$", "", "\n".join(suyas))
            nombre = re.search(r"<summary>(.*?)</summary>", suyo, re.S)
            dentro = bloques(suyo[nombre.end():] if nombre else suyo)
            if dentro:
                out.append({"t": "tapado", "x": _sin_enlaces(" ".join(nombre.group(1).split())) if nombre else "Lo que hay detrás", "dentro": dentro})
        elif not l or re.match(r"^([-*_])(\s*\1){2,}$", l):
            continue
        elif l.startswith("#"):
            out.append({"t": "titulo", "x": _sin_enlaces(l.lstrip("# "))})
        elif l.startswith("|") and i < len(lineas) and lineas[i].strip().startswith("|") and set(lineas[i].strip()) <= set("|-: "):
            cab, filas = nucleo.celdas(l), []
            i += 1
            while i < len(lineas) and lineas[i].strip().startswith("|"):
                f = [_sin_enlaces(c) for c in nucleo.celdas(lineas[i])]
                filas.append((f + [""] * len(cab))[:len(cab)])
                i += 1
            cab = [_sin_enlaces(c) for c in cab]
            if filas and not any(nucleo.normal(c) == "minutos" for c in cab):      # en qué minuto de la grabación se dijo: aquí no hace falta
                pregunta, tapa = _se_tapan(cab, filas)
                out.append({"t": "tabla", "cab": cab, "filas": filas, "pre": pregunta, "tapa": tapa})
        elif l.startswith(">"):
            x = _sin_enlaces(l.lstrip("> "))
            if sigue and sigue["t"] == "cita":
                sigue["x"] = (sigue["x"] + " " + x).strip()
            elif x:
                out.append({"t": "cita", "x": x})
        elif punto:
            m = punto.group(1)
            out.append({"t": "punto", "n": min(2, (len(cruda) - len(cruda.lstrip())) // 2), "m": m if m[0].isdigit() else "•", "x": _sin_enlaces(punto.group(2))})
        elif sigue and sigue["t"] in ("texto", "punto"):
            sigue["x"] += " " + _sin_enlaces(l)
        else:
            out.append({"t": "texto", "x": _sin_enlaces(l)})
    for b in out:
        m = SUELTA.match(b["x"]) if b["t"] == "punto" else None
        if m:
            b["q"], b["a"] = b["x"][:m.start(2)].rstrip(), m.group(2)
    return out


NO_SON_TEMAS = ("vocabulario.md", "tarjetas.md")
NUMERADO = re.compile(r"^(tema|chapter|units?|unidad|week|laboratorio|lab|modulo|module|practica)-(\d+(?:-\d+)?)-?(.*?)(?:\.md)?$")


def bien_escrito(nombre, titulo=""):
    """«polarizacion y ai» → «polarización y AI»: los ficheros van en minúsculas y sin tildes; el título de dentro, no."""
    con = {nucleo.normal(p): p.lower() for p in re.findall(r"[^\W\d_]+", titulo)}
    nombre = re.sub(r"[^\W\d_]+", lambda m: con.get(m.group(), m.group()), nombre)
    return re.sub(r"\b(ai|ia|nlp|cnn|svd|sql|html|css)\b", lambda m: m.group(1).upper(), nombre)


def _tema(fichero, titulo=""):
    """«chapter-5-waves-and-interference.md» → («5», «Waves and interference»)."""
    n, m = re.sub(r"\.md$", "", fichero), NUMERADO.match(fichero)
    corto = {"laboratorio": "Lab ", "lab": "Lab ", "practica": "Pr. "}.get(m.group(1), "") if m else ""
    num, resto = (corto + m.group(2).replace("-", "–"), m.group(3)) if m else ("", n)
    resto = bien_escrito((resto or n).replace("-", " ").strip(), titulo)
    return num, resto[:1].upper() + resto[1:]


def nombre_tema(fichero, titulo=""):
    """«units-2-4-computing.md» → «Units 2–4 · Computing»; si no va numerado, el nombre a secas."""
    m, (_, resto) = NUMERADO.match(fichero), _tema(fichero, titulo)
    if not m:
        return resto
    return "%s %s" % (bien_escrito(m.group(1), titulo).capitalize(), m.group(2).replace("-", "–")) + (" · " + resto if m.group(3) else "")


def orden(fichero):
    """Por número (el 2 antes que el 10), y los laboratorios al final."""
    m = re.search(r"\d+", fichero)
    return (1 if fichero.startswith(("lab", "practica")) else 0, int(m.group()) if m else 99, fichero)


def a_mano(asig):
    """Sus esquemas y sus chuletas: lo que ha hecho él, que se abre tal cual. Si está en PDF, el HTML de donde salió no sale."""
    base = os.path.join(nucleo.CUATRI, asig)
    rutas = [r for r in glob.glob(os.path.join(base, "*")) + glob.glob(os.path.join(base, "material", "propio", "*"))
             if A_MANO.match(os.path.basename(r)) and r.lower().endswith(SE_ABREN)]
    sin_ext = lambda r: os.path.splitext(r)[0]
    en_pdf = {sin_ext(r) for r in rutas if r.lower().endswith(".pdf")}
    rutas = [r for r in rutas if not (r.lower().endswith(".html") and sin_ext(r) in en_pdf)]
    out = []
    for r in sorted(rutas, key=lambda r: -os.path.getmtime(r)):
        n = os.path.basename(sin_ext(r)).replace("-", " ")
        n = re.sub(r"\s*(\d{4}) (\d\d) (\d\d)$", "", n)
        out.append({"nombre": n[:1].upper() + n[1:], "ruta": os.path.relpath(r, nucleo.DEV), "foto": r.lower().endswith((".jpg", ".jpeg", ".png", ".heic"))})
    return out


def de(asig):
    """Las hojas de una asignatura: [{tema, num, fichero, ruta, partes: [{titulo, bloques}]}], y lo suyo a mano."""
    if asig not in nucleo.ASIGNATURAS:
        return {"error": "no conozco esa asignatura"}
    lista = []
    for r in apuntes(asig):
        f = os.path.basename(r)
        md = nucleo.leer(r)
        partes = apartados(md)
        if partes:
            num, tema = _tema(f, md.partition("\n")[0])
            lista.append({"tema": tema, "num": num, "fichero": f, "ruta": os.path.relpath(r, nucleo.DEV),
                          "partes": [{"titulo": n, "bloques": bloques(md)} for n, md in partes]})
    lista.sort(key=lambda h: orden(h["fichero"]))
    return {"asig": asig, "nombre": nucleo.ASIGNATURAS[asig], "lista": lista, "a_mano": a_mano(asig)}


def apuntes(asig):
    """Sus apuntes, sin el vocabulario ni las tarjetas."""
    return [r for r in glob.glob(os.path.join(nucleo.CUATRI, asig, "apuntes", "*.md")) if os.path.basename(r) not in NO_SON_TEMAS]


def cuantas(asig):
    """Cuántos temas tienen hoja, para no enseñar el botón si no hay ninguna."""
    return sum(1 for r in apuntes(asig) if apartados(nucleo.leer(r)))


def tarjetas(asig):
    """Lo mismo, en tarjetas: en una tabla, la primera columna pregunta y la segunda contesta; en una lista, lo que va en negrita."""
    vistas, out = set(), []

    def pon(q, a, tema):
        q = re.sub(r"^[^\w¿¡|∫∑√(\[]+", "", nucleo.sin_markdown(q)).strip(" :—–→⟹=")
        a = nucleo.sin_markdown(a)
        k = nucleo.normal(q)
        if 2 <= len(q) <= LARGO and 2 <= len(a) <= LARGO and q != a and k not in vistas and not SIN_PREGUNTA.match(q):
            vistas.add(k)
            out.append({"q": q, "a": a, "tipo": "pregunta", "tema": tema})

    for h in de(asig).get("lista", []):
        tema = ("%s · " % h["num"] if h["num"] else "") + h["tema"]
        for b in (b for p in h["partes"] for b in p["bloques"]):
            if b["t"] == "tabla" and b["tapa"]:
                for f in b["filas"]:
                    pon(f[b["pre"]], f[b["tapa"][0]], tema)
            elif b.get("q"):
                pon(b["q"], b["a"], tema)
    return out
