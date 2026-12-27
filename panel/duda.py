# -*- coding: utf-8 -*-
"""
duda.py — en qué apunte está algo, preguntado con tus palabras (26 dic 2026). Solo busca: ni contesta ni gasta nada.

Los apuntes se parten por sus títulos y cada trozo vale por las palabras que comparte con la pregunta: las raras más que las de siempre, y las
del título más que las de dentro. Encima va el que trata justo de eso: por su título o porque lo define. Media carrera está en inglés, así que
«autovalor» encuentra también «eigenvalue»: las parejas salen del vocabulario.md de cada asignatura. La app puede añadir palabras suyas (`mas`),
que valen la mitad.
"""
import array
import collections
import functools
import itertools
import math
import os
import re
import threading

import buscador
import config
import estudios
import hojas
import nucleo

TITULO = re.compile(r"^(#{1,5})\s+(.+?)\s*$")
PALABRA = re.compile(r"\b[a-z]\([a-z]\)|[a-zñ0-9]+")              # «o(h)» es una palabra
GRIEGAS = str.maketrans(dict({"λ": " lambda ", "σ": " sigma ", "π": " pi ", "ε": " epsilon ", "δ": " delta ", "θ": " theta ", "∫": " integral ", "∑": " suma ", "√": " raiz "},
                             **dict(zip("₀₁₂₃₄₅₆₇₈₉ₐₑₒₓₕₖₗₘₙₚₛₜᵢⱼᵣ", "0123456789aeoxhklmnpstijr"))))
VACIAS = set("""
a al algo algun alguna alguno ante antes apuntes are aqui as asi at aun aunque be bien but by cada can como con cosa cosas cual cuales cualquier cuando cuanto cuantos
cuenta da dan dar de del dice dijo do does doy donde dos duda el ella ellos en entiendo entonces era es esa ese eso esta estaba estan este esto estos explica explicar
explicame fue ha hace hacen hacer hacia hago han has hay he how into it la las le les lo los mas me mi mis mucho muy nada ni no nos nunca of on otra otro para pasa pasan paso pasos
pero poco pone ponen poner pones pongo por porque profe profesor puede pueden puedo pues que quiere quiero quien recuerdo sabe saber sabes saco sacar sale salen se sea ser si sido siempre sin sirve sobre solo
son soy su sus tal tambien tan te tema temas tenemos tener tengo that the their then there these they this tiene tienen to toda todas todo todos tu tus un una uno unos
usa usar va vale van ver vez viene voy was what when where which who why y ya yo you your
aclarar acuerdo ahora ahi alli aqui bueno claro cuales dicho dicha digo dije entendi entendido entendia entender entiende eso esos esq esque etc gracias hecho hola idea ja jaja
jajaja lia liando liar lio llama llaman nose osea oye parece plantea plantean plantear porfa pregunta quedo recordar recuerda recuerdame sabia solo sirven tonta tonto unico
""".split())
# Lo que pide saber, y cómo se titula el apartado que lo cuenta: si pregunta «cuándo…» y uno se llama «Cuándo…» o «Las hipótesis», es ese
PIDE = [(re.compile(a), re.compile(b)) for a, b in (
    (r"\bcuando\b", r"\bcuando|condicion|hipotesis|criterio"), (r"\bpor ?que\b", r"\bpor que|demostra|de donde sale|intuicion"), (r"\bpara que\b", r"\bpara que|usos"),
    (r"\bcomo\b", r"\bcomo|metodo|receta|algoritmo|pasos|estrategia"), (r"\bdiferencia|distingu|identificar", r"diferencia|frente a|contra| vs|≠| y no "),
    (r"\bque (es|son|era|significa)\b|esto que|^[^ ]+( [^ ]+)?$", r"\bque (es|son)|definicion|definition"), (r"\bcuant[oa]s?\b", r"\bcuant[oa]"))]
