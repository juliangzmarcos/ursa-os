#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
traducir.py — UrsaOS en otro idioma (27 dic 2026).

  python3 idiomas/traducir.py DESTINO               → el UrsaOS entero, en inglés, en esa carpeta (nueva, o una que ya hiciera él)
  python3 idiomas/traducir.py --faltan [FICHERO…]   → los textos que aún no tienen traducción, con su línea. Vacío: está todo

El original está en español y en un solo sitio: el código. De ahí sale la otra edición, cambiando **solo lo que va entre comillas**: ni los nombres, ni
los comentarios, ni una sola orden. Por eso la de siempre no cambia, y lo que queda es código normal: lo comprueban el compilador y sus pruebas.

  idiomas/en/textos/*.txt    por fichero (`== ruta`), cada texto y debajo, con sangría, el suyo. «=» es que se queda igual.
                             Lo que hay dentro de \\( ), { } o %s va tal cual. Con varias líneas: <<<, el de antes, ===, el nuevo y >>>.
                             En los que no son .swift ni .py (scripts, plist…) se cambia el trozo allí donde salga.
                             Y si empieza por » es un trozo de código, comillas incluidas: para la palabra que en un sitio se lee y en otro es una clave.
  idiomas/en/ficheros/       los que se escriben enteros: guías, plantillas y skills. Llevan la huella del original: si cambia, avisa --faltan.
  idiomas/en/nombres.json    cómo se llaman allí los ficheros y las carpetas que cambian de nombre, y los que no van. Donde se citen, cambian también.

URSA_ORIGINAL=<carpeta>: los originales se leen de otra copia de UrsaOS, y no de esta.
"""
import glob
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tokenize

URSA = os.path.abspath(os.environ.get("URSA_ORIGINAL") or os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
IDIOMA = os.environ.get("URSA_IDIOMA", "en")
AQUI = os.path.join(os.path.dirname(os.path.abspath(__file__)), IDIOMA)
NO_VAN = ("idiomas/", "pruebas/test_", ".github/")


class Mal(Exception):
    pass


# ---------------------------------------------------------------------------- encontrar los textos

def de_swift(s):
    """Los literales de fuera de los comentarios: [(inicio, fin, comillas de antes, texto, comillas de después)]. Lo de dentro de \\( ) va en el texto."""
    out, i, n = [], 0, len(s)

    def cadena(i):
        """(principio del texto, fin del texto, fin del literal)"""
        almohadillas = 0
        while s[i] == "#":
            almohadillas, i = almohadillas + 1, i + 1
        c = '"""' if s.startswith('"""', i) else '"'
        i += len(c)
        dentro, cierra, escapa = i, c + "#" * almohadillas, "\\" + "#" * almohadillas
        while i < n:
            if s.startswith(cierra, i):
                return dentro, i, i + len(cierra)
            if not s.startswith(escapa, i):
                i += 1
                continue
            i += len(escapa)
            if s[i] != "(":
                i += 1
                continue
            hondo, i = 1, i + 1
            while hondo:
                if s[i] == '"':
                    i = cadena(i)[2]
                    continue
                hondo += {"(": 1, ")": -1}.get(s[i], 0)
                i += 1
        raise Mal("unas comillas sin cerrar")
    while i < n:
        if s.startswith("//", i):
            i = s.find("\n", i) if "\n" in s[i:] else n
        elif s.startswith("/*", i):
            i = s.index("*/", i) + 2
        elif s.startswith("#/", i):      # una expresión regular: también dice palabras
            f = s.index("/#", i + 2)
            out.append((i, f + 2, "#/", s[i + 2:f], "/#"))
            i = f + 2
        elif s[i] == '"' or (s[i] == "#" and re.match(r'#+"', s[i:i + 9])):
            a, b, f = cadena(i)
            out.append((i, f, s[i:a], s[a:b], s[b:f]))
            i = f
        else:
            i += 1
    return out


