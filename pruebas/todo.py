# -*- coding: utf-8 -*-
"""
todo.py — todas las pruebas con una orden, a la vez y sin tocar nada de este Mac (25 dic 2026).

  python3 pruebas/todo.py                → todas (unos dos minutos)
  python3 pruebas/todo.py rapidas        → sin ventanas: para ir pasándolas mientras se escribe código
  python3 pruebas/todo.py menus cierre   → solo las que lleven eso en el nombre
  python3 pruebas/todo.py --lista        → cuáles hay
  … --fotos CARPETA                      → además, una foto de cada pantalla por la que pasan

Cada una va en su proceso, con su tope de tiempo. Las de la app trabajan en una copia con otro nombre por dentro y con el Mac de Ada
(demo.py): ni leen tus datos ni abren ventanas a la vista. Si algo falla, sale qué era y la orden para repetirlo solo.

Para añadir una: las de Python se encuentran solas (`test_*.py`); las de la app, una línea en RATON.
"""
import concurrent.futures
import contextlib
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
sys.path.insert(0, AQUI)
import demo  # noqa: E402

APP = os.path.join(RAIZ, "app", "hecha.noindex", "UrsaOS.app")
# Las que pulsan con el ratón en una ventana que no se ve: nombre, opciones y si hace falta el panel de Ada delante
RATON = [
    ("menus-bosque-ciudad", ["--pruebas-clics", "--con-lado", "--mundos", "Bosque,Ciudad"], False),
    ("menus-papel-salidas", ["--pruebas-clics", "--con-lado", "--mundos", "Papel,Salidas"], False),
    ("menus-periodico-consola", ["--pruebas-clics", "--con-lado", "--mundos", "Periódico,Consola"], False),
    ("mundos-bosque-ciudad", ["--pruebas-clics", "--con-estilos", "--mundos", "Bosque,Ciudad"], False),
    ("mundos-papel-salidas", ["--pruebas-clics", "--con-estilos", "--mundos", "Papel,Salidas"], False),
    ("mundos-periodico-consola", ["--pruebas-clics", "--con-estilos", "--mundos", "Periódico,Consola"], False),
    ("menus-carrete", ["--pruebas-clics", "--con-lado", "--mundos", "Carrete"], False),
    ("mundos-carrete", ["--pruebas-clics", "--con-estilos", "--mundos", "Carrete"], False),
    ("modo-mesa-1", ["--pruebas-clics", "--con-mesa", "--mundos", "Bosque,Ciudad,Carrete,Papel"], False),
    ("modo-mesa-2", ["--pruebas-clics", "--con-mesa", "--mundos", "Consola,Salidas,Periódico"], False),
    ("cada-parte", ["--pruebas-clics"], False),
    ("lo-nuevo", ["--pruebas-clics", "--con-nuevo"], False),
    ("gasto", ["--pruebas-clics", "--con-gasto"], False),
    ("estirar", ["--pruebas-clics", "--con-anchos"], False),
    ("rincon", ["--pruebas-rincon"], False),
    ("sala", ["--pruebas-sala"], False),
    ("sala-clics", ["--pruebas-clics", "--con-sala"], False),
    ("semana", ["--pruebas-clics", "--con-panel"], True),
    ("parte-y-discreto", ["--pruebas-clics", "--con-semana"], True),
    ("chat", ["--pruebas-clics", "--con-chat"], True),
    ("hojas", ["--pruebas-clics", "--con-hojas"], True),
    ("grupo-de-clase", ["--pruebas-clics", "--con-grupo"], True),
    ("dudas-en-la-app", ["--pruebas-clics", "--con-dudas"], True),
    ("cierre", ["--pruebas-clics", "--con-cierre"], True),
    ("cielo", ["--pruebas-clics", "--con-cielo"], True),
    ("de-punta-a-punta", ["--pruebas-clics", "--con-ada"], True),
    ("cartero", ["--pruebas-cartero"], True),
    ("cartero-al-abrir", ["--pruebas-cartero"], "luego"),
    ("cartero-sin-panel", ["--pruebas-cartero", "--sin-panel"], False),
]
TOPE = 110


def corre(orden, tope=TOPE, **k):
    """(cómo acabó, lo que dijo). None si no terminó a tiempo."""
    p = subprocess.Popen(orden, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, start_new_session=True, **k)
    try:
        sale = p.communicate(timeout=tope)[0]
        return p.returncode, sale.decode("utf-8", "replace")
    except subprocess.TimeoutExpired:
        with contextlib.suppress(OSError):
            os.killpg(p.pid, 9)      # ella y lo que haya lanzado
        return None, p.communicate()[0].decode("utf-8", "replace")


def de_python(ruta):
    return lambda fotos: corre([sys.executable, ruta])


def con_raton(nombre, opciones, con_panel):
    def f(fotos):
        with demo.mac_de_ada("local.ursaos.prueba-" + nombre, con_panel) as (carpeta, programa, puerto):
            mas = {"URSA_CARTERO": os.path.join(carpeta, "cartero")}
            os.makedirs(mas["URSA_CARTERO"], exist_ok=True)
            if fotos:
                mas["URSA_CLICS_FOTOS"] = os.path.join(fotos, nombre)
                os.makedirs(mas["URSA_CLICS_FOTOS"], exist_ok=True)
            return corre([programa] + opciones, env=demo.para_la_app(carpeta, puerto, **mas))
    return f