# Títulos que solos no dicen de qué va: es lo de su apartado de arriba
GENERICAS = "definicion definition ejemplo ejemplos example concepto problema teorema theorem regla rule ley law receta pasos general propiedades basico"
# Apartados que casan con todo porque lo nombran todo, o que no explican nada
FLOJOS = re.compile(r"^(erratas|vocabulario|lo que te sirve|material|preguntas? (que )?(quedan|pendientes)|dudas|d[óo]nde sigue|lo que (viene|vino|queda)|¿lo tienes)", re.I)
RESUMEN = re.compile(r"^(resumen|para (el examen|practicar)|lo que hay que saber|puntos clave|tus fallos)", re.I)
EJERCICIO = re.compile(r"✍|✏|\b\d+\.\d+ ?\(\w{1,3}\)|^[^\w¿¡]*([\d.]+\s+)?[^\w¿¡]*((el|los|un|la|tres|dos) )?((exercises?|ejercicios?|problems?|guided|ejemplos?|correcci[óo]n)\b|\d+\.\d+[:,])", re.I)
CON_EJERCICIO = re.compile(r"\b(ejercicio|ejemplo|problema?|exercise|example|hoja)\b|\b\d+\.\d+\b")
EXPLICA = re.compile(r"^\W*(lo (que|de)|si|no|ni|algo|así|quiero|donde|cu[áa]nt[ao]s?)\b", re.I)      # en el vocabulario, eso no es otro nombre
COSTO = re.compile(r"^> .*Esto te costó(?:.*\n?)(?:^>.*\n?)*", re.M)      # lo que ya se le atragantó una vez es lo que vuelve a preguntar
# «Una **linear combination** (combinación lineal) es…», «**Clustering**: …», «Un `subspace` de V es…»: aquí se dice qué es
DEFINE = re.compile(r"(?:\*{2,3}|(?<!\*)\*|`)_?([^*`\n|]{3,48}?)_?(?:\*{1,3}|`)\*{0,2}(?:\s*\(([^)\n]{3,60})\))?(?:\s+(?:de|en|of)\s+\S+)?\s*(?::\s|=|→|—\s|(?:es|son|is|are|significa|means|si)\s)")
# `donde`: cada palabra, en qué trozos sale y cuántas veces, seguido: [trozo, veces, trozo, veces…]. Del revés ocupa cinco veces menos
_indice = {"de": None, "trozos": [], "donde": {}, "parejas": {}}
TITULO_SUYO, DE_ARRIBA, VECES = 1 << 15, 1 << 14, (1 << 14) - 1      # y, en los bits de más, si está en su título o en el de arriba
_cerrojo = threading.Lock()


@functools.lru_cache(maxsize=30000)
def raiz(p):
    """Lo que tienen en común «matrices» y «matrix», «función» y «function», «teoremas» y «theorem»: media carrera se dice en los dos idiomas."""
    for a, b in (("tion", "cion"), ("ph", "f"), ("th", "t"), ("ct", "t"), ("y", "i"), ("j", "i")):
        p = p.replace(a, b)
    una = p.endswith("ss")                                       # «class» no es el plural de nada
    p = re.sub(r"([a-z])\1", r"\1", p)
    if len(p) > 4 and p.endswith("ces"):
        p = p[:-3] + "z"
    elif len(p) > 4 and p.endswith("ix"):
        p = p[:-1] + "z"
    elif len(p) > 4 and p.endswith("es") and p[-3] not in "aeiou":
        p = p[:-2]
    elif len(p) > 3 and p.endswith("s") and not una:
        p = p[:-1]
    if len(p) > 3 and p[-1] in "aeio":
        p = p[:-1]
    return re.sub("d$", "t", p[:6])                              # «privado» y «private»


def _palabras(s):
    return PALABRA.findall(nucleo.normal((s or "").replace("⁻¹", " inversa ").translate(GRIEGAS)))


def raices(s):
    return [raiz(p) for p in _palabras(s) if len(p) > 1 and p not in VACIAS]


GENERICAS = frozenset(raices(GENERICAS))


def senas(s):
    """Todo por lo que se reconoce un texto: sus raíces, sus palabras enteras («=») y las que van seguidas, sin las que no dicen nada en medio:
    «integrar por partes» e «integration by parts» son las dos «integr_part»."""
    ps = [p for p in _palabras(s) if p not in VACIAS]
    rs = [raiz(p) for p in ps]
    return [r for r, p in zip(rs, ps) if len(p) > 1] + ["=" + p for p in ps if len(p) > 1] + ["%s_%s" % x for x in zip(rs, rs[1:])]