def de_python(s, ayudas=False):
    """Lo mismo. Las explicaciones de cada función no cuentan, salvo que se pidan (las que se enseñan con --ayuda)."""
    filas, out, antes = [0], [], None
    for l in s.splitlines(True):
        filas.append(filas[-1] + len(l))
    for t in tokenize.generate_tokens(io.StringIO(s).readline):
        if t.type == tokenize.STRING and (ayudas or antes not in (None, tokenize.NEWLINE, tokenize.INDENT, tokenize.DEDENT)):
            m = re.match(r"([A-Za-z]*)('''|\"\"\"|'|\")", t.string)
            a, f = filas[t.start[0] - 1] + t.start[1], filas[t.end[0] - 1] + t.end[1]
            out.append((a, f, m.group(0), t.string[m.end():-len(m.group(2))], m.group(2)))
        if t.type not in (tokenize.NL, tokenize.COMMENT, tokenize.ENCODING):
            antes = t.type
    return out


def textos(ruta, s, ayudas=True):
    return de_swift(s) if ruta.endswith(".swift") else de_python(s, ayudas) if es_python(ruta, s) else []


def es_python(ruta, s):
    return ruta.endswith(".py") or s.startswith("#!/usr/bin/env python3")


# ---------------------------------------------------------------------------- el catálogo

def leer_catalogo():
    """{ruta: {texto: traducción, o None si se queda igual}}"""
    out = {}
    for f in sorted(glob.glob(os.path.join(AQUI, "textos", "*.txt"))):
        with open(f, encoding="utf-8") as h:
            lineas = h.read().split("\n")
        suyo, i = None, 0
        while i < len(lineas):
            l = lineas[i]
            i += 1
            if l.startswith("== "):
                suyo = out.setdefault(l[3:].strip(), {})
                continue
            if not l.strip() or l.startswith("#:"):
                continue
            donde = "%s:%d" % (os.path.basename(f), i)
            if suyo is None:
                raise Mal(donde + ": falta decir de qué fichero es (== ruta)")
            if l == "<<<":
                try:
                    corte, fin = lineas.index("===", i), lineas.index(">>>", i)
                except ValueError:
                    raise Mal(donde + ": a este <<< le falta su === o su >>>")
                es, otro, i = "\n".join(lineas[i:corte]), "\n".join(lineas[corte + 1:fin]), fin + 1
            else:
                if i >= len(lineas) or not lineas[i].startswith("\t"):
                    raise Mal(donde + ": falta la traducción, debajo y con un tabulador")
                es, otro, i = l, lineas[i][1:], i + 1
            if es in suyo and suyo[es] != (None if otro == "=" else otro):
                raise Mal("%s: «%s» está dos veces, y distinto" % (donde, es[:50]))
            suyo[es] = None if otro == "=" else otro
    return out


def huecos(t, swift=True):
    """Lo que no se traduce de un texto: lo que se rellena después. Sin lo que haya entre comillas dentro, que eso sí."""
    if t.startswith("^") or re.search(r"%-?[bBmYyHMAa]\b", t):       # una expresión regular o una fecha: ahí no se rellena nada
        return []
    dentro = []
    for a, b in ((r"\(", ")"), ("{", "}"))[0 if swift else 1:]:
        i = t.find(a)
        while i >= 0:
            j, hondo = i + len(a), 1
            while hondo and j < len(t):
                hondo += {b if b != ")" else ")": -1, "(" if b == ")" else "{": 1}.get(t[j], 0)
                j += 1
            if not re.fullmatch(r"\{\d*,?\d*\}", t[i:j]):        # «{2,}», de una expresión regular
                dentro.append(re.sub(r'"[^"]*"|\'[^\']*\'', '""', t[i:j].replace(".lowercased()", "")))
            i = t.find(a, j)
    return sorted(dentro) + re.findall(r"%[-+0-9.]*[sdrfg%]", t)


def huella(ruta):
    """La de lo que dice, sea de quien sea el repositorio."""
    with open(ruta, "rb") as f:
        t = re.sub(rb"[\w-]+(/ursa-os|\.github\.io)", rb"USUARIO\1", f.read())
    return hashlib.sha256(t).hexdigest()[:12]


