# -*- coding: utf-8 -*-
"""
demo.py — UrsaOS con los datos de Ada, una persona inventada: para verlo sin instalarlo y para las capturas del README (24 dic 2026).

  python3 pruebas/demo.py --ver                   → la app de verdad con los datos de Ada (lo que hace probar.command). Al cerrarla, se borra todo
  python3 pruebas/demo.py --ensayar               → el instalador entero, como en un Mac nuevo: se contesta en el navegador y se abre la app recién instalada
  python3 pruebas/demo.py --clics                 → la prueba de punta a punta: app, panel y calendario, con el ratón y sin ventana a la vista
  python3 pruebas/demo.py CARPETA [AAAA-MM-DD]    → monta su Mac de mentira en CARPETA (vacía o de una demo anterior), para las fotos, como si fuera ese día:
  URSA_APP_RAIZ=CARPETA URSA_APP_PANEL=http://127.0.0.1:9 app/hecha.noindex/UrsaOS.app/Contents/MacOS/UrsaOS     → la app, con eso

No lee tu calendario, tus carpetas ni tus sesiones, y no se conecta a nada. Trabaja en una copia: si ya tienes UrsaOS, no lo toca.
"""
import contextlib
import glob
import json
import os
import plistlib
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading
import time
from datetime import datetime, timedelta

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SENAL = ".demo-de-ursaos"
NADIE = ".recien-instalado"      # el ensayo: ni Ada ni sus cosas
COPIA = "UrsaOS de Ada.app"
HORA = "16:20"
ADA = {"nombre": "Ada", "sobre": "2.º de Física", "raiz": "~/dev", "app": False, "estudios": "universidad", "asignaturas": ["Óptica", "Termodinámica", "Laboratorio"], "temas": ["astronomía"],
       "calendarios": {"Clases": "clase", "Universidad": "uni", "Personal": "personal"}, "cambiar": ["Personal", "Universidad"], "tiempo": {"ciudad": "Soria", "lat": 41.764, "lon": -2.468, "zona": "Europe/Madrid"},
       "areas": [
           {"nombre": "organizador", "emoji": "🧭", "sala": "recepcion", "ejemplos": ["¿Qué hago esta tarde?"]},
           {"nombre": "universidad", "emoji": "🎓", "carpeta": "universidad", "para": "estudiar, apuntes y exámenes", "sala": "biblioteca", "palabras": ["estudi", "apunte", "exam", "clase", "optica"], "ejemplos": ["Vamos a estudiar"]},
           {"nombre": "deporte", "emoji": "🧗", "carpeta": "personal/deporte", "para": "escalar y las rutinas", "sala": "gimnasio", "palabras": ["deporte", "escal", "entren"]},
           {"nombre": "salud", "emoji": "🩺", "carpeta": "personal/salud", "para": "médicos y cómo dormir mejor", "sala": "enfermeria", "privacidad": "discreta", "palabras": ["salud", "medic", "dormir"]},
           {"nombre": "dinero", "emoji": "💶", "carpeta": "personal/dinero", "para": "gastos y ahorro", "sala": "banco", "privacidad": "discreta", "palabras": ["dinero", "gasto", "ahorr"]},
           {"nombre": "trabajo", "emoji": "💼", "carpeta": "trabajo", "para": "las clases particulares", "sala": "despacho", "palabras": ["trabajo", "alumno", "factura"]},
           {"nombre": "furgoneta", "emoji": "🚐", "carpeta": "personal/furgoneta", "para": "la furgo y los viajes", "sala": "garaje", "palabras": ["furgo", "itv", "seguro"]},
           {"nombre": "diario", "emoji": "📔", "carpeta": "personal/diario", "para": "lo que solo es suyo", "sala": "salon", "privacidad": "privada"},
           {"nombre": "telescopio", "emoji": "🔭", "carpeta": "proyectos/telescopio", "para": "el telescopio casero", "sala": "taller", "palabras": ["telescopio", "espejo"]}]}


TARJETAS = {
    "optica": [("¿Qué pasa con las franjas si separas las rendijas?", "Se juntan: la separación entre franjas va como 1/d"), ("¿Por qué el cielo es azul?", "La luz azul se dispersa más: va como 1/λ⁴"),
               ("Ley de Snell", "n₁ sen θ₁ = n₂ sen θ₂"), ("¿Cuándo hay reflexión total?", "Al pasar a un medio de menor índice, a partir del ángulo límite"), ("¿Qué hace un polarizador con luz natural?", "Deja pasar la mitad de la intensidad")],
    "termodinamica": [("Primer principio", "ΔU = Q − W: la energía se conserva"), ("Rendimiento de Carnot", "1 − T fría / T caliente, en kelvin"), ("¿Qué no cambia en una expansión libre de un gas ideal?", "La temperatura: ni calor ni trabajo"),
                      ("¿Qué mide la entropía?", "De cuántas maneras puede estar el sistema por dentro")]}


RECUERDA = {
    "": [("como-aprende", "Le entra mejor con un dibujo antes de la fórmula", "Primero el dibujo y luego las letras. Ver [[ritmo]]."), ("ritmo", "Rinde por la mañana; después de comer, cosas cortas", "Lo difícil, antes de las doce.")],
    "universidad": [("optica-signos", "En Óptica se le olvidan los signos de las lentes", "Que los escriba antes de empezar. Ver [[como-aprende]]."), ("examenes-a-mano", "Los exámenes son a mano y sin calculadora", "Practicar igual. Ver [[optica-signos]]."),
                    ("grupo-de-laboratorio", "El laboratorio lo hace con Noa", "La memoria, a medias.")],
    "personal/deporte": [("dedo-tocado", "Tuvo un dedo tocado: calentar siempre", "Diez minutos antes de escalar. Ver [[ritmo]]."), ("rocodromo", "Martes y jueves, rocódromo con Noa", "Si hay examen, solo el jueves.")],
    "proyectos/telescopio": [("espejo-de-15", "El tubo está pensado para un espejo de 15 cm", "Con uno mayor no cabe."), ("presupuesto", "No quiere pasar de 200 €", "Contando los tornillos. Ver [[espejo-de-15]]."), ("pulir-en-casa", "Quiere pulirlo en casa", "Le hace ilusión, aunque tarde más.")],
    "personal/furgoneta": [("cama-plegable", "La cama tiene que poder quitarse", "La usa también para mudanzas.")]}