def _ficheros():
    """Los apuntes de todos los cursos: lo que hay en cada carpeta «apuntes». Ni las copias viejas, ni lo privado."""
    out = []
    for r, carpetas, ficheros in os.walk(config.en("estudios")):
        base = os.path.relpath(r, nucleo.DEV)
        carpetas[:] = sorted(c for c in carpetas if buscador.se_mira(base, c))
        if os.path.basename(r) == "apuntes":
            out += [os.path.join(r, f) for f in sorted(ficheros) if f.endswith(".md") and f not in hojas.NO_SON_TEMAS]
    return out


def partir(texto):
    """[(nivel, título, línea, los títulos de los que cuelga, [líneas de dentro], [esos títulos y el suyo, tal cual])]. Lo que va entre ``` no parte."""
    out, codigo, cuelga = [], False, []
    for n, l in enumerate((texto or "").splitlines(), 1):
        if l.lstrip().startswith("```"):
            codigo = not codigo
        m = None if codigo else TITULO.match(l)
        if m:
            nivel, t = len(m.group(1)), hojas._nombre(m.group(2))
            cuelga = [x for x in cuelga if x[0] < nivel]
            crudo = m.group(2)
            out.append((nivel, t, n, [x[1] for x in cuelga], [], [x[2] for x in cuelga] + [crudo]))
            cuelga.append((nivel, t, crudo))
        elif out:
            out[-1][4].append(l)
    return out


def trata_de(titulo, cuelga=()):
    """De qué va un apartado, según su título: {raíces: cuánto}. «Row Echelon Form (REF)» es «row echelon form» y es «ref»; en «Unicidad: la RREF sí,
    la REF no», cada parte dice algo menos. «La definición» o «Qué son» van de lo que diga el de arriba, y los demás, en parte también."""
    s, out = re.sub(r"\b(de|en) clase\b", "", _titulo(titulo)[0]), {}
    entero = re.sub(r"\([^)]*\)", " ", s)
    for vale, maneras in ((PARTE, re.split(r"[:;,/]|\s[—–·→]\s", entero)), (1, [entero] + re.findall(r"\(([^)]*)\)", s))):
        for x in maneras:
            n = frozenset(raices(x)) - GENERICAS
            if n:
                out[n] = vale
    arriba = trata_de(cuelga[-1], cuelga[:-1]) if cuelga else {}
    return {**{n: v * ARRIBA for n, v in arriba.items()}, **out} if out else arriba


def definidas(md):
    """Lo que un apartado define: las raíces de cada nombre, en el idioma en que esté."""
    return {n: DICE for n in (frozenset(raices(x)) for m in DEFINE.finditer(md) for x in m.groups() if x) if n}


def _parejas():
    """{raíces de un lado: [raíces del otro, …]}: «eigenvalue» → «autovalor», «valor propio». Lo que tiene mil traducciones no ayuda."""
    out = collections.defaultdict(set)
    for asig in nucleo.ASIGNATURAS:
        for p in estudios.vocabulario(asig):
            en, es = ([frozenset(raices(x)) for x in re.split(r"[,;/()·:]|\bo\b|\bor\b", p[k]) if len(x.split()) < 6 and not EXPLICA.match(x)] for k in ("en", "es"))
            for a in en:
                for b in es:
                    if a and b and a != b and len(a) < 4 and len(b) < 4:
                        out[a].add(b)
                        out[b].add(a)
    return {a: bs for a, bs in out.items() if len(bs) < 7}


