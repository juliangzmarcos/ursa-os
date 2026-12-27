# -*- coding: utf-8 -*-
"""
UrsaOS desde la terminal, y para el Claude de cualquier carpeta (25 dic 2026).

  ursa hoy                        qué toca ahora, lo de hoy por orden y lo que se quedó atrás
  ursa examen [asignatura]        los días que faltan, el bloque que toca, lo que falla y los repasos
  ursa hueco [minutos] [asig.]    los próximos ratos libres de tu calendario (con asignatura, antes de su examen)
  ursa parte [ayer|semana]        lo que has hecho hoy, ayer o esta semana, listo para mandárselo a alguien
  ursa hecho <asignatura> <n>     pone el ✓ de ese bloque en su plan (y «ursa deshecho», lo quita)
  ursa novedad <qué> [dónde está] una línea para el organizador, con su formato
  ursa apunta <texto>             a la captura rápida; el organizador lo coloca luego
  ursa quien <lo que sea>         qué carpeta lo lleva
  ursa duda <lo que no te sale>   en qué apunte está, con tus palabras; si dices «en álgebra», solo mira ahí primero
  ursa cupo                       cuánto te queda de Claude y cuándo se renueva
  ursa idea|fallo <texto>         al buzón de UrsaOS

Para cambiar cómo está montado:

  ursa asignatura <nombre>        su carpeta, y que la app la reconozca
  ursa area <nombre> <para qué>   una carpeta con su habitación: --emoji 🥕 --palabras "huerto, riego" --sala taller --carpeta personal/huerto
                                  --discreta (se ve que existe, no lo que hay) o --privada (UrsaOS no la mira nunca)
  ursa calendario <nombre> <qué>  si es de clase, uni, personal, familia o festivo

Lee lo que el panel ya tiene calculado, así que contesta al momento y no gasta cupo. Escribe solo lo que se le pide. Lo de las áreas
privadas no sale nunca, y desde una de ellas no se manda nada fuera.
"""
import json
import os
import sys
from datetime import datetime, timedelta

sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "automaticas")]
import agenda   # noqa: E402
import config   # noqa: E402
import cupo     # noqa: E402
import duda     # noqa: E402
import nucleo   # noqa: E402

CACHE = os.path.join(os.environ.get("URSA_CACHE", os.path.join(config.URSA, "panel", "cache")), "estado.json")
DIAS = ("lun", "mar", "mié", "jue", "vie", "sáb", "dom")


class Mal(Exception):
    """Algo que se dice tal cual y acaba con error."""


# ---------------------------------------------------------------------------- lo que ya sabe el panel