BORRADOR = [{"titulo": "Termodinámica, bloque 2: ciclos", "por": "10:00, 2 h. El examen es en dos semanas y es lo que más pesa", "tipo": "estudio", "etiqueta": "Estudio"},
            {"titulo": "Telescopio: pedir el espejo", "por": "Vence mañana y son cinco minutos", "tipo": "plazo", "etiqueta": "Mañana"}, {"titulo": "Preparar la clase con Leo", "por": "A las 17:00", "tipo": "colocar", "etiqueta": ""}]
DE_HOY = [{"titulo": "Óptica, bloque 2: redes de difracción", "por": "A las 16:00, 75 min. Es el examen más cercano", "tipo": "estudio", "etiqueta": "Óptica"},
          {"titulo": "Elegir el espejo del telescopio", "por": "Se pide mañana: diez minutos y listo", "tipo": "colocar", "etiqueta": "Telescopio"},
          {"titulo": "Preparar la mochila de escalar", "por": "Antes de las 18:30", "tipo": "colocar", "etiqueta": ""}]


REVISION = """# Revisión de la semana

Una semana con dos exámenes a la vista y el telescopio avanzando. **Lo que más ha pesado:** Óptica.

## Lo que has hecho
- **Óptica**: el tema 1 entero, con su hoja
- **Telescopio**: el tubo medido y la lista de piezas cerrada
- Tres clases con Leo

## Lo que se quedó por colocar
- El bloque 1 de Termodinámica: cabe el lunes por la mañana
- Pedir el espejo, que tarda una semana en llegar

## La semana que viene

| Día | Lo importante |
|---|---|
| Lunes | Termodinámica, bloque 2 |
| Miércoles | Memoria de la práctica 4 |
| Viernes | Refugio con Noa |

> Una propuesta: el martes no tiene nada por la tarde. Déjalo así.
"""


def pdf(lineas):
    """Un PDF de una página, hecho a mano: para que Ada tenga su simulacro como los de verdad."""
    linea = lambda t: b"(" + t.encode("cp1252", "replace").replace(b"\\", b"\\\\").replace(b"(", b"\\(").replace(b")", b"\\)") + b") Tj T*"
    texto = b"BT /F1 13 Tf 60 770 Td 24 TL\n" + b"\n".join(linea(x) for x in lineas) + b"\nET"
    piezas = [b"<</Type/Catalog/Pages 2 0 R>>", b"<</Type/Pages/Kids[3 0 R]/Count 1>>",
              b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 595 842]/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>>>>>",
              b"<</Length %d>>stream\n%s\nendstream" % (len(texto), texto), b"<</Type/Font/Subtype/Type1/BaseFont/Helvetica/Encoding/WinAnsiEncoding>>"]
    sale, sitios = b"%PDF-1.4\n", []
    for i, p in enumerate(piezas, 1):
        sitios.append(len(sale))
        sale += b"%d 0 obj%s\nendobj\n" % (i, p)
    return sale + b"xref\n0 6\n0000000000 65535 f \n" + b"".join(b"%010d 00000 n \n" % s for s in sitios) + b"trailer<</Size 6/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % len(sale)


def eventos(hoy):
    d = lambda n: (hoy + timedelta(days=n)).strftime("%Y-%m-%d")
    e = lambda n, a, b, cal, t, lugar="", todo=False: {"inicio": "%s %s" % (d(n), a), "fin": "%s %s" % (d(n), b), "todoElDia": todo, "calendario": cal, "festivo": False, "titulo": t, "lugar": lugar, "notas": "", "repite": cal == "Clases"}
    l = [e(0, "09:00", "10:30", "Clases", "Óptica", "Aula 3"), e(0, "11:00", "12:30", "Clases", "Termodinámica", "Aula 1"), e(0, "16:00", "17:15", "Universidad", "📚 Óptica, bloque 2: redes de difracción"),
         e(0, "18:30", "20:00", "Personal", "🧗 Escalar con Noa", "Rocódromo"), e(0, "21:00", "22:00", "Personal", "🍲 Cena en casa"),
         e(-1, "17:00", "18:15", "Universidad", "📚 Termodinámica, bloque 1: calor y trabajo"),
         e(1, "10:00", "12:00", "Universidad", "📚 Termodinámica, bloque 2: ciclos"), e(1, "17:00", "18:00", "Personal", "💼 Clase con Leo"), e(2, "11:00", "13:00", "Universidad", "📚 Óptica, bloque 3: polarización"), e(3, "09:30", "14:00", "Personal", "🥾 Ruta por el cañón")]
    for n in range(-6, 7):
        if (hoy + timedelta(days=n)).weekday() < 5 and n:
            l += [e(n, "09:00", "10:30", "Clases", "Laboratorio" if n % 2 else "Óptica", "Aula 3")]
    return sorted(l, key=lambda x: x["inicio"])


def plan(hoy, examen, bloques):
    """Un plan de examen, como los que escribe Claude: la tabla de días y la de los bloques."""
    corto = lambda n: (lambda d: "%d %s" % (d.day, "ene feb mar abr may jun jul ago sep oct nov dic".split()[d.month - 1]))(hoy + timedelta(days=n))
    i, toca = next((i, b) for i, b in enumerate(bloques, 1) if b[0] >= 0 and not b[4])
    return "# Plan\n**Examen:** %s\n\n## ▶️ Hoy toca\n\n**Bloque %d** · %s, %s\n\n| Día | Hora | Bloque | Tiempo | ✓ |\n|---|---|---|---|---|\n%s\n\n| # | Bloque | Tiempo |\n|---|---|---|\n%s\n" % (
        (hoy + timedelta(days=examen)).strftime("%Y-%m-%d"), i, corto(toca[0]), toca[1], "\n".join("| %s | %s | **%d** · %s | %d min | %s |" % (corto(d), h, i, q, m, "✓" if si else "") for i, (d, h, q, m, si) in enumerate(bloques, 1)),
        "\n".join("| **%d** | %s | %d min |" % (i, q, m) for i, (_, _, q, m, _) in enumerate(bloques, 1)))