def _al_dia():
    rutas = _ficheros()
    voz = [os.path.join(nucleo.CUATRI, a, "apuntes", "vocabulario.md") for a in nucleo.ASIGNATURAS]
    de = tuple((r, os.path.getmtime(r)) for r in rutas + voz if os.path.exists(r))
    if de == _indice["de"]:
        return
    trozos, donde = [], collections.defaultdict(lambda: array.array("I"))
    for r in rutas:
        rel = os.path.relpath(r, nucleo.DEV)
        partes = partir(nucleo.leer(r))
        for (nivel, titulo, linea, cuelga, dentro, crudos), otra in itertools.zip_longest(partes, partes[1:]):
            md = "\n".join(dentro)
            propias, suyas, arriba = senas(md), senas(titulo), senas(" · ".join(cuelga))
            if sum(1 for x in propias if x[0] != "=" and "_" not in x) < (10 if otra and otra[0] > nivel else 1):
                continue                                         # un título con solo la fecha debajo no lleva a nada: ya lo llevan los que cuelgan de él
            tf = collections.Counter(propias + suyas * 2 + arriba + senas(" ".join(COSTO.findall(md))))
            for x, n in tf.items():
                donde[x].extend((len(trozos), min(n, VECES) | (TITULO_SUYO if x in suyas else DE_ARRIBA if x in arriba else 0)))
            vale = 0.5 if nivel == 1 or FLOJOS.match(titulo) else 0.85 if RESUMEN.match(titulo) else 1
            trozos.append({"ruta": rel, "linea": linea, "titulo": titulo, "cuelga": cuelga, "md": md, "largo": sum(tf.values()), "vale": vale * (1.15 if "🔑" in crudos[-1] else 1),
                           "ejercicio": any(map(EJERCICIO.search, crudos)), "trata": trata_de(titulo, cuelga), "define": definidas(md)})
    medio = sum(t["largo"] for t in trozos) / max(1, len(trozos))
    for t in trozos:
        t["k"] = 1.2 * (0.4 + 0.6 * t["largo"] / medio)          # en un apartado largo, que salga una vez dice menos
    _indice.update(de=de, trozos=trozos, donde=dict(donde), parejas=_parejas())


def _pesa(r):
    """Lo que dice una palabra: mucho si sale en pocos sitios."""
    n, d = len(_indice["trozos"]), len(_indice["donde"].get(r, ())) // 2
    return math.log(1 + (n - d + 0.5) / (d + 0.5))


def _uno(r):
    """{trozo: puntos} de una palabra sola."""
    l, p, trozos = _indice["donde"].get(r, ()), _pesa(r), _indice["trozos"]
    out = {}
    for t, v in zip(l[::2], l[1::2]):
        n = v & VECES
        out[t] = p * n * 2.2 / (n + trozos[t]["k"]) * (1.7 if v & TITULO_SUYO else 1.3 if v & DE_ARRIBA else 1)
    return out


def _ideas(suyas):
    """{palabra: [(cuánto vale, {raíces con las que también se dice})]}: con la suya o con la de su traducción."""
    ideas = {r: [(1.0, frozenset([r]))] for r in suyas}
    for n in (1, 2, 3):
        for a in map(frozenset, itertools.combinations(suyas[:12], n)):
            for b in _indice["parejas"].get(a, ()):
                for r in a:
                    ideas[r].append((0.9, b))
    return ideas


def _que_trate(ideas, cuentan, total):
    """La cuenta de cuánto de lo que nombra un apartado es lo que se pregunta, de 0 a 1: 1 es que nombre todo eso y nada más."""
    dichas = {}
    for r, maneras in ideas.items():
        for x in {x for _, b in maneras for x in b}:
            dichas[x] = max(dichas.get(x, 0), cuentan[r])

    def cuenta(nombres):
        mejor = 0
        for n, vale in nombres.items():
            si = [x for x in n if x in dichas]
            if si:
                a, b = len(si) / len(n), min(1, sum(dichas[x] for x in si) / total)
                mejor = max(mejor, vale * (2 * a * b / (a + b)) ** 2)
        return mejor
    return cuenta


def _en_cual(q):
    """(la pregunta, la asignatura): en «qué es una base en álgebra», lo segundo dice dónde mirar, no qué buscar."""
    n = nucleo.normal(q)
    for carpeta, claves in nucleo.CLAVES_ASIG:
        for k in sorted(claves, key=len, reverse=True):
            m = re.search(r"\b(en|de|del) %s\b|^%s:" % (re.escape(k), re.escape(k)), n)
            resto = m and n[:m.start()] + " " + n[m.end():]
            if m and raices(resto):
                return resto, carpeta
    return q, ""


