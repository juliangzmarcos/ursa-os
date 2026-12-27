#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
clases.py — los apuntes de una clase, con un botón (24 dic 2026; la idea es suya, del 14 oct). Cero tokens hasta abrir Claude.

Hacer unos apuntes eran pasos sueltos: exportar el audio, ponerle nombre, transcribirlo, juntar el cuaderno y las fotos. Ahora:
  1. lista(t)       las clases de los últimos días, con lo que hay de cada una y lo que falta
  2. preparar(id)   coge sus grabaciones de Notas de Voz (iCloud ya las trae al Mac), las deja en el transcriptor y las pasa a texto, por detrás
  3. guardar(...)   fotos y cuaderno, a la carpeta de su clase; si no se dice cuál, lo mira por la hora de la foto o del audio
  4. encargo(id)    lo que se le dice a Claude para que escriba los apuntes: qué hay ya y qué falta

De qué clase es una grabación: la que más pisa en el calendario. Si dos clases caen a la misma hora, no se elige: se pregunta. Probado
con las 22 del cuatri que quedaban en el Mac: 21 bien, y la otra, dudosa de verdad.

De Notas de Voz solo se lee: el original se queda allí. Nunca se pisa ni se borra nada. Si macOS no deja al panel (arranca solo, sin nadie que
le dé permiso), mira la app y le cuenta qué hay: guardar_grabaciones(); y el audio de la clase lo deja ella en entrada/ (app/fuentes/mac/notas.swift).

  python3 panel/clases.py                      → las de las dos últimas semanas
  python3 panel/clases.py --hacer ID           → lo de preparar(), sin soltar la terminal (así lo lanza el panel)