def rellenar(casa, hoy):
    f = lambda n: (hoy + timedelta(days=n)).strftime("%Y-%m-%d")
    def anade(rel, t):
        with open(os.path.join(casa, "dev", rel), "a", encoding="utf-8") as x:
            x.write(t)
    anade("universidad/00-general/RECORDATORIOS.md", "| [ ] | %s | 09:00 | 🧪 **EXAMEN FINAL de Óptica** | Aula magna | |\n| [ ] | %s | 12:00 | 🧪 **EXAMEN FINAL de Termodinámica** | Aula 1 | |\n| [ ] | %s | 23:59 | 📝 **Laboratorio: memoria de la práctica 4** | campus virtual | |\n" % (f(9), f(14), f(3)))
    anade("universidad/optica/plan-final.md", plan(hoy, 9, [(-2, "17:00", "Ondas y superposición", 75, True), (0, "16:00", "Redes de difracción", 75, False), (2, "11:00", "Polarización", 120, False), (5, "—", "Instrumentos ópticos", 90, False), (7, "—", "Problemas de otros años", 120, False)]))
    anade("universidad/termodinamica/plan-final.md", plan(hoy, 14, [(-1, "17:00", "Calor y trabajo", 75, False), (1, "10:00", "Ciclos", 120, False), (4, "—", "Entropía", 90, False), (6, "—", "Potenciales", 90, False), (11, "—", "Problemas de otros años", 120, False)]))
    simu = "universidad/termodinamica/examenes/%s-simulacro-final" % f(-3)
    os.makedirs(os.path.join(casa, "dev", simu), exist_ok=True)
    anade("universidad/termodinamica/plan-final.md", "\n## Simulacro\n\n- 3 h, sin apuntes: [el que está preparado](%s/LEEME.md)\n" % simu.split("termodinamica/")[1])
    anade(simu + "/LEEME.md", "# Simulacro\n\n4 problemas, 10 puntos.\n\n**Reparto del tiempo:** P1 35 min · P2 45 · P3 45 · P4 35 · repasar 20.\n")
    problemas = ["1. Un gas ideal se expande a temperatura constante hasta el doble de volumen. ¿Cuánto trabajo hace?", "2. Rendimiento de un ciclo de Carnot entre 300 K y 500 K.",
                 "3. Entropía de un kilo de hielo al fundirse.", "4. Demuestra que Cp - Cv = R."]
    soluciones = ["1. W = nRT ln 2", "2. 1 - 300/500 = 40 %", "3. S = mL/T = 1223 J/K", "4. Con H = U + PV y PV = RT, se deriva respecto a T."]
    for n, t, l in (("enunciado", "Termodinámica: simulacro del final", problemas), ("soluciones", "Soluciones", soluciones)):
        with open(os.path.join(casa, "dev", simu, n + ".pdf"), "wb") as x:
            x.write(pdf([t, ""] + l))
    for asig, suyas in TARJETAS.items():
        anade("universidad/%s/apuntes/tarjetas.md" % asig, "| Pregunta | Respuesta |\n|---|---|\n" + "".join("| %s | %s |\n" % x for x in suyas))
    for r in sorted(glob.glob(os.path.join(RAIZ, "pruebas", "ada", "*", "*.md"))):      # sus apuntes, en pruebas/ada
        anade("universidad/%s/apuntes/%s" % tuple(r.split(os.sep)[-2:]), open(r, encoding="utf-8").read())
    for carpeta, suyas in RECUERDA.items():
        memoria = os.path.join(casa, ".claude", "projects", re.sub(r"[^A-Za-z0-9]", "-", os.path.join(casa, "dev", carpeta) if carpeta else os.path.join(casa, "dev")), "memory")
        os.makedirs(memoria, exist_ok=True)
        for n, que, mas in suyas:
            with open(os.path.join(memoria, n + ".md"), "w", encoding="utf-8") as x:
                x.write("---\nname: %s\ndescription: %s\n---\n\n%s\n" % (n, que, mas))
    anade("TAREAS.md", "| [ ] | %s | — | Telescopio: pedir el espejo | internet |\n| [ ] | %s | — | Furgoneta: pasar la ITV | taller |\n| [ ] | — | — | Comprar cuerda nueva | |\n" % (f(1), f(6)))


def mesas(hoy):
    """Sus sesiones de Claude Code: una trabajando, una que le espera y el resto libres."""
    ms = lambda h: int((hoy - timedelta(hours=h)).timestamp() * 1000)
    s = lambda i, c, t, h, **k: dict({"sessionId": "demo-%d" % i, "cwd": os.path.join("~", "dev", c), "title": t, "lastActivityAt": ms(h)}, **k)
    return [s(1, "universidad", "Óptica: problemas de difracción", 0.05, turnOpenAt=ms(0.02)), s(2, "proyectos/telescopio", "Elegir el espejo", 0.4), s(3, "personal/deporte", "Rutina de dedos", 5), s(4, "trabajo", "Factura de diciembre", 26), s(5, "organizador", "La semana", 2), s(6, "personal/salud", "…", 50), s(7, "personal/furgoneta", "Ruta de enero", 70)]