def motor(fotos):
    d = tempfile.mkdtemp(prefix="ursaos-motor-")
    try:
        open(os.path.join(d, demo.SENAL), "w").close()
        demo.la_app(d, "local.ursaos.prueba-motor")
        return corre(["/bin/zsh", os.path.join(AQUI, "motor-de-la-app.sh"), os.path.join(d, demo.COPIA)])
    finally:
        demo.recoge("local.ursaos.prueba-motor")
        shutil.rmtree(d, ignore_errors=True)


def iphone(fotos):
    """Que el código que va en el iPhone compile para el iPhone. Hace falta Xcode entero."""
    if subprocess.run(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], capture_output=True).returncode:
        return 0, "sin Xcode entero no se puede: se salta"
    orden = 'unset SDKROOT CPATH LIBRARY_PATH; cd app; . ./iphone/fuentes.sh; swiftc -typecheck -swift-version 5 -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios26.0-simulator $delmovil'
    c, sale = corre(["/bin/zsh", "-c", orden], cwd=RAIZ)
    return (1 if "error:" in sale else c), sale


def cuales():
    l = [(os.path.basename(r)[5:-3], "python", de_python(r)) for r in sorted(glob.glob(os.path.join(AQUI, "test_*.py")))]
    if sys.platform == "darwin":
        l += [("app", "app", lambda fotos: corre([os.path.join(APP, "Contents", "MacOS", "UrsaOS"), "--pruebas"])), ("iphone-compila", "app", iphone), ("motor-en-la-app", "app", motor)]
        l += [(n, "raton", con_raton(n, o, p)) for n, o, p in RATON]
    return l


def al_dia():
    """La app de este código, hecha hace un momento o ahora."""
    huella = subprocess.run(["/bin/zsh", os.path.join(RAIZ, "app", "huella.sh")], capture_output=True, text=True).stdout.strip()
    with contextlib.suppress(OSError), open(os.path.join(APP, "Contents", "Resources", "version.txt")) as f:
        if f.read().strip() == huella:
            return True
    print("Haciendo la app de este código…", flush=True)
    c, sale = corre(["/bin/zsh", os.path.join(RAIZ, "app", "construir.sh"), "--rapido"], 400)
    if c:
        print("\n".join([x for x in sale.splitlines() if "error:" in x or x.startswith("✗")][:12]) or sale[-1500:])
    return c == 0


def cuenta(sale):
    """Cuántas ha pasado: lo que dice unittest y lo que dice la app."""
    return sum(int(x) for x in re.findall(r"^Ran (\d+) test", sale, re.M)) + sum(int(x) for x in re.findall(r"(\d+) bien, \d+ mal", sale))


def lo_que_falla(sale):
    """Lo que hay que leer, sin lo que ha ido bien."""
    l = [x for x in sale.splitlines() if re.match(r"✗|FAIL|ERROR|\w*Error\b|AssertionError|.*error:", x)]
    return [x[:230] for x in (l or sale.strip().splitlines()[-6:])[:12]]


def main(a):
    fotos = None
    if "--fotos" in a:
        i = a.index("--fotos")
        fotos = os.path.abspath(a[i + 1])
        del a[i:i + 2]
    l = cuales()
    if "--lista" in a:
        print("\n".join("%-9s %s" % (c, n) for n, c, _ in l))
        return 0
    if a == ["rapidas"]:
        l = [x for x in l if x[1] != "raton"]
    elif a:
        l = [x for x in l if any(p in x[0] or p == x[1] for p in a)]
    if not l:
        print("No hay ninguna con ese nombre: --lista")
        return 2
    if any(c != "python" for _, c, _ in l) and not al_dia():
        return 1
    empieza, mal, total = time.time(), [], 0

    def una(x):
        t = time.time()
        try:
            c, sale = x[2](fotos)
        except Exception as e:      # que una que no arranca no se lleve a las demás
            c, sale = 1, "✗ %s: %s" % (type(e).__name__, e)
        return x, c, sale, time.time() - t
    # Las del ratón, primero: son las que más tardan. A la vez, la mitad de lo que da el Mac, para que lo demás siga yendo fino
    l.sort(key=lambda x: {"raton": 0, "app": 1, "python": 2}[x[1]])
    with concurrent.futures.ThreadPoolExecutor(max(2, (os.cpu_count() or 4) // 2)) as gente:
        for f in concurrent.futures.as_completed([gente.submit(una, x) for x in l]):
            (nombre, _, _), c, sale, s = f.result()
            n = cuenta(sale)
            total += n
            print("%s %-26s %4s  %5.1f s" % ("✓" if c == 0 else "✗", nombre, n or "", s), flush=True)
            if c != 0:
                mal.append(nombre)
                print("\n".join("     " + x for x in (["no terminó a tiempo"] if c is None else []) + lo_que_falla(sale)), flush=True)
    print("\n%s %d pruebas en %d s%s" % ("✅" if not mal else "❌", total, time.time() - empieza, "" if not mal else ". Para repetir lo que falla:\n   python3 pruebas/todo.py " + " ".join(sorted(mal))))
    return 1 if mal else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