def _puntua(q, mas="", asig=""):
    """[(puntos, qué parte de la pregunta sale, trozo)], el que mejor casa primero. `asig`: desde dónde pregunta; lo de esa va por delante."""
    q, dicha = _en_cual(q)
    asig = dicha or asig
    suyas = list(dict.fromkeys(raices(q)))
    if not suyas:
        return []
    ideas, donde, trozos = _ideas(suyas), _indice["donde"], _indice["trozos"]
    puntos, tiene = collections.Counter(), collections.Counter()
    cuentan = {r: _pesa(r) for r in ideas}
    for r, maneras in ideas.items():                             # cada idea cuenta una vez, por la manera de decirla que mejor case
        mejor = {}
        for w, b in maneras:
            suma = collections.Counter()
            for x in b:
                suma.update(_uno(x))
            for t, p in suma.items():
                mejor[t] = max(mejor.get(t, 0), w * p / len(b))
        for t, p in mejor.items():
            puntos[t] += p
            tiene[t] += cuentan[r]
    for x in senas(q):
        if "_" in x or x.startswith("="):
            for t, p in _uno(x).items():
                puntos[t] += (JUNTAS if "_" in x else 0.8) * p
    ayuda = collections.Counter()
    for r in dict.fromkeys(raices(mas)):
        for t, p in _uno(r).items() if r not in ideas else ():
            puntos[t] += 0.5 * p
            ayuda[t] += 1
    # Para ordenar, una que no sale en ningún apunte no puede contar en contra de todos. Para decir si está o no, sí
    total = sum(w for r, w in cuentan.items() if any(x in donde for _, b in ideas[r] for x in b)) or 1
    entera = sum(cuentan.values())
    de_paso, res, frase = nucleo.asignatura_de(q) or "", [], nucleo.normal(q).strip(" ¿?¡!.")
    pide, ejercicio = [b for a, b in PIDE if a.search(frase)], CON_EJERCICIO.search(frase)
    de_eso = _que_trate(ideas, cuentan, total)
    for i, p in puntos.items():
        t = trozos[i]
        if not tiene[i] and ayuda[i] < 2:                        # de lo suyo, nada, y de lo que pone la IA, una palabra suelta: casualidad
            continue
        p *= (0.2 + 0.8 * tiene[i] / total) * t["vale"]
        p *= (3 if asig and "/%s/" % asig in t["ruta"] else 1) * (1.5 if de_paso and "/%s/" % de_paso in t["ruta"] else 1)
        p *= 1 + K * max(de_eso(t["trata"]), de_eso(t["define"]))
        p *= 1.25 if any(b.search(nucleo.normal(t["titulo"])) for b in pide) else 1
        p *= 0.7 if t["ejercicio"] and not ejercicio else 1
        res.append((p, tiene[i] / entera, t))
    res.sort(key=lambda x: -x[0])
    return res


# «(slides, págs. 4–6 · 15:37–21:35)»: de dónde salió. Sirve dentro del apunte, no en una lista
DE_DONDE = re.compile(r"\s*[·—–-]?\s*\(([^()]*(?:\d{1,2}:\d{2}|\b(?:slides?|p[áa]gs?|pp?|min|fotos?|parte|part|audio|cuaderno|pdf|ref\.? ?\d+|resuelto|hoja)\b)[^()]*)\)", re.I)
# Cuánto suma que un apartado trate justo de lo que se pregunta (K), y qué parte vale según por dónde se sepa: por un trozo de su título, por el del
# apartado de arriba, o porque lo define. JUNTAS: las palabras que van seguidas en los dos sitios. Medido con 113 dudas de verdad (26 dic): al mover
# cualquiera de los cinco una cuarta parte, apenas cambia; lo que importa es que estén
K, PARTE, ARRIBA, DICE, JUNTAS = 2, 0.6, 0.4, 0.7, 0.7
MINIMO = 0.55                    # con menos de la pregunta que esto, no es que esté: es lo más parecido


def _titulo(t):
    """(el nombre a secas, de dónde salió)."""
    de = DE_DONDE.findall(t)
    limpio = re.sub(r"\s+", " ", DE_DONDE.sub("", t)).strip(" ·—–:")
    return (limpio or t), " · ".join(de)


def _de(t):
    """Dónde vive un trozo: la asignatura y el tema."""
    partes = t["ruta"].split(os.sep)
    asig = partes[-3] if len(partes) > 2 else ""
    num, tema = hojas._tema(partes[-1], (t["cuelga"] or [t["titulo"]])[0])
    return {"asig": asig, "nombre": nucleo.ASIGNATURAS.get(asig) or asig.replace("-", " ").capitalize(), "num": num, "tema": tema}