def ser_ada(carpeta):
    """Dentro del Mac de mentira: el código de siempre, pero con el calendario, las sesiones y las noticias de Ada. Devuelve (datos, sesiones, nucleo)."""
    sys.path[:0] = [os.path.join(RAIZ, "panel"), os.path.join(RAIZ, "automaticas")]
    import config
    import datos
    import noticias
    import nucleo
    import parte
    import sesiones
    import ventanas
    import vida
    hoy, suyo = nucleo.ahora(), os.path.join(carpeta, "calendario.json")
    if not os.path.exists(suyo):
        guardar(suyo, eventos(hoy))
    # Lo único que toca el Mac de verdad es osascript: aquí el calendario es un fichero, y lo demás no contesta
    nucleo.ejecutar = lambda cmd, *a, **k: json.dumps([e for e in leer(suyo) if cmd[4] <= e["inicio"][:10] <= cmd[5]]) if "calendario.js" in str(cmd) else ""
    if os.path.exists(os.path.join(carpeta, NADIE)):
        return datos, sesiones, nucleo
    fichas = [dict(x, cwd=os.path.expanduser(x["cwd"])) for x in mesas(hoy)]
    sesiones.fichas = lambda *a, **k: fichas
    sesiones.bandeja = lambda *a, **k: {"esperan": [{"id": "demo-2", "area": "telescopio", "emoji": "🔭", "titulo": "Elegir el espejo", "pide": "¿De 15 o de 20 cm?", "hace": "hace 25 min", "dias": 0}], "cerrables": []}
    hace = lambda n: (hoy - timedelta(days=n)).strftime("%Y-%m-%d")
    repos = [{"nombre": n, "area": "proyectos", "ruta": "proyectos/" + n, "cambios": c, "ultimo": hace(d), "mensaje": m, "github": g, "remoto": g} for n, c, d, m, g in (
        ("telescopio", 2, 0, "Medidas del tubo y lista de piezas", True), ("cuaderno-de-rutas", 0, 4, "Mapa con las vías del cañón", True), ("franjas", 0, 12, "Dibuja el patrón de una red de difracción", False))]
    vida.proyectos = lambda: {"lista": repos, "publicados": 2, "objetivo": 3}
    vida.hecho_semana = lambda h: {"lista": [{"titulo": t, "fecha": hace(0)} for t in ("Memoria de la práctica 3", "Reservar el refugio", "Factura de abril")], "total": 3, "commits": 6,
                                   "dias": sorted({hace(n) for n in range(h.weekday() + 1) if n != 2})}
    # Su parte: lo que diría git
    vida.hechas = lambda a, b: [{"titulo": t, "fecha": hace(0)} for t in ("Memoria de la práctica 3", "Reservar el refugio")]
    parte.suyos = lambda ruta, a, b: {"proyectos/telescopio": ["Medidas del tubo y lista de piezas", "El espejo de 15 cabe con el soporte nuevo", "Fotos del primer montaje"],
                                      "proyectos/cuaderno-de-rutas": ["Mapa con las vías del cañón"] if a != b else []}.get(ruta, [])
    parte.minutos = lambda *a, **k: {"telescopio": 95, "universidad": 110}
    config.C["ideas"] = "proyectos/ideas.md"
    vida.ideas = lambda: {"lista": [{"titulo": t, "como": c, "fase": "idea nueva", "prioridad": p} for t, c, p in (
        ("Un reloj de sol para la furgoneta", "Empezar por el cálculo de la sombra", True), ("Fotografiar la Luna con el móvil", "", False), ("Calculadora de grados de escalada", "", False))]}
    noticias.para_app = lambda *a, **k: {"lista": [{"titulo": t, "url": "https://example.org/%d" % i, "fuente": f, "porque": p, "emoji": e, "fecha": hoy.strftime("%Y-%m-%d 09:00")} for i, (t, f, p, e) in enumerate([
        ("Un cúmulo de galaxias, visto como nunca", "Ejemplo", "te gusta la astronomía", "🔭"), ("Guía para pulir un espejo en casa", "Ejemplo", "andas con el telescopio", "🛠️"), ("Becas de verano para estudiantes de ciencias", "Ejemplo", "te toca como estudiante", "🎓")])]}
    return datos, sesiones, nucleo


def leer(ruta):
    with open(ruta, encoding="utf-8") as f:
        return json.load(f)


def guardar(ruta, x):
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump(x, f, ensure_ascii=False)


def calcular(carpeta):
    """Una foto fija: lo que el panel dejaría escrito."""
    datos, sesiones, nucleo = ser_ada(carpeta)
    d = datos.todo()
    sitio = os.path.join(carpeta, "panel", "cache")
    os.makedirs(sitio, exist_ok=True)
    guardar(os.path.join(sitio, "estado.json"), d)
    guardar(os.path.join(sitio, "mesas.json"), sesiones.oficina(nucleo.ahora()))
    import cierre
    import constelacion
    import duda
    import hojas
    import parte
    import ventanas
    repos = d["proyectos"]["lista"]
    for n, x in (("parte", parte.de("hoy", nucleo.ahora(), repos)), ("revision", ventanas.revision()), ("actividad", ventanas.actividad(repos)),
                 ("cierre", cierre.mira(nucleo.ahora(), d)), ("cielo", constelacion.mira()), ("hojas", hojas.de("optica"))):      # lo que la app pide al abrir cada ventana, para las fotos
        guardar(os.path.join(sitio, n + ".json"), x)
    q, mas = "qué pasa si pongo más rendijas", ["red de difracción", "diffraction grating", "máximos"]
    x = duda.buscar(q, " ".join(mas))
    guardar(os.path.join(sitio, "duda.json"), dict(x, q=q, mas=mas, hoja=duda.apunte(x["lista"][0]["ruta"], x["lista"][0]["linea"], q)))
    mal = {k: v["error"] for k, v in d.items() if isinstance(v, dict) and v.get("error")}
    if mal:
        print("⚠️ %s" % mal)