Hace falta `clases` en ursaos.json: {"transcriptor": carpeta, "orden": programa, "sin_audio": fichero}. Vacío: no existe.
"""
import json
import os
import re
import sqlite3
import subprocess
import sys
import threading
from datetime import datetime, timedelta
from urllib.parse import quote

import config
import agenda
import nucleo

CFG = config.C["clases"]
HAY = bool(CFG.get("transcriptor") and config.C["estudios"])
TRANS = os.environ.get("URSA_TRANSCRIPTOR") or os.path.join(config.RAIZ, config.carpeta_limpia(CFG.get("transcriptor"), "clases") or ".sin-transcriptor")
ORDEN = os.environ.get("URSA_TRANSCRIBIR") or os.path.expanduser(str(CFG.get("orden") or "transcribir"))
SIN_AUDIO = os.path.join(nucleo.UNI, str(CFG.get("sin_audio") or ".sin-fichero"))
ENTRADA = os.environ.get("URSA_ENTRADA", os.path.join(nucleo.UNI, "inbox"))
VOZ = os.environ.get("URSA_NOTAS_DE_VOZ") or os.path.expanduser("~/Library/Group Containers/group.com.apple.VoiceMemos.shared/Recordings")
DE_LA_APP = os.path.join(os.environ.get("URSA_ESTADO", os.path.join(config.URSA, "estado")), "notas-de-voz.json")      # lo que ve la app, si el panel no puede
MARCHA = os.path.join(os.environ.get("URSA_ESTADO", os.path.join(config.URSA, "estado")), "clases.json")
ENV = dict(os.environ, PATH=":".join([os.path.expanduser("~/.local/bin"), "/opt/homebrew/bin", "/usr/local/bin", os.environ.get("PATH", "/usr/bin:/bin")]))
DIAS, ANTES, F = 14, 15, "%Y-%m-%d %H:%M"
AUDIO, FOTO, HOJA = (".m4a", ".qta", ".mp3", ".wav", ".aac", ".caf"), (".jpg", ".jpeg", ".heic", ".png", ".webp"), (".pdf", ".goodnotes")
ID = re.compile(r"\d{4}-\d\d-\d\d-[a-z0-9-]{2,60}")
_cerrojo = threading.Lock()


class SinPermiso(Exception):
    """macOS no deja leer las grabaciones."""


# ---------------------------------------------------------------------------- lo que hay

def _marcha():
    try:
        with open(MARCHA, encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def _apunta(cid, salvo_pid=None, **que):
    """Por dónde va cada una. Lo escriben el panel y el proceso que transcribe: cada uno, solo la suya, y de golpe.
    `salvo_pid`: si ese proceso ya ha dicho algo, no se le pisa."""
    import fcntl
    os.makedirs(os.path.dirname(MARCHA), exist_ok=True)
    with _cerrojo, open(MARCHA + ".candado", "w") as c:
        fcntl.flock(c, fcntl.LOCK_EX)
        d = _marcha()
        if salvo_pid and (d.get(cid) or {}).get("pid") == salvo_pid:
            return
        d[cid] = dict(d.get(cid) or {}, **que)
        for k in sorted(d)[:-60]:
            del d[k]
        with open(MARCHA + ".tmp", "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
        os.replace(MARCHA + ".tmp", MARCHA)


def _vivo(pid):
    try:
        os.kill(int(pid), 0)
        return True
    except (OSError, ValueError, TypeError):
        return False


def _sigue(m, t):
    """¿Se está haciendo ahora? No basta con el número del proceso: tras reiniciar el Mac puede ser de otro programa."""
    try:
        hace = t - datetime.strptime(m.get("desde") or "", F)
    except ValueError:
        hace = timedelta(0)
    return m.get("paso") in ("audio", "texto") and hace < timedelta(hours=8) and _vivo(m.get("pid"))


def clases_de(evs):
    """[{id, asig, nombre, titulo, ini, fin}] de los eventos que son clase. Dos de lo mismo el mismo día (teoría y práctica) son una."""
    out = {}
    for e in evs:
        if e.get("tipo") != "clase" or e.get("todoElDia") or not e.get("asignatura"):
            continue
        ini, fin = datetime.strptime(e["inicio"], F), datetime.strptime(e["fin"], F)
        cid = "%s-%s" % (e["inicio"][:10], e["asignatura"])
        if cid in out:
            out[cid]["ratos"].append((ini, fin))
            continue
        out[cid] = {"id": cid, "asig": e["asignatura"], "nombre": nucleo.ASIGNATURAS.get(e["asignatura"], e["asignatura"]), "ratos": [(ini, fin)]}
    for c in out.values():
        c["ratos"].sort()
        c["ini"], c["fin"] = c["ratos"][0][0], max(f for _, f in c["ratos"])
    return sorted(out.values(), key=lambda c: c["ini"])


def veo():
    """¿Deja macOS mirar en Notas de Voz a este proceso?"""
    try:
        os.listdir(VOZ)
        return True
    except PermissionError:
        return False
    except OSError:
        return True


def guardar_grabaciones(lista):
    """Lo que ha visto la app: [{nombre, min}]. → (bien, qué decir)"""
    l = [{"nombre": str(g["nombre"]), "min": round(float(g["min"]), 2)} for g in (lista if isinstance(lista, list) else [])[:200]
         if isinstance(g, dict) and re.fullmatch(r"\d{8} \d{6}\b[^/]*\.(?:qta|m4a)", str(g.get("nombre"))) and isinstance(g.get("min"), (int, float))]
    os.makedirs(os.path.dirname(DE_LA_APP), exist_ok=True)
    with _cerrojo:
        with open(DE_LA_APP + ".tmp", "w", encoding="utf-8") as f:
            json.dump(l, f, ensure_ascii=False)
        os.replace(DE_LA_APP + ".tmp", DE_LA_APP)
    return True, "%d grabaciones" % len(l)


def _de_la_app(desde):
    try:
        with open(DE_LA_APP, encoding="utf-8") as f:
            l = json.load(f)
    except (OSError, ValueError):
        raise SinPermiso()
    out = [(datetime.strptime(g["nombre"][:15], "%Y%m%d %H%M%S"), g["min"], os.path.join(VOZ, g["nombre"])) for g in l]
    return sorted(g for g in out if g[0] >= desde and g[1] >= 1)


def grabaciones(desde):
    """[(cuándo, minutos, ruta)] de Notas de Voz, sin las borradas ni los arranques en falso. Vacío si no usa Notas de Voz."""
    if not os.path.isdir(VOZ):
        return []
    try:
        fs = os.listdir(VOZ)
    except PermissionError:
        return _de_la_app(desde)
    except OSError:
        return []
    dura, fuera = {}, set()
    try:
        con = sqlite3.connect("file:%s?mode=ro" % quote(os.path.join(VOZ, "CloudRecordings.db")), uri=True, timeout=2)
        try:
            for ruta, d, borrada in con.execute("SELECT ZPATH, ZDURATION, ZEVICTIONDATE IS NOT NULL FROM ZCLOUDRECORDING WHERE ZPATH IS NOT NULL"):
                dura[ruta] = d or 0
                if borrada:
                    fuera.add(ruta)
        finally:
            con.close()
    except sqlite3.Error:
        pass            # sin la lista, vale con los ficheros: el nombre trae la hora
    out = []
    for n in fs:
        m = re.match(r"(\d{8}) (\d{6})\b.*\.(?:qta|m4a)$", n)
        if not m or n in fuera:
            continue
        cuando = datetime.strptime(m.group(1) + m.group(2), "%Y%m%d%H%M%S")
        if cuando < desde:
            continue
        ruta = os.path.join(VOZ, n)
        s = dura.get(n) or segundos(ruta)
        if s >= 60:
            out.append((cuando, s / 60.0, ruta))
    return sorted(out)


def de_que_clase(ini, minutos, clases):
    """Las clases a las que puede ser: ninguna, una, o varias si no se sabe. Manda la que más pisa; se puede empezar a grabar un poco antes."""
    fin, c = ini + timedelta(minutes=minutos), []
    for x in clases:
        pisa = sum(max(0.0, (min(fin, f) - max(ini, i)).total_seconds() / 60) for i, f in x["ratos"])
        if minutos and pisa >= min(5, minutos / 2.0) or (not minutos and any(i - timedelta(minutes=ANTES) <= ini <= f + timedelta(minutes=ANTES) for i, f in x["ratos"])):
            c.append((pisa, x))
    if not c:
        return []
    tope = max(p for p, _ in c)
    return [x for p, x in c if p >= tope - 3]


def segundos(ruta):
    """Lo que dura un audio. 0 si no se sabe."""
    try:
        r = subprocess.run(["ffprobe", "-v", "quiet", "-show_entries", "format=duration", "-of", "csv=p=0", ruta], capture_output=True, text=True, timeout=30, env=ENV)
        return float(r.stdout.strip() or 0)
    except (OSError, ValueError, subprocess.SubprocessError):
        return 0.0


def _hay(carpeta, cid, ext):
    try:
        return sorted(f for f in os.listdir(os.path.join(TRANS, carpeta)) if f.endswith(ext) and re.fullmatch(re.escape(cid) + r"(-parte-\d+|-[a-z][a-z-]*)?" + re.escape(ext), f))
    except OSError:
        return []


def _sin_audio():
    """{id: ¿con apuntes?} de las que no se grabaron (clases-sin-audio.md)."""
    out = {}
    for l in (nucleo.leer(SIN_AUDIO) or "").splitlines():
        c = [x.strip() for x in l.split("|")]
        if len(c) > 3 and re.fullmatch(r"\d{4}-\d\d-\d\d", c[1]):
            out.setdefault("%s-%s" % (c[1], c[2]), "✅" in "|".join(c[3:]))
    return out


def _material(cid):
    try:
        return sorted(f for f in os.listdir(os.path.join(ENTRADA, cid)) if not f.startswith("."))
    except OSError:
        return []


def _ficha(c, suyas, dudosas, sin, marcha, t):
    cid, m = c["id"], marcha.get(c["id"]) or {}
    mat = _material(cid)
    f = {"id": cid, "asig": c["asig"], "nombre": c["nombre"], "inicio": c["ini"].strftime(F), "fin": c["fin"].strftime(F),
         "min": int(round(sum(g[1] for g in suyas))), "fotos": sum(x.lower().endswith(FOTO) for x in mat), "hojas": sum(x.lower().endswith(HOJA) for x in mat),
         "otros": sum(not x.lower().endswith(FOTO + HOJA + AUDIO) for x in mat),
         "audios": [n for n in (os.path.basename(g[2]) for g in suyas or dudosas) if n not in mat], "dudosas": len(dudosas), "ojo": m.get("ojo") or "", "info": ""}
    if _hay("processed", cid, ".json") or sin.get(cid):
        f["estado"] = "apuntes"
    elif _sigue(m, t):
        f["estado"], f["info"] = "haciendo", "Getting the audio…" if m["paso"] == "audio" else "Turning it into text: about %d min" % max(1, int(m.get("quedan") or 1))
    elif _hay("transcripts", cid, ".json") and len(_hay("transcripts", cid, ".json")) >= len(_hay("recordings", cid, ".m4a")):
        f["estado"] = "lista"
    elif m.get("paso") in ("audio", "texto", "fallo"):
        f["estado"], f["info"] = "fallo", m.get("info") or "It was cut off halfway. Try again."
    elif _hay("recordings", cid, ".m4a") or suyas or any(x.lower().endswith(AUDIO) for x in mat):
        f["estado"] = "grabada"
    elif dudosas:
        f["estado"] = "dudosa"
    elif cid in sin or f["fotos"] or f["hojas"]:
        f["estado"] = "sin-audio"
    else:
        f["estado"] = "nada"
    return f


def _todo(t, dias):
    desde = t - timedelta(days=dias)
    evs = agenda.calendario(desde.date(), t.date())
    if not isinstance(evs, list):
        return None, {}, {}
    cl = [c for c in clases_de(evs) if c["ini"] <= t]
    suyas, dudosas = {}, {}
    elegidas = {k: c for c, m in _marcha().items() for k in m.get("elegidas") or []}      # las dudosas que ya dijo de cuál eran
    for g in grabaciones(desde.replace(hour=0, minute=0)) if HAY else []:
        q = de_que_clase(g[0], g[1], cl)
        k = os.path.basename(g[2])
        if k in elegidas:
            suyas.setdefault(elegidas[k], []).append(g)
        elif len(q) == 1:
            suyas.setdefault(q[0]["id"], []).append(g)
        else:
            for x in q:
                dudosas.setdefault(x["id"], []).append(g)
    return cl, suyas, dudosas


def lista(t, dias=DIAS):
    """{hay, clases: [...], faltan, aviso}. Las más nuevas, delante."""
    if not HAY:
        return {"hay": False, "clases": [], "faltan": 0, "aviso": ""}
    aviso, puede = "", veo()
    try:
        cl, suyas, dudosas = _todo(t, dias)
    except SinPermiso:
        aviso = "To pick up the audio by itself, UrsaOS needs to be able to look in Voice Memos. macOS will ask you."
        cl, suyas, dudosas = clases_de(agenda.calendario((t - timedelta(days=dias)).date(), t.date()) or []), {}, {}
        cl = [c for c in cl if c["ini"] <= t]
    if cl is None:
        return {"hay": True, "clases": [], "faltan": 0, "aviso": "The Calendar isn’t answering. Try again in a moment."}
    sin, marcha = _sin_audio(), _marcha()
    fs = [_ficha(c, suyas.get(c["id"], []), dudosas.get(c["id"], []), sin, marcha, t) for c in reversed(cl)]
    return {"hay": True, "clases": fs, "faltan": sum(f["estado"] != "apuntes" for f in fs), "aviso": aviso, "mira_la_app": not puede}


# ---------------------------------------------------------------------------- prepararla

def _aparte(cid):
    """hacer(), en su propio proceso: aunque el panel se reinicie, sigue."""
    return subprocess.Popen([sys.executable, os.path.abspath(__file__), "--hacer", cid], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def preparar(cid, t, suya=False):
    """Lanza lo de coger el audio y pasarlo a texto. `suya`: era dudosa y ha dicho que es de esta. → (bien, qué decir)"""
    if not HAY or not ID.fullmatch(cid):
        return False, "I don’t know which class that is."
    try:
        cl, suyas, dudosas = _todo(t, 60)
    except SinPermiso:
        cl, suyas, dudosas = clases_de(agenda.calendario((t - timedelta(days=60)).date(), t.date()) or []), {}, {}
    if cl is None:
        return False, "The Calendar isn’t answering. Try again in a moment."
    if cid not in {c["id"] for c in cl}:
        return False, "That class isn’t in your calendar."
    m = _marcha().get(cid) or {}
    if _sigue(m, t):
        return True, "I’m already on it."
    if suya and dudosas.get(cid):
        _apunta(cid, elegidas=[os.path.basename(g[2]) for g in dudosas[cid]])
        suyas[cid] = suyas.get(cid, []) + dudosas[cid]
    if not (suyas.get(cid) and veo()) and not _hay("recordings", cid, ".m4a") and not any(x.lower().endswith(AUDIO) for x in _material(cid)):
        return False, "I can’t find the recording. If you’ve just made it, wait for iCloud to bring it, or drop the audio on top."
    if os.environ.get("URSA_NO_LANZAR") and not os.environ.get("URSA_CLASES_DE_VERDAD"):
        return True, "Getting it ready."
    _apunta(cid, desde=t.strftime(F), info="", ojo="")
    p = _aparte(cid)
    _apunta(cid, salvo_pid=p.pid, paso="audio", pid=p.pid)
    threading.Thread(target=p.wait, daemon=True).start()      # que no se quede de zombi: si no, parecería que sigue
    return True, "I’m on it. The Mac is going to run hot for a while: better plugged in."


def _al_transcriptor(ruta, cid, n):
    """Copia un audio al buzón del transcriptor, sin recomprimir. Devuelve su sitio; si ya estaba, el que tenía."""
    dura, sitio = segundos(ruta), os.path.join(TRANS, "recordings")
    if not dura:
        raise OSError("%s can’t be read" % os.path.basename(ruta))
    os.makedirs(sitio, exist_ok=True)
    for f in _hay("recordings", cid, ".m4a"):
        if abs(segundos(os.path.join(sitio, f)) - dura) < 2:
            return os.path.join(sitio, f)
    while True:
        final = os.path.join(sitio, cid + ("-parte-%d" % n if n else "") + ".m4a")
        if not os.path.exists(final):
            break
        n += 1
    tmp = os.path.join(sitio, ".%s.haciendo.m4a" % cid)
    # 0:a:0: las del iPhone llevan dos pistas, y la segunda (audio espacial) no la entiende nadie más
    r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", ruta, "-map", "0:a:0", "-c:a", "copy", tmp], capture_output=True, text=True, env=ENV)
    if r.returncode and ruta.lower().endswith((".mp3", ".wav", ".caf")):
        r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", ruta, "-map", "0:a:0", "-c:a", "aac", tmp], capture_output=True, text=True, env=ENV)
    if r.returncode or abs(segundos(tmp) - dura) > 2:
        if os.path.exists(tmp):
            os.remove(tmp)
        raise OSError("the audio didn’t come out whole")
    os.rename(tmp, final)
    return final


def como_ha_salido(json_, dura):
    """Lo que conviene saber de una transcripción, en llano, o "". Whisper, cuando no oye, rellena con «Thank you» o se queda en bucle."""
    try:
        with open(json_, encoding="utf-8") as f:
            s = [x for x in json.load(f)["segments"] if x["text"].strip()]
    except (OSError, ValueError, KeyError, TypeError):
        return "I couldn’t check how it turned out."
    if not s:
        return "Nothing can be heard: check the audio."
    malos, antes = 0.0, None
    for x in s:
        q = re.sub(r"\W+", " ", x["text"]).strip().lower()
        if q in ("thank you", "thanks for watching", "you") or q == antes:
            malos += max(0.0, x["end"] - x["start"])
        antes = q
    if dura and s[-1]["end"] < dura * 0.8:
        return "It stops at minute %d of %d." % (s[-1]["end"] // 60, dura // 60)
    if dura and malos > dura * 0.25:
        return "The sound was bad: %d of %d min are no use. Lean more on the notebook." % (malos // 60, dura // 60)
    return ""


def hacer(cid):
    """Todo seguido: audio al buzón y a texto, una parte detrás de otra. Lo lanza preparar(), en su propio proceso."""
    _apunta(cid, paso="audio", pid=os.getpid(), info="")
    try:
        suyas = _todo(nucleo.ahora(), 60)[1] if veo() else {}       # si no puede, el audio ya lo ha dejado la app en su carpeta
        carpeta = os.path.join(ENTRADA, cid)
        os.makedirs(carpeta, exist_ok=True)
        rutas = [g[2] for g in suyas.get(cid, [])] + [os.path.join(carpeta, x) for x in _material(cid) if x.lower().endswith(AUDIO)]
        for i, r in enumerate(rutas):
            _al_transcriptor(r, cid, i + 1 if len(rutas) > 1 else 0)
        audios = _hay("recordings", cid, ".m4a")
        if not audios:
            raise OSError("there’s no audio")
        # De una en una en todo el Mac: dos a la vez se pelean por la gráfica
        import fcntl
        with open(MARCHA + ".turno", "w") as turno:
            fcntl.flock(turno, fcntl.LOCK_EX)
            glos = nucleo.leer(os.path.join(TRANS, "glossaries", cid[11:] + ".txt"))
            faltan, ojo = [a for a in audios if not os.path.exists(os.path.join(TRANS, "transcripts", a[:-4] + ".json"))], []
            for i, a in enumerate(faltan):
                ruta = os.path.join(TRANS, "recordings", a)
                _apunta(cid, paso="texto", quedan=sum(segundos(os.path.join(TRANS, "recordings", x)) for x in faltan[i:]) / 60 / 12 + 1)
                r = subprocess.run([ORDEN, ruta] + (["-g", cid[11:]] if glos else []), capture_output=True, text=True, stdin=subprocess.DEVNULL, env=ENV, timeout=3 * 3600)
                sale = os.path.join(TRANS, "transcripts", a[:-4] + ".json")
                if not os.path.exists(sale):
                    raise OSError(((r.stderr or r.stdout).strip().splitlines() or ["no output"])[-1][:160])
                q = como_ha_salido(sale, segundos(ruta))
                ojo += [(("Part %d: " % (i + 1)) if len(audios) > 1 else "") + q] if q else []
        _apunta(cid, paso="lista", info="", ojo=" ".join(ojo), hasta=datetime.now().strftime(F))
        return 0
    except SinPermiso:
        _apunta(cid, paso="fallo", info="macOS won’t let me see your recordings.")
    except (OSError, subprocess.SubprocessError) as e:
        _apunta(cid, paso="fallo", info="It didn’t work (%s). Try again or tell Claude." % str(e)[:140])
    return 1


# ---------------------------------------------------------------------------- fotos y cuaderno

def cuando_se_hizo(ruta, nombre=""):
    """La hora de una foto o de un audio, la suya de verdad (no la del fichero, que cambia al copiarlo). None si no la lleva."""
    nombre = (nombre or ruta).lower()
    if nombre.endswith(FOTO):
        try:
            r = subprocess.run(["sips", "-g", "creation", ruta], capture_output=True, text=True, timeout=20)
            m = re.search(r"creation: (\d{4}):(\d\d):(\d\d) (\d\d):(\d\d)", r.stdout)
            return datetime(*map(int, m.groups())) if m else None
        except (OSError, ValueError, subprocess.SubprocessError):
            return None
    if nombre.endswith(AUDIO):
        try:
            r = subprocess.run(["ffprobe", "-v", "quiet", "-show_entries", "format_tags=creation_time", "-of", "csv=p=0", ruta], capture_output=True, text=True, timeout=20, env=ENV)
            u = datetime.strptime(r.stdout.strip()[:19], "%Y-%m-%dT%H:%M:%S")
            return datetime.fromtimestamp((u - datetime(1970, 1, 1)).total_seconds())
        except (OSError, ValueError, subprocess.SubprocessError):
            return None
    return None


def carpeta_para(cid, ruta, t, nombre=""):
    """La clase de un fichero recién llegado: la que se diga o, si no, la de su hora. None si no se sabe."""
    nombre = nombre or ruta
    if cid:
        return cid if ID.fullmatch(cid) and cid[11:] in nucleo.ASIGNATURAS else None
    c = cuando_se_hizo(ruta, nombre)
    if not c or not timedelta(0) <= t - c <= timedelta(days=60):
        return None
    evs = agenda.calendario(c.date(), c.date())
    q = de_que_clase(c, segundos(ruta) / 60 if nombre.lower().endswith(AUDIO) else 0, clases_de(evs if isinstance(evs, list) else []))
    return q[0]["id"] if len(q) == 1 else None


def en_palabras(cid):
    d = datetime.strptime(cid[:10], "%Y-%m-%d")
    return "%s, %s" % (nucleo.ASIGNATURAS.get(cid[11:], cid[11:]), "%s %d" % ("Mon Tue Wed Thu Fri Sat Sun".split()[d.weekday()], d.day))


def encargo(cid, t):
    """Lo que se le escribe a Claude (y él envía): con qué cuenta ya, para que no vuelva a buscarlo ni a preguntarlo."""
    fs = {f["id"]: f for f in lista(t, 60)["clases"]}
    if cid not in fs:
        return None
    f = fs[cid]
    n = lambda k, uno, varios: ["%d %s" % (k, uno if k == 1 else varios)] if k else []
    hay = (["the transcript (%s)" % ", ".join(x[:-5] for x in _hay("transcripts", cid, ".json"))] if _hay("transcripts", cid, ".json") else []) \
        + (["in inbox/%s/: %s" % (cid, ", ".join(n(f["fotos"], "photo", "photos") + n(f["hojas"], "notebook", "notebooks") + n(f["otros"], "other file", "other files")))] if f["fotos"] + f["hojas"] + f["otros"] else [])
    otras = [en_palabras(x["id"]) for x in fs.values() if x["id"] != cid and x["asig"] == f["asig"] and x["estado"] == "lista"]
    return "Notes for %s, from the button (skill class-notes, § The button).%s%s%s%s" % (
        en_palabras(cid), " It’s ready: %s." % " and ".join(hay) if hay else " There’s no audio and no photos: use the course material and my own notes.",
        "" if f["fotos"] or f["hojas"] or not hay else " There’s no notebook.", " Careful: %s" % f["ojo"] if f["ojo"] else "",
        " Also %s %s, in case they go together." % ("ready is the one for" if len(otras) == 1 else "ready are the ones for", " and ".join(otras)) if otras else "")


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--hacer" and ID.fullmatch(sys.argv[2]):
        sys.exit(hacer(sys.argv[2]))
    d = lista(nucleo.ahora())
    print(d["aviso"] or ("%d without notes" % d["faltan"] if d["hay"] else "Not set up (clases, in ursaos.json)"))
    for f in d["clases"]:
        print("%s · %-10s · %3d min · %d photos · %d notebooks %s" % (f["id"], f["estado"], f["min"], f["fotos"], f["hojas"], f["info"] or f["ojo"]))