def estado():
    try:
        with open(CACHE, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        raise Mal("El panel aún no ha calculado nada. ¿Está en marcha?")


def _hora(s):
    return datetime.strptime(s[:16], "%Y-%m-%d %H:%M")


def dura(m):
    h, r = divmod(int(m), 60)
    return "%d h %02d" % (h, r) if h and r else "%d h" % h if h else "%d min" % r


def dia(d, hoy):
    n = (d - hoy).days
    return {-1: "ayer", 0: "hoy", 1: "mañana"}.get(n, "%s %d" % (DIAS[d.weekday()], d.day))


def limpio(s):
    return str(s or "").replace("`", "").replace("**", "")


def de_cuando(e, t):
    """Un aviso si lo calculado es viejo: mejor saberlo que fiarse."""
    v = (t - datetime.strptime(e["generado"], "%Y-%m-%d %H:%M:%S")).total_seconds() / 60
    return "⚠️ Datos de hace %s: el panel no se está actualizando." % dura(v) if v > 30 else ""


def asignatura(e, que):
    """La carpeta de la asignatura que dice, por su nombre o por cómo la llama; None si no la conoce."""
    q = config.sin_tildes(que).strip()
    for c, nombre, claves in config.C["asignaturas"]:
        if q and (q in (c, config.sin_tildes(nombre)) or any(config.sin_tildes(k) in q for k in claves) or c.startswith(q)):
            return c
    return None


# ---------------------------------------------------------------------------- lo que cuenta

def hoy(e, t):
    evs = e.get("semana", {}).get("eventos")
    ciego = isinstance(evs, dict)      # sin permiso del calendario llega un error, no una lista
    con_hora = [x for x in ([] if ciego else evs or []) if not x["todoElDia"] and x["inicio"][:10] == t.strftime("%Y-%m-%d")]
    ya = [x for x in con_hora if _hora(x["inicio"]) <= t < _hora(x["fin"])]
    luego = [x for x in con_hora if _hora(x["inicio"]) > t]
    L = ["📅 %s %s, %s" % (DIAS[t.weekday()], t.strftime("%d/%m"), t.strftime("%H:%M"))]
    L += ["▶️ Ahora: %s (hasta las %s)" % (limpio(x["titulo"]), x["fin"][11:16]) for x in ya]
    L += ["   %s  %s" % (x["inicio"][11:16], limpio(x["titulo"])) for x in luego] or ([] if ya else ["   No puedo ver tu calendario: en la app, en Hoy, te digo cómo se arregla" if ciego else "   Nada más con hora"])
    lista = [x for x in (e.get("hoy_por_orden") or {}).get("lista") or [] if not x.get("privada")]
    if lista:
        L += ["", "Por orden:"] + ["  %d. %s" % (i, limpio(x["titulo"])) for i, x in enumerate(lista, 1)]
    atras = atrasados(e, t)
    if atras:
        L += ["", "Se quedó atrás:"] + ["  · %s, bloque %d: %s" % (nombre(e, b["asig"]), b["n"], limpio(b["que"])) for b in atras]
    ex = [x for x in e.get("examenes") or [] if x["dias"] >= 0][:3]
    if ex:
        L += ["", "Exámenes: " + " · ".join("%s en %d días" % (limpio(x["titulo"]), x["dias"]) for x in ex)]
    return L


def nombre(e, asig):
    return next((n for c, n, _ in config.C["asignaturas"] if c == asig), asig)


def atrasados(e, t):
    corte = t.strftime("%Y-%m-%d")
    return [b for b in (e.get("camino") or {}).get("bloques") or [] if b["n"] and not b["hecho"] and b["fecha"] < corte]


def en_que_apunte(q):
    """Los apartados que hablan de eso, con el fichero y la línea por la que hay que abrirlo."""
    if len(q.strip()) < 3:
        raise Mal("Dime qué no te sale. Por ejemplo: ursa duda cuándo una matriz es diagonalizable")
    x = duda.buscar(q, cuantos=5)
    if not x["lista"]:
        return ["No lo encuentro en tus apuntes."]
    L = ["No sale tal cual. Lo más parecido:"] if x["cerca"] else []
    for a in x["lista"]:
        L += ["📖 %s · %s%s" % (a["titulo"], " · ".join(p for p in (a["nombre"], a["num"] or a["tema"]) if p), " · 💡 aquí ya te costó" if a.get("costo") else ""),
              "   %s:%d" % (nucleo.corta(os.path.join(nucleo.DEV, a["ruta"])), a["linea"])]
        L += ["   %s" % a["trozo"]] if a["trozo"] else []
    return L


def examen(e, t, asig=None):
    c = e.get("camino") or {}
    L = []
    for a in c.get("asignaturas") or []:
        if asig and a["asig"] != asig:
            continue
        suyos = [b for b in c.get("bloques") or [] if b["asig"] == a["asig"]]
        falta = [b for b in suyos if not b["hecho"]]
        L += ["🎓 %s · examen en %d días (%s) · %d de %d bloques hechos" % (a["nombre"], a["dias"], a["cuando"], len(suyos) - len(falta), len(suyos))]
        if falta:
            b = falta[0]
            d = datetime.strptime(b["fecha"], "%Y-%m-%d").date()
            L += ["   %s: %s%s · %s%s" % ("Se quedó atrás" if d < t.date() else "Toca", "bloque %d, " % b["n"] if b["n"] else "", limpio(b["que"]), dura(b["min"]), " · %s%s" % (dia(d, t.date()), " a las " + b["hora"] if b["hora"] else ""))]
        s = [x for x in c.get("simulacros") or [] if x.get("asig") == a["asig"] and not x.get("hecho")]
        if s:
            L += ["   🔒 Hay un simulacro sin hacer. Ni el enunciado ni la solución se abren ni se comentan antes."]
        if asig:
            L += de_cerca(e, asig)
    if not L:
        raise Mal("No tengo un plan de examen%s." % (" de " + nombre(e, asig) if asig else ""))
    return L


def de_cerca(e, asig):
    """Lo que solo interesa al ponerse con ella: cómo la lleva y qué falla en los tests."""
    L = []
    s = ((e.get("estudio") or {}).get("por_asignatura") or {}).get(asig)
    if s:
        L += ["   Tipos de ejercicio: 🟢 %d solos · 🟡 %d casi · 🔴 %d no · ⬜ %d sin ver" % (s["verde"], s["amarillo"], s["rojo"], s["gris"])]
    import preguntas
    fs = [p for p in preguntas.fallos(asig) if p["caja"] < 2][:5]
    if fs:
        L += ["   Falla en los tests:"] + ["     · %s (%s) — %s" % (limpio(p["enunciado"])[:140], p["donde"], limpio(p["opciones"][p["bien"]])[:80]) for p in fs]
    return L


def hueco(minutos, asig, e, t):
    """Los primeros ratos libres, uno por día. Con asignatura, solo antes de su examen y sin tocar los días en que no estudia."""
    import recolocar
    if not 10 <= minutos <= 300:
        raise Mal("Dime cuánto rato, entre 10 y 300 minutos.")
    evs = agenda.calendario(t.date(), t.date() + timedelta(days=recolocar.ALANTE))
    if not isinstance(evs, list):
        raise Mal("El Calendario no contesta: no sé qué ratos tienes libres.")
    fin = next((x["dias"] for x in (e.get("camino") or {}).get("asignaturas") or [] if x["asig"] == asig), None)
    L = []
    for n in range(min(recolocar.ALANTE, fin if asig and fin is not None else recolocar.ALANTE)):
        d = t.date() + timedelta(days=n)
        suyos = [x for x in evs if x["inicio"][:10] <= d.isoformat() <= x["fin"][:10]]
        if asig and any(x.get("todoElDia") and "sin estudi" in nucleo.normal(x["titulo"]) for x in suyos):
            continue
        i = recolocar.libre(d, minutos, t, suyos)
        if i:
            L.append("· %s, de %s a %s" % (dia(d, t.date()), i.strftime("%H:%M"), (i + timedelta(minutes=minutos)).strftime("%H:%M")))
        if len(L) == 4:
            break
    return ["🕳️ Ratos de %s:" % dura(minutos)] + L if L else ["No hay ningún rato de %s en los próximos días." % dura(minutos)]


def parte_de(cuando, t):
    import parte
    import vida
    if cuando not in parte.CUANDO:
        raise Mal("Puedo darte el de hoy, el de ayer o el de la semana: ursa parte ayer")
    return [parte.de(cuando, t, vida.proyectos()["lista"])["texto"]]


# ---------------------------------------------------------------------------- lo que escribe

def aqui():
    """El área de la carpeta donde se está, o None."""
    d = os.path.realpath(os.getcwd())
    mejor = None
    for a in config.AREAS:
        r = os.path.realpath(os.path.join(config.RAIZ, a["carpeta"]))
        if (d == r or d.startswith(r + os.sep)) and (mejor is None or len(a["carpeta"]) > len(mejor["carpeta"])):
            mejor = a
    return mejor


def _que_no_sea_privada():
    a = aqui()
    if a and a["privacidad"] == "privada":
        raise Mal("Esta carpeta es privada: de aquí no sale nada.")
    return a


def novedad(que, donde, t):
    a = _que_no_sea_privada()
    import cambios
    que, donde = (" ".join(limpio(x).split())[:300] for x in (que, donde))
    if len(que) < 4:
        raise Mal("Dime qué ha cambiado.")
    sitio = a["nombre"] if a else os.path.basename(os.getcwd())
    if not cambios.apuntar_novedad("- [ ] %s · %s · %s · %s\n" % (t.strftime("%Y-%m-%d %H:%M"), sitio, que, donde or "sin apuntar")):
        raise Mal("No he podido escribir en el buzón del organizador.")
    return ["🧭 El organizador lo verá: %s" % que]


def marcar(asig, n, si):
    import camino
    ok, info = camino.marcar(asig, "%s-%s" % (asig, n), si)
    if not ok:
        raise Mal(info[:1].upper() + info[1:])
    return ["%s %s, bloque %s · %s" % ("✅" if si else "↩️", nombre(None, asig), n, info)]


def apunta(texto):
    _que_no_sea_privada()
    import capturas
    ok, info = capturas.apuntar(texto)
    if not ok:
        raise Mal("No lo he apuntado: " + info)
    return ["📝 Apuntado. El organizador lo coloca en su sitio."]


def buzon_(tipo, texto):
    _que_no_sea_privada()
    import buzon
    ok, info, _ = buzon.guardar(tipo, texto, "terminal")
    if not ok:
        raise Mal(info)
    return ["📮 " + info]


def montar(que, a):
    """Lo que cambia cómo está montado UrsaOS: lo hace el instalador (instalar/ampliar.py)."""
    sys.path.insert(0, os.path.join(config.URSA, "instalar"))
    import ampliar
    sueltas, op = [], {}
    i = 0
    while i < len(a):
        k = a[i][2:] if a[i].startswith("--") else ""
        if k in ("discreta", "privada"):
            op["privacidad"] = k
        elif k == "estudios":
            op[k] = True
        elif k in ("emoji", "palabras", "sala", "carpeta") and i + 1 < len(a):
            op[k] = a[i + 1]
            i += 1
        elif k:
            raise Mal("No sé qué es «%s»." % a[i][:30])
        else:
            sueltas.append(a[i])
        i += 1
    try:
        if que == "asignatura":
            return [ampliar.asignatura(" ".join(sueltas))]
        if que == "calendario":
            return [ampliar.calendario(" ".join(sueltas[:-1]), sueltas[-1].lower() if sueltas else "")]
        return [ampliar.area(sueltas[0] if sueltas else "", " ".join(sueltas[1:]), **op)]
    except ampliar.No as e:
        raise Mal(str(e))


def quien(que):
    import sesiones
    a = sesiones.mesa_de(que)
    if not a:
        return ["🧭 No está claro: cuéntaselo al organizador (%s) y él te dice." % config.en("organizador")]
    return ["%s %s: %s" % (a[0], a[1], a[3]), "   Carpeta: %s" % os.path.join(config.RAIZ, a[2])]


# ---------------------------------------------------------------------------- la terminal

def corre(a, t):
    """Las líneas que contesta. Mal(…) si no puede."""
    que, resto = (a[0].lower() if a else "ayuda"), a[1:]
    texto = " ".join(resto).strip()
    if que in ("ayuda", "-h", "--help", "help"):
        return [__doc__.strip()]
    if que in ("novedad", "apunta", "idea", "fallo", "quien", "quién") and not texto:
        raise Mal("¿Qué? Por ejemplo: ursa %s \"…\"" % que)
    if que == "novedad":
        return novedad(resto[0], " ".join(resto[1:]), t)
    if que == "apunta":
        return apunta(texto)
    if que in ("idea", "fallo"):
        return buzon_(que, texto)
    if que in ("quien", "quién"):
        return quien(texto)
    if que in ("hecho", "deshecho"):
        asig = asignatura(None, " ".join(resto[:-1])) if len(resto) > 1 else None
        if not asig or not resto[-1].isdigit():
            raise Mal("Dime la asignatura y el número del bloque: ursa %s algebra 3" % que)
        return marcar(asig, int(resto[-1]), que == "hecho")
    if que in ("asignatura", "area", "área", "calendario"):
        return montar(config.sin_tildes(que), resto)
    if que == "parte":
        return parte_de(nucleo.normal(texto) or "hoy", t)
    if que == "cupo":
        return [cupo.frase(t)]
    if que == "duda":
        return en_que_apunte(" ".join(resto))
    if que not in ("hoy", "examen", "hueco"):
        raise Mal("No sé qué es «%s». Con «ursa» a secas te digo todo lo que sé hacer." % que[:30])
    e = estado()
    aviso = [x for x in [de_cuando(e, t)] if x]
    if que == "hoy":
        return aviso + hoy(e, t)
    asig = asignatura(e, " ".join(x for x in resto if not x.isdigit()))
    if not asig and any(not x.isdigit() for x in resto):
        raise Mal("No conozco esa asignatura. Están: %s." % ", ".join(n for _, n, _ in config.C["asignaturas"]))
    if que == "examen":
        return aviso + examen(e, t, asig)
    return hueco(next((int(x) for x in resto if x.isdigit()), 60), asig, e, t)


def main(a):
    fija = os.environ.get("URSA_AHORA")
    try:
        print("\n".join(corre(a, datetime.strptime(fija, "%Y-%m-%d %H:%M") if fija else datetime.now())))
        return 0
    except Mal as x:
        print("✗ %s" % x, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