def _textos(bs):
    """Lo que se puede leer de un trozo, frase a frase: [(texto, cuánto vale)]. Lo tapado no sale: es una solución."""
    for b in bs:
        if b["t"] == "tabla":
            yield from ((" · ".join(c for c in f if c), 1) for f in b["filas"])
        elif b["t"] == "codigo":
            yield from ((l.strip(), 0.4) for l in b["x"].splitlines() if l.strip())
        elif b["t"] != "tapado" and "🪑" not in b["x"]:         # lo de aquel día en clase no es del tema
            yield from ((x, 0.3 if "$$" in x or "\\" in x else 1) for x in re.split(r"(?<=[.?!:])\s+(?=[^\w]*[A-ZÁÉÍÓÚÑ¿¡])", b["x"]))


def _frase(t, busca):
    """La frase de dentro que mejor casa, para reconocerlo sin abrirlo. Si solo lo dice una fórmula, la primera que se lea."""
    mejor, puntos = "", 0
    for x, vale in _textos(hojas.bloques(t["md"])):
        s = set(senas(x))
        p = vale * sum(_pesa(r) for r in busca if r in s) or (0.01 if vale == 1 and len(x) > 30 and x[0] != "(" else 0)
        if p > puntos:
            mejor, puntos = x, p
    x = nucleo.sin_markdown(mejor)
    return x if len(x) <= 170 else x[:168].rsplit(" ", 1)[0].rstrip(" ,;:·") + "…"


def _busca(q, mas=""):
    """Todo lo que delata que una línea habla de eso: sus palabras y las de sus traducciones."""
    ideas = _ideas(list(dict.fromkeys(raices(q))))
    return set(senas(q)) | set(raices(mas)) | {x for l in ideas.values() for _, b in l for x in b}


def _a_solas(fn):
    """De una en una: mientras el índice se rehace, que nadie lea medio."""
    @functools.wraps(fn)
    def f(*a, **k):
        with _cerrojo:
            _al_dia()
            return fn(*a, **k)
    return f


@_a_solas
def buscar(q, mas="", asig="", cuantos=6):
    """{lista: [{titulo, trozo, ruta, linea, asig, nombre, num, tema, costo}], cerca}. `cerca`: no sale tal cual, es lo más parecido. `costo`: ahí ya
    se atascó una vez, y está escrito lo que funcionó."""
    res = _puntua(q, mas, asig)
    if not res:
        return {"lista": [], "cerca": False}
    if any(e >= MINIMO for _, e, _ in res[:cuantos]):
        res, cerca = [x for x in res[:cuantos * 2] if x[1] >= MINIMO], False
    else:
        cerca = True
    busca, lista, de = _busca(q, mas), [], collections.Counter()
    for puntos, _, t in res:
        # Lo que no llega a un tercio del primero ya no viene a cuento; y de un mismo tema, tres como mucho
        if puntos < res[0][0] / 3 or de[t["ruta"]] >= 3:
            continue
        de[t["ruta"]] += 1
        titulo, _ = _titulo(t["titulo"])
        lista.append(dict(_de(t), titulo=titulo, trozo=_frase(t, busca), ruta=t["ruta"], linea=t["linea"], costo=bool(COSTO.search(t["md"]))))
        if len(lista) >= cuantos:
            break
    return {"lista": lista, "cerca": cerca}


@_a_solas
def apunte(ruta, linea, q=""):
    """Un apartado para leerlo en la app: sus trozos, cuál contesta (`aqui`) y los de al lado. Solo de los que salen en la búsqueda."""
    suyos = [t for t in _indice["trozos"] if t["ruta"] == ruta]
    if not suyos:
        return {"error": "ese apunte no está"}
    i = max((i for i, t in enumerate(suyos) if t["linea"] <= int(linea or 1)), default=0)
    t = suyos[i]
    bs, busca = hojas.bloques(t["md"]), _busca(q)
    titulo, nota = _titulo(t["titulo"])

    def casa(b):
        s = set(senas(" ".join(x for x, _ in _textos([b]))))
        return sum(_pesa(r) for r in busca if r in s)
    puntos = [casa(b) for b in bs]
    al_lado = lambda j: {"linea": suyos[j]["linea"], "titulo": _titulo(suyos[j]["titulo"])[0]} if 0 <= j < len(suyos) else None
    return dict(_de(t), titulo=titulo, nota=nota, cuelga=[_titulo(c)[0] for c in t["cuelga"][1:]], ruta=ruta, linea=t["linea"], bloques=bs,
                aqui=puntos.index(max(puntos)) if len(bs) > 1 and max(puntos) > 0 else None, antes=al_lado(i - 1), despues=al_lado(i + 1))