def enteros():
    """{ruta: (fichero traducido, huella del original que se tradujo)}"""
    base = os.path.join(AQUI, "ficheros")
    try:
        with open(os.path.join(AQUI, "huellas.json"), encoding="utf-8") as f:
            de = json.load(f)
    except FileNotFoundError:
        de = {}
    return {os.path.relpath(os.path.join(d, x), base): (os.path.join(d, x), de.get(os.path.relpath(os.path.join(d, x), base), ""))
            for d, _, l in os.walk(base) for x in l if x != ".DS_Store"}


def nombres():
    try:
        with open(os.path.join(AQUI, "nombres.json"), encoding="utf-8") as f:
            d = json.load(f)
    except FileNotFoundError:
        d = {}
    return d.get("cambian", {}), tuple(d.get("no_van", ()))


def nueva_ruta(ruta, cambian):
    """Cómo se llama en la otra edición. El nombre nuevo es solo el del último trozo: se mira carpeta por carpeta."""
    trozos = ruta.split("/")
    return "/".join(cambian.get("/".join(trozos[:i + 1]), t) for i, t in enumerate(trozos))


def citas(cambian):
    """Lo que hay que cambiar allí donde se cite un fichero o una carpeta: la ruta entera y, si es un fichero, también su nombre suelto."""
    rutas = {a: nueva_ruta(a, cambian) for a in cambian}
    sueltos = {}
    for a in cambian:
        if "." in os.path.basename(a):
            sueltos.setdefault(os.path.basename(a), set()).add(cambian[a])
    rutas.update({a: next(iter(b)) for a, b in sueltos.items() if len(b) == 1})
    return [(re.compile(r"(?<![\w-])" + re.escape(a) + r"(?![\w-])"), rutas[a]) for a in sorted(rutas, key=len, reverse=True)]


# ---------------------------------------------------------------------------- traducir

def traducir(ruta, s, suyo):
    """El fichero, con sus textos cambiados. Avisa si alguno del catálogo ya no está."""
    pendientes, usados = {k: v for k, v in suyo.items() if v is not None}, set()
    if ruta.endswith(".swift") or es_python(ruta, s):
        for k in [k for k in pendientes if k.startswith("»")]:
            if k[1:] in s:
                usados.add(k)
                s = s.replace(k[1:], pendientes[k][1:])
        trozos, i = [], 0
        for a, f, abre, t, cierra in textos(ruta, s):
            nuevo = pendientes.get(t)
            if nuevo is None:
                continue
            usados.add(t)
            trozos += [s[i:a], abre, nuevo, cierra]
            i = f
        s = "".join(trozos) + s[i:]
    else:
        for k in sorted(pendientes, key=len, reverse=True):
            if k in s:
                usados.add(k)
                s = s.replace(k, pendientes[k])
    sobran = [k for k in pendientes if k not in usados]
    if sobran:
        raise Mal("%s: ya no está «%s»" % (ruta, sobran[0][:90]))
    return s


def ficheros():
    r = subprocess.run(["git", "ls-files", "-z"], cwd=URSA, capture_output=True)
    lista = [os.fsdecode(x) for x in r.stdout.split(b"\0") if x] if r.returncode == 0 else []
    if not lista:           # descargado sin git
        lista = [os.path.relpath(os.path.join(d, f), URSA) for d, _, l in os.walk(URSA) for f in l if "/." not in d and "hecha.noindex" not in d]
    return sorted(x for x in lista if os.path.isfile(os.path.join(URSA, x)))