def en_marcha(carpeta):
    """El panel de Ada, vivo: se puede mover su calendario, recolocar lo que quedó atrás y preguntarle."""
    _, _, nucleo = ser_ada(carpeta)
    import bot
    import conversacion
    import cambios
    import claude
    import reordenar
    import rutas
    import servidor
    suyo = os.path.join(carpeta, "calendario.json")

    def calendario(que, *a):
        """Lo mismo que calendario-cambiar.js, sobre el fichero."""
        l, f = leer(suyo), "%Y-%m-%d %H:%M"
        if que == "crear":
            ini = datetime.strptime(a[0], f)
            l.append({"inicio": a[0], "fin": (ini + timedelta(minutes=int(a[1]))).strftime(f), "todoElDia": False, "calendario": a[3], "festivo": False, "titulo": a[2], "lugar": "", "notas": "", "repite": False})
        else:
            x = next((e for e in l if (e["inicio"], e["titulo"]) == (a[0], a[1])), None)
            if not x:
                return False, "ya no está donde estaba"
            if que == "quitar":
                l.remove(x)
            else:
                dura = datetime.strptime(x["fin"], f) - datetime.strptime(x["inicio"], f)
                x.update(inicio=a[2], fin=(datetime.strptime(a[2], f) + dura).strftime(f))
        guardar(suyo, sorted(l, key=lambda e: e["inicio"]))
        return True, "ok"
    # Las pruebas dejan aquí un fichero para fingir lo que un día pasará: que el Calendario no deje, o que Claude no conteste
    pasa = lambda que: os.path.exists(os.path.join(carpeta, que))
    cambios._calendario = lambda *a: (False, "no me deja") if pasa("calendario-cerrado") else calendario(*a)
    cambios._recordatorio = lambda *a: (True, "ok")
    conversacion.llamar = lambda *a: (None, claude.fallo("cupo", "Claude está sin cupo hasta dentro de un rato.")) if pasa("claude-sin-cupo") else ("Soy la demostración, así que aquí no hay un Claude detrás 😊 Pero esto sí funciona:\n- «recoloca lo que se quedó atrás»\n- «/hoy» y «/plazos»\n- arrastrar algo en Semana", None)
    # El chat, aquí dentro: en otro proceso, como va siempre, no sabría que el calendario es el de Ada
    rutas.preguntar = lambda texto, en_ingles=False: (lambda d: dict({k: d[k] for k in ("cambios", "ir", "fallo") if d.get(k)}, ok=True, info=d["texto"]))(bot.para_la_app(texto, nucleo.ahora()))
    # «Reordenar», igual: el código de siempre, y en vez de Claude una regla que pone delante lo que vence
    def ordena(instrucciones, encargo, modelo, tope):
        l = re.findall(r"(?m)^([CM]\d+) · (.*)$", encargo.split("COSAS:")[1])
        l = sorted(l[1:] + l[:1], key=lambda x: "vence" not in x[1].lower())
        return json.dumps({"orden": [{"id": k} for k, _ in l], "nota": "En la demostración lo ordena una regla. En el tuyo, Claude."}), None
    rutas.reordenar = lambda hechas, estudiado: reordenar.hacer(nucleo.ahora(), {"hechas": hechas, "estudiado": estudiado}, ordena)
    servidor.main()


def entorno(carpeta, hora="", dia=None):
    """Un Mac aparte: otra carpeta de usuario, otra configuración y nada de lo que lanza programas."""
    env = {k: v for k, v in os.environ.items() if not k.startswith("URSA_")}
    # Lo que habla con el Mac de verdad (calendario, recordatorios, Llavero, abrir programas), por si algo se escapa: aquí no hace nada
    vacios = os.path.join(carpeta, "vacios")
    os.makedirs(vacios, exist_ok=True)
    for n in ("osascript", "open", "security", "pmset", "gh", "claude"):
        ruta = os.path.join(vacios, n)
        if not os.path.exists(ruta):
            with open(ruta, "w") as f:
                f.write("#!/bin/sh\necho \"$(basename \"$0\")\" >> \"$(dirname \"$0\")/llamados.txt\"\nexit 1\n")
            os.chmod(ruta, 0o755)
    env.update(PATH=vacios + ":/usr/bin:/bin:/usr/sbin:/sbin", HOME=os.path.join(carpeta, "casa"), URSA_CONFIG=os.path.join(carpeta, "ursaos.json"), URSA_ESTADO=os.path.join(carpeta, "estado"), URSA_INDICE=os.path.join(carpeta, "actividad.json"),
               URSA_TELEGRAM=os.path.join(carpeta, "telegram.json"), URSA_CLAUDE="/usr/bin/false", URSA_NO_LANZAR="1", URSA_INSTALAR_PRUEBA="1")
    return dict(env, URSA_AHORA="%s %s" % ((dia or datetime.now()).strftime("%Y-%m-%d"), hora)) if hora else env