def hacer(destino):
    marca = os.path.join(destino, ".edicion")
    if os.path.isdir(destino) and set(os.listdir(destino)) - {".git"} and not os.path.exists(marca):
        raise Mal("%s ya tiene cosas y no las he puesto yo. Dime otra carpeta" % destino)
    cat, todo, (cambian, no_van) = leer_catalogo(), enteros(), nombres()
    conocidos = ficheros()
    for r in list(cat) + list(todo):
        if r not in conocidos:
            raise Mal("%s está en el catálogo, pero no en UrsaOS" % r)
    for r in cambian:
        if not any(x == r or x.startswith(r + "/") for x in conocidos):
            raise Mal("%s cambia de nombre, pero no está en UrsaOS" % r)
    os.makedirs(destino, exist_ok=True)
    with open(marca, "w") as f:         # lo primero: si algo falla a medias, se puede volver a hacer encima
        f.write(IDIOMA + "\n")
    for x in os.listdir(destino):
        if x not in (".git", "app", ".edicion"):
            y = os.path.join(destino, x)
            shutil.rmtree(y) if os.path.isdir(y) and not os.path.islink(y) else os.remove(y)
    # Lo ya compilado se queda: solo se rehace si cambia algo
    for d, _, l in os.walk(os.path.join(destino, "app")):
        if "hecha.noindex" not in d:
            for f in l:
                os.remove(os.path.join(d, f))
    otros = citas(cambian)
    iguales = {huella(os.path.join(URSA, r)): todo[r] for r in todo}       # el ejemplo de ajustes es una copia del de las pruebas: vale la misma traducción
    n = 0
    for r in conocidos:
        if r.startswith(NO_VAN + no_van):
            continue
        de, a = os.path.join(URSA, r), os.path.join(destino, nueva_ruta(r, cambian))
        os.makedirs(os.path.dirname(a), exist_ok=True)
        if r not in cat and r not in todo and huella(de) in iguales:
            todo[r] = iguales[huella(de)]
        if r in todo:
            de = todo[r][0]
        with open(de, "rb") as f:
            crudo = f.read()
        try:
            s = crudo.decode("utf-8")
        except UnicodeDecodeError:
            s = None
        if s is not None:
            if r in cat and r not in todo:
                s = traducir(r, s, cat[r])
            for viejo, nuevo in otros:
                s = viejo.sub(nuevo, s)
            crudo = s.encode("utf-8")
        with open(a, "wb") as f:
            f.write(crudo)
        shutil.copymode(os.path.join(URSA, r), a)
        n += 1
    rotos = enlaces(destino)
    if rotos:
        raise Mal("enlaces rotos: " + " · ".join(rotos))
    return n


def enlaces(carpeta):
    """Los enlaces de los .md a ficheros que no están, o a un apartado que no existe."""
    lee = lambda p: re.sub(r"(?ms)^```.*?^```", "", open(p, encoding="utf-8").read())
    ancla = lambda t: re.sub(r"[^\w\- ]", "", re.sub(r"[`*]", "", t).strip().lower()).replace(" ", "-")
    mal = []
    for d, ds, fs in os.walk(carpeta):
        ds[:] = [x for x in ds if x not in (".git", "hecha.noindex")]
        for f in (x for x in fs if x.endswith(".md") and not os.path.islink(os.path.join(d, x))):
            for u in (x[0] or x[1] for x in re.findall(r"\]\(([^)\s]+)|(?:src|href)=\"([^\"]+)\"", lee(os.path.join(d, f)))):
                if re.match(r"https?:|mailto:", u) or "/issues/" in u:
                    continue
                u, _, a = u.partition("#")
                de = os.path.join(d, u) if u else os.path.join(d, f)
                if not os.path.exists(de) or a and de.endswith(".md") and a not in [ancla(t) for t in re.findall(r"(?m)^#+ (.+)$", lee(de))]:
                    mal.append("%s → %s%s" % (os.path.relpath(os.path.join(d, f), carpeta), u, "#" + a if a else ""))
    return mal


# ---------------------------------------------------------------------------- lo que falta

CODIGO = re.compile(r"""^(?:[\w./*-]+\.(?:py|json|md|sh|js|swift|txt|png|jpg|log|html|plist|command|m4a|app|webp|icns)|URSA_\w+|[A-Z]+|--?[\w-]+|https?://\S+|
    x-apple\S+|com\.apple\S+|[a-z0-9]+(?:\.[a-z0-9]+)+|[\w-]+/[\w./{}%-]+|[yMdHhmsEL'\s:/.-]+)$""", re.X)