def montar(carpeta, hora=HORA, dia=None):
    carpeta = os.path.realpath(carpeta)
    if os.path.isdir(carpeta) and os.listdir(carpeta) and not os.path.exists(os.path.join(carpeta, SENAL)):
        sys.exit("✗ %s no está vacía: elige otra." % carpeta)
    casa, hoy = os.path.join(carpeta, "casa"), dia or datetime.now()
    if hora:        # con el reloj parado, el día es el de esa hora, aunque se monte de madrugada
        hoy = datetime.strptime("%s %s" % (hoy.strftime("%Y-%m-%d"), hora), "%Y-%m-%d %H:%M")
    el = lambda n: (hoy - timedelta(hours=5) + timedelta(days=n)).strftime("%Y-%m-%d")      # noqa: E731  (hasta las 5 sigue siendo anoche, como en cierre.py)
    nueva = not os.path.isdir(casa)
    os.makedirs(casa, exist_ok=True)
    open(os.path.join(carpeta, SENAL), "w").close()
    env = entorno(carpeta, hora, dia)
    if nueva:
        with open(os.path.join(carpeta, "respuestas.json"), "w", encoding="utf-8") as f:
            json.dump(ADA, f, ensure_ascii=False)
        r = subprocess.run([sys.executable, os.path.join(RAIZ, "instalar", "instalar.py"), "--hacer", os.path.join(carpeta, "respuestas.json")], env=env, capture_output=True, text=True)
        if r.returncode:
            sys.exit(r.stdout + r.stderr)
        rellenar(casa, hoy)
        ajustes = os.path.join(carpeta, "ursaos.json")      # Ada lo usa desde el principio del curso: no le salen los primeros pasos
        guardar(ajustes, dict(leer(ajustes), instalado="%s 10:00" % el(-120)))
        os.makedirs(os.path.join(carpeta, "estado"), exist_ok=True)
        guardar(os.path.join(carpeta, "estado", "borrador-%s.json" % el(1)), {"fecha": el(1), "frase": "Hoy, lo difícil por la mañana y la tarde para ti.", "lista": BORRADOR})
        guardar(os.path.join(carpeta, "estado", "borrador-%s.json" % el(0)), {"fecha": el(0), "lista": DE_HOY})
        # Lo que ha salido del WhatsApp de clase, y cuánto queda de Claude
        cuando = lambda n, h: datetime.strptime("%s %s" % (el(n), h), "%Y-%m-%d %H:%M").timestamp()     # noqa: E731
        guardar(os.path.join(carpeta, "estado", "grupo.json"), {"hasta": {}, "decididos": [], "recados": [
            {"tipo": "clase", "que": "Mañana no hay clase de Termodinámica: la recuperan el lunes", "fecha": cuando(1, "00:00"), "conHora": False, "donde": "", "asig": "termodinamica", "dicho": cuando(0, "11:40")},
            {"tipo": "entrega", "que": "La memoria del laboratorio se entrega un día antes, por Moodle", "fecha": cuando(2, "23:59"), "conHora": True, "donde": "", "asig": "laboratorio", "dicho": cuando(-1, "18:05")},
            {"tipo": "examen", "que": "El examen de Óptica pasa del aula magna a la 2.3", "fecha": cuando(9, "09:00"), "conHora": True, "donde": "aula 2.3", "asig": "optica", "dicho": cuando(-1, "12:20")}]})
        guardar(os.path.join(carpeta, "estado", "cupo.json"), {"cuando": hoy.strftime("%Y-%m-%d %H:%M"), "semana": {"usado": 29, "vuelve": "%s 23:00" % el(4)},
                                                               "ahora": {"usado": 38, "vuelve": (hoy + timedelta(hours=2, minutes=40)).strftime("%Y-%m-%d %H:%M")}})
        domingo = hoy - timedelta(days=(hoy.weekday() + 1) % 7)
        with open(os.path.join(carpeta, "estado", "correo-ultimo.md"), "w", encoding="utf-8") as f:
            f.write("# Correo · %s 09:05\n\n- NORMAL|Laboratorio de Óptica|El grupo B pasa al aula 5 a partir del lunes\n- NORMAL|Refugio: reserva confirmada|Entrada a las 17:00, llevar saco\n" % el(0))
        with open(os.path.join(carpeta, "estado", "revision-%s.md" % domingo.strftime("%Y-%m-%d")), "w", encoding="utf-8") as f:
            f.write(REVISION)
        guardar(os.path.join(carpeta, "estado", "hechos.json"), [{"id": "demo-%d" % i, "titulo": t, "cuando": "%s %s" % (el(0), h)} for i, (t, h) in enumerate((("Memoria de la práctica 3", "05:10"), ("Reservar el refugio", "05:20")))])
    if not hora:
        return 0
    r = subprocess.run([sys.executable, os.path.abspath(__file__), "--calcular", carpeta], env=env)
    if r.returncode == 0:
        print("Listo. Para verla:\n  URSA_APP_RAIZ=%s URSA_APP_PANEL=http://127.0.0.1:9 app/hecha.noindex/UrsaOS.app/Contents/MacOS/UrsaOS" % carpeta)
    return r.returncode


def la_app(carpeta, quien="local.ursaos.demo"):
    """Una copia de la app con otro nombre por dentro: ni comparte ajustes con la tuya ni se queda con sus enlaces, sus widgets o Siri."""
    hecha = os.path.join(RAIZ, "app", "hecha.noindex", "UrsaOS.app")
    if not os.path.exists(os.path.join(hecha, "Contents", "MacOS", "UrsaOS")):
        print("Construyendo la app en este Mac (un minuto, solo la primera vez)…", flush=True)
        r = subprocess.run(["/bin/zsh", os.path.join(RAIZ, "app", "construir.sh"), "--rapido"], capture_output=True, text=True, errors="replace")
        if r.returncode:
            sys.exit("✗ La app no se ha podido construir:\n%s" % "\n".join([l for l in (r.stdout + r.stderr).splitlines() if "error:" in l or l.startswith("✗")][:5]))
    app = os.path.join(carpeta, COPIA)
    shutil.copytree(hecha, app, symlinks=True)
    shutil.rmtree(os.path.join(app, "Contents", "PlugIns"), ignore_errors=True)
    shutil.rmtree(os.path.join(app, "Contents", "Resources", "Metadata.appintents"), ignore_errors=True)
    info = os.path.join(app, "Contents", "Info.plist")
    with open(info, "rb") as f:
        d = plistlib.load(f)
    d.pop("CFBundleURLTypes", None)
    d.pop("UrsaRaiz", None)
    d["CFBundleIdentifier"] = quien
    with open(info, "wb") as f:
        plistlib.dump(d, f)
    subprocess.run(["codesign", "-s", "-", "--force", app], capture_output=True)
    return os.path.join(app, "Contents", "MacOS", "UrsaOS")


def recoge(quien, biblioteca="~/Library"):
    """Lo que macOS va guardando por su cuenta de una copia de la app: ajustes, cachés y ventanas. Lo de la app de verdad no lo toca nunca."""
    if not re.fullmatch(r"local\.ursaos\.(demo|prueba[a-z0-9-]*)", quien or ""):
        return False
    if sys.platform == "darwin":
        subprocess.run(["defaults", "delete", quien], capture_output=True)
    for d in ("Preferences/%s.plist", "Caches/%s", "HTTPStorages/%s", "Saved Application State/%s.savedState"):
        r = os.path.join(os.path.expanduser(biblioteca), d % quien)
        if os.path.isdir(r):
            shutil.rmtree(r, ignore_errors=True)
        else:
            with contextlib.suppress(OSError):
                os.remove(r)
    return True


PRUEBA, CLICS = "local.ursaos.demo", "local.ursaos.prueba-ada"


@contextlib.contextmanager
def mac_aparte(quien=None):
    """Una copia de UrsaOS en una carpeta temporal y, si se dice `quien`, otra de la app con ese nombre por dentro. Da (carpeta, programa, lanza), donde
    `lanza(guion, puerto, *a, mas={…})` abre uno de sus programas. Al salir los para y lo borra todo."""
    for vieja in glob.glob(os.path.join(tempfile.gettempdir(), "ursaos-demo-*", SENAL)):       # de una que se cortó sin poder recoger (sin batería, por ejemplo)
        if time.time() - os.path.getmtime(vieja) > 86400:
            shutil.rmtree(os.path.dirname(vieja), ignore_errors=True)
    carpeta, vivos = os.path.realpath(tempfile.mkdtemp(prefix="ursaos-demo-")), []

    def lanza(guion, puerto, *a, mas={}, **k):
        vivos.append(subprocess.Popen([sys.executable, os.path.join(carpeta, guion), *a], env=dict(entorno(carpeta), URSA_PUERTO=str(puerto), **mas), stdin=subprocess.DEVNULL, **k))
        return vivos[-1]
    try:
        for d in ("panel", "automaticas", "instalar", "pruebas", "app/muestras"):
            shutil.copytree(os.path.join(RAIZ, d), os.path.join(carpeta, d), ignore=shutil.ignore_patterns("cache", "__pycache__", "*.log"))
        open(os.path.join(carpeta, SENAL), "w").close()
        yield carpeta, la_app(carpeta, quien) if quien else "", lanza
    finally:
        for p in vivos:
            if p.poll() is None:
                p.terminate()
                p.wait(10)
            if p.stdout:
                p.stdout.close()
        recoge(quien)
        if os.path.exists(os.path.join(carpeta, SENAL)):
            shutil.rmtree(carpeta, ignore_errors=True)


def puerto_libre():
    with socket.socket() as x:
        x.bind(("127.0.0.1", 0))
        return x.getsockname()[1]


def su_panel(carpeta, puerto, lanza):
    """Lo enciende y vuelve cuando ya hay algo que enseñar."""
    with open(os.path.join(carpeta, "panel.log"), "w") as log:
        panel = lanza("pruebas/demo.py", puerto, "--panel", carpeta, stdout=log, stderr=log)
    estado, fin = os.path.join(carpeta, "panel", "cache", "estado.json"), time.time() + 40
    while not os.path.exists(estado) and time.time() < fin and panel.poll() is None:
        time.sleep(0.2)
    if not os.path.exists(estado):
        raise RuntimeError("el panel de la demostración no arranca:\n" + lo_ultimo(carpeta))


@contextlib.contextmanager
def mac_de_ada(quien=None, con_panel=True):
    """El Mac de Ada, con su panel en marcha (o que arranca unos segundos después, con "luego": como al abrir la app). Da (carpeta, programa, puerto)."""
    with mac_aparte(quien) as (carpeta, programa, lanza):
        puerto = puerto_libre() if con_panel else 9
        if subprocess.run([sys.executable, os.path.join(carpeta, "pruebas", "demo.py")] + (["--montar", carpeta] if con_panel else [carpeta]), stdout=None if con_panel else subprocess.DEVNULL).returncode:
            raise RuntimeError("no se ha podido montar el Mac de Ada")
        if con_panel == "luego":
            threading.Timer(4, su_panel, (carpeta, puerto, lanza)).start()
        elif con_panel:
            su_panel(carpeta, puerto, lanza)
        yield carpeta, programa, puerto