def parece_texto(t):
    """¿Lo va a leer alguien? Con palabras y, además, espacios, tildes o mayúscula. Se le escapan las sueltas en minúscula: esas las caza la prueba que lee cada pantalla."""
    sin = re.sub(r"\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)|\{[^{}]*\}|%[-0-9.]*[sdrfg]", " ", t).strip()
    dentro = " ".join(re.findall(r'"([^"]*)"', t))
    if CODIGO.match(sin):
        sin = ""
    return bool(re.search(r"[^\W\d_]{2}", sin) and re.search(r"[áéíóúñ¿¡ÁÉÍÓÚÑ]|\S\s+\S|^\W*[A-ZÁÉÍÓÚÑ]", sin) or re.search(r"[^\W\d_]{2,}.*[ áéíóúñ]|[áéíóúñ]", dentro))


def faltan(solo=()):
    """[(ruta, línea, texto)] y [(ruta, por qué)]"""
    cat, todo, (cambian, no_van) = leer_catalogo(), enteros(), nombres()
    out, mal = [], []
    for r in ficheros():
        if r.startswith(NO_VAN + no_van) or r.startswith("app/fuentes/pruebas/") or (solo and r not in solo) or not r.endswith((".swift", ".py")) and r != "ursa":
            continue
        if r in todo:
            continue
        with open(os.path.join(URSA, r), encoding="utf-8") as f:
            s = f.read()
        suyo, vistos = cat.get(r, {}), set()
        en_trozos = [(m.start(), m.end()) for k in suyo if k.startswith("»") for m in re.finditer(re.escape(k[1:]), s)]
        for a, _, abre, t, _ in textos(r, s, ayudas=False):
            if r.endswith(".py") and "r" not in abre.lower() and re.search(r"(?<!\\)(?:\\\\)*\\[^nrt'\"\\\n]", suyo.get(t) or "") and not re.search(r"\\[^nrt'\"\\\n]", t):
                mal.append((r, "con una \\ suelta, y no es r\"…\": «%s»" % suyo[t][:80]))
            if t not in suyo and t not in vistos and parece_texto(t) and not any(x <= a < y for x, y in en_trozos):
                vistos.add(t)
                out.append((r, s.count("\n", 0, a) + 1, t))
    for r, (de, h) in todo.items():
        if (not solo or r in solo) and os.path.exists(os.path.join(URSA, r)) and huella(os.path.join(URSA, r)) != h:
            mal.append((r, "el original ha cambiado desde que se tradujo" if h else "falta apuntar su huella: --huellas"))
    for r, suyo in cat.items():
        for es, otro in suyo.items():
            if otro is not None and r.endswith((".swift", ".py")) and not es.startswith("»") and huecos(es, r.endswith(".swift")) != huecos(otro, r.endswith(".swift")):
                mal.append((r, "no lleva los mismos huecos: «%s» → «%s»" % (es[:70], otro[:70])))
    return out, mal


def main(a):
    try:
        if a and a[0] == "--faltan":
            l, mal = faltan(a[1:])
            for r, n, t in l:
                print("%s:%d  %s" % (r, n, t.replace("\n", "⏎")))
            for r, que in mal:
                print("✗ %s: %s" % (r, que))
            print("%d sin traducir, %d por revisar" % (len(l), len(mal)))
            return 1 if l or mal else 0
        if a == ["--huellas"]:
            d = {r: huella(os.path.join(URSA, r)) for r in sorted(enteros()) if os.path.exists(os.path.join(URSA, r))}
            with open(os.path.join(AQUI, "huellas.json"), "w", encoding="utf-8") as f:
                json.dump(d, f, indent=1)
                f.write("\n")
            return 0
        if len(a) == 1 and not a[0].startswith("-"):
            print("✓ %d ficheros, en %s" % (hacer(os.path.abspath(a[0])), a[0]))
            return 0
    except Mal as e:
        print("✗ %s" % e)
        return 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