def ensayar(abre=None, mira=None):
    """El instalador de verdad, en una casa inventada: se contesta en el navegador, como en un Mac nuevo, y al terminar se abre la app con lo que haya salido.
    No toca nada de este Mac. Para probarlo solo: `abre(url)` contesta en vez del navegador y `mira(carpeta, puerto)` va en vez de la app."""
    print("Preparando una casa inventada…", flush=True)
    try:
        with mac_aparte(None if mira else PRUEBA) as (carpeta, programa, lanza):
            open(os.path.join(carpeta, NADIE), "w").close()
            for d in ("casa", "estado", "vacios"):
                os.makedirs(os.path.join(carpeta, d), exist_ok=True)
            for d in ("Mis cosas/Universidad/Historia", "Mis cosas/Gimnasio", "Mis cosas/Recetas", "Mis cosas/Proyectos/blog", "Música vieja"):      # alguien que ya tenía sus carpetas
                os.makedirs(os.path.join(carpeta, "casa", d))
            guardar(os.path.join(carpeta, "calendario.json"), [])
            with open(os.path.join(carpeta, "vacios", "osascript"), "w") as f:      # sus calendarios: los de cualquiera, sin mirar los de este Mac
                f.write("#!/bin/sh\ncase \"$*\" in *calendarios.js*) echo '[\"Personal\", \"Clases\", \"Trabajo\"]';; *) exit 1;; esac\n")
            os.chmod(os.path.join(carpeta, "vacios", "osascript"), 0o755)
            puerto = puerto_libre()
            instalador = lanza("instalar/instalar.py", puerto, "--sin-abrir", mas={"URSA_INSTALAR_TARDA": "0" if abre else "20", "URSA_INSTALAR_ENSAYO": "1"}, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
            url = next((x.strip() for x in instalador.stdout if "http://" in x), "")
            if not url:
                raise RuntimeError("el instalador no arranca")
            print("Contesta en la página que se acaba de abrir, como si este Mac fuera nuevo. Para dejarlo, Ctrl+C aquí.", flush=True)
            (abre or (lambda u: subprocess.run(["/usr/bin/open", u])))(url)
            if not any(x.startswith("✓") for x in instalador.stdout):       # lo ha cerrado sin instalar nada
                return 0
            su_panel(carpeta, puerto, lanza)
            if mira:
                return mira(carpeta, puerto)
            print("Instalado de mentira: así se ve recién puesto. Ciérralo cuando quieras (⌘Q): no queda nada.", flush=True)
            subprocess.run([programa, "-ApplePersistenceIgnoreState", "YES"], env=para_la_app(carpeta, puerto, URSA_APP_DEMO="1"), stderr=subprocess.DEVNULL)
            return 0
    except RuntimeError as e:
        print("✗ %s" % e)
        return 1
    except KeyboardInterrupt:
        return 0


def lo_ultimo(carpeta, n=1500):
    with open(os.path.join(carpeta, "panel.log"), encoding="utf-8") as f:
        return f.read()[-n:]


def para_la_app(carpeta, puerto, **mas):
    return dict(os.environ, URSA_APP_RAIZ=carpeta, URSA_APP_PANEL="http://127.0.0.1:%d" % puerto, **mas)


def ver(espera=None, clics=False):
    """La app de Ada, viva: al cerrarla se para el panel y se borra todo. `espera`: sin app, solo mirar que el panel contesta. `clics`: la prueba con el ratón."""
    print("Preparando el Mac de Ada…", flush=True)
    try:
        with mac_de_ada(None if espera is not None else CLICS if clics else PRUEBA) as (carpeta, programa, puerto):
            if espera is not None:
                try:
                    mal, tocado = comprobar(puerto, espera), os.path.join(carpeta, "vacios", "llamados.txt")
                    if os.path.exists(tocado):
                        with open(tocado) as f:
                            print("intentos hacia el Mac, parados: %s" % ", ".join(sorted(set(f.read().split()))))
                    return mal
                except Exception as e:
                    print("✗ %s: %s\n%s" % (type(e).__name__, e, lo_ultimo(carpeta)))
                    return 1
            if clics:
                return subprocess.run([programa, "--pruebas-clics", "--con-ada"], env=para_la_app(carpeta, puerto), stderr=subprocess.DEVNULL).returncode
            print("Listo. Ciérrala cuando quieras (⌘Q): no queda nada.", flush=True)
            subprocess.run([programa, "-ApplePersistenceIgnoreState", "YES"], env=para_la_app(carpeta, puerto, URSA_APP_DEMO="1"), stderr=subprocess.DEVNULL)
            return 0
    except RuntimeError as e:
        print("✗ %s" % e)
        return 1
    except KeyboardInterrupt:
        return 0


def comprobar(puerto, tope):
    """Sin ventana: que el panel de Ada contesta y que recoloca lo que se quedó atrás en su calendario de mentira."""
    import urllib.request
    base = "http://127.0.0.1:%d" % puerto
    with urllib.request.urlopen(base + "/clave", timeout=tope) as x:
        clave = json.load(x)["clave"]

    def pide(ruta, cuerpo):
        with urllib.request.urlopen(urllib.request.Request(base + ruta, json.dumps(cuerpo).encode("utf-8"), {"Content-Type": "application/json", "X-Ursa-Token": clave}), timeout=tope) as x:
            return json.load(x)
    r = pide("/api/recolocar", {})
    print("recolocar: %s" % " · ".join(c["texto"] for c in r["cambios"]))
    si = pide("/api/cambio", {"id": r["cambios"][0]["id"], "que": "si"})
    print("sí: %s" % si["info"])
    def mira(ruta):
        with urllib.request.urlopen(urllib.request.Request(base + ruta, headers={"X-Ursa-Token": clave}), timeout=tope) as x:
            return json.load(x)
    cierre, cielo, hojas = mira("/api/cierre"), mira("/api/constelacion"), mira("/api/hojas?asig=optica")
    duda = mira("/api/duda?q=" + urllib.parse.quote("cada cuánto sale una franja"))["lista"]
    nuevo = {"cierre": len(cierre.get("lista", [])), "hecho": len(cierre.get("hecho", [])), "estrellas": sum(len(g["estrellas"]) for g in cielo.get("grupos", [])), "hojas": len(hojas.get("lista", [])), "dudas": len(duda)}
    print("lo de cada noche, lo que sabe y las hojas: %s" % nuevo)
    ordenado = [pide("/api/reordenar", x)["ok"] and mira("/api/estado")["hoy_por_orden"]["origen"] for x in ({}, {"quitar": True})]
    print("reordenar y deshacer: %s" % ordenado)
    dice = [pide("/api/preguntar", {"texto": x})["info"] for x in ("hola", "/hoy")]
    print("chat: %s\nhoy: %s" % (dice[0].replace("\n", " ")[:90], dice[1].replace("\n", " ")[:300]))
    return 0 if si["ok"] and "demostración" in dice[0] and all(nuevo.values()) and ordenado[0] == "reordenado" != ordenado[1] else 1


if __name__ == "__main__":
    a = sys.argv[1:]
    for s in (signal.SIGTERM, signal.SIGHUP):       # cerrar la Terminal a medias también recoge
        signal.signal(s, lambda *_: sys.exit(1))
    if len(a) == 2 and a[0] == "--calcular":
        calcular(a[1])
    elif len(a) == 2 and a[0] == "--panel":
        en_marcha(a[1])
    elif len(a) == 2 and a[0] == "--montar":
        sys.exit(montar(a[1], ""))
    elif a == ["--ver"]:
        sys.exit(ver())
    elif a == ["--ensayar"]:
        sys.exit(ensayar())
    elif a == ["--comprobar"]:
        sys.exit(ver(20))
    elif a == ["--clics"]:
        sys.exit(ver(clics=True))
    elif len(a) in (1, 2) and not a[0].startswith("-"):
        sys.exit(montar(a[0], dia=datetime.strptime("%s %s" % (a[1], HORA), "%Y-%m-%d %H:%M") if a[1:] else None))
    else:
        print(__doc__)
