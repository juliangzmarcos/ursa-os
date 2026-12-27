#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
bot.py — el bot de UrsaOS contesta en Telegram. Solo habla con quien lo ha instalado.

  python3 bot.py                    se queda escuchando (lo arranca la app: automaticas/motor.py)
  python3 bot.py --probar "/ahora"  lo que contestaría, en la terminal, sin Telegram

Lo que entiende (lo de los datos, al momento y con cero tokens):
  /ahora    una sola cosa que hacer ya          /hoy     el día entero
  /espera   qué sesiones de Claude te necesitan /plazos  lo que vence esta semana
  /cupo     cuánto queda de Claude, y cuándo se renueva
  /estudiar por dónde empezar, una sola cosa    /proyectos  dónde dejaste cada uno
  /dia      cuánto rato llevas con cada cosa    /apunta  algo a la captura (o «apunta …», sin barra)
  /donde    a qué carpeta pedirle cada cosa («¿dónde pido lo del gimnasio?»)
  /test     3 preguntas de examen de sus apuntes (preguntas.py); lo que falla o se inventa, vuelve
  /progreso lo que ya le sale (de su estudio.md y del /test)
  /recolocar le busca sitio a los bloques de estudio que se quedaron sin hacer (recolocar.py): propone, y él dice que sí
  y cualquier otra pregunta: la contesta Claude con tu agenda delante.
  Todo, también hablando: la nota de voz se pasa a texto en el Mac (voz.py) y se borra; no sale a ningún otro servicio.

🔒 Decidido con él (3 nov): solo contesta a su chat; escribir, como mucho, en la captura; y ni mente/ ni el diario salen
   por Telegram. Tampoco lo de economico; lo de salud, sí (25 nov y 23 dic). A Claude se le llama SIN NINGUNA herramienta: solo ve el texto que se le pasa (agenda, plazos,
   tareas y bandeja) y el correo de la cuenta, así que no puede leer otra cosa, ni cambiar nada, ni salir a internet.
   Lo que va más allá se enciende en estado/bot.json, con true o con el día desde el que vale («2027-01-01»). Decidido el
   23 dic: que proponga un test al día, ya («si no, fijo que se me olvida»); el empujón, desde enero; los ✓ desde Telegram, a la semana de usar el bot (hasta entonces, apagados).

Está en cinco piezas (25 dic): aquí, Telegram y qué contestar a cada mensaje; respuestas.py, las órdenes que salen de tus datos;
conversacion.py, hablar con Claude; propone.py, cuándo escribe él; comun.py, lo que usan todas.

Sin abrir nada a internet: es el Mac quien pregunta. Con el Mac dormido, los mensajes esperan y se contestan al despertar.
"""
import html
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
import time
import uuid

import comun  # el primero: pone panel/ en el camino
import buzon
import cambios
import config
import conversacion
import nucleo
import preguntas
import propone
import respuestas
import sesiones
import telegram
from claude import Fallo, para_preguntas

ESPERA = 50                 # segundos de cada pregunta larga a Telegram
TRANSCRIPTOR = os.environ.get("URSA_TRANSCRIPTOR", os.path.expanduser(config.C["transcriptor"]) or "/no-hay")
VOZ_MAX = 600               # segundos de una nota de voz
VOZ_LARGA = 60              # palabras: desde aquí, si no pregunta nada, es una idea y no se le contesta sin más


BUZON = re.compile(r"^/(idea|issue|bug)\b[ :,]*(.*)$", re.I | re.S)      # sobre UrsaOS: al buzón


# ---------------------------------------------------------------------------- el /test

PREPARANDO = set()          # asignaturas con una tanda en marcha, en otro hilo: el bot sigue contestando


def tanda(asig, avisar, hoy):
    """Prepara preguntas por detrás. `avisar`: él está esperando el test, así que se le manda al acabar."""
    if asig in PREPARANDO:
        return False
    PREPARANDO.add(asig)

    def hilo():
        try:
            n = preguntas.preparar(asig, para_preguntas, hoy)
            comun.log("test: %d new questions on %s" % (n, asig))
            if avisar:
                r = preguntas.empezar(asig, hoy)
                comun.mandar(*(r or ("⚠️ I couldn’t come up with questions just now. Try again in a while, or /study.", None)))
        except Exception as ex:
            comun.log("test: %s: %s" % (type(ex).__name__, str(ex)[:150]))
            if avisar:
                try:
                    comun.mandar("⚠️ I couldn’t get the test ready. Try again in a while.")
                except Exception:
                    pass
        finally:
            PREPARANDO.discard(asig)
    threading.Thread(target=hilo, daemon=True).start()
    return True


def test(cual, t):
    """(texto, botones). Sin asignatura, se elige con un toque; el examen más cercano, el primero."""
    hoy = t.date()
    preguntas.traer_bancos()
    lista = preguntas.asignaturas(hoy)
    asig = (cual if cual in nucleo.ASIGNATURAS else nucleo.asignatura_de(cual)) if cual else (lista[0][0] if len(lista) == 1 else None)
    if not asig:
        if not lista:
            return "I can’t see any subject with a study map.", None
        return "🧠 <b>On what?</b>\n<i>Three questions, a couple of minutes.</i>", [[{"text": n, "callback_data": "t:o:%s" % a}] for a, n in lista[:5]]
    r = preguntas.empezar(asig, hoy)
    if preguntas.permitidas(asig, hoy) is not None:      # su plan ya reparte un banco: ni se inventan más ni se adelantan
        return r or ("📭 On %s I only ask about what you’ve already studied, and no block is done yet.\nAs soon as you finish the first one in Claude, come back here 💪"
                     % comun.e(nucleo.ASIGNATURAS.get(asig, asig), 40), None)
    if preguntas.quedan(asig, hoy)[0] < preguntas.QUEDAN_POCAS or not r:
        nueva = tanda(asig, not r, hoy)
        if not r:
            return "⏳ I’m getting them out of your notes%s. It takes a few minutes and I’ll send them here." % ("" if nueva else ", nearly there"), None
    return r


RESPUESTA = re.compile(r"^(?:it.?s |i think (?:it.?s )?)?(true|false|[tfabcd])[\s.!)]*$", re.I)


def respuesta_escrita(texto, t):
    """Contestar al test escribiendo o hablando («falso», «la b»). None si no hay test o no es eso."""
    m, en = RESPUESTA.match(texto), preguntas.en_curso()
    if not m or not en:
        return None
    r, (pid, ops) = m.group(1).lower(), en
    if len(ops) == 2:
        n = {"v": 0, "t": 0, "f": 1}.get(r[0])
    else:
        n = "abcd".find(r) if len(r) == 1 else None
    return preguntas.responder(pid, n, t.date()) if n is not None and 0 <= n < len(ops) else None


# ---------------------------------------------------------------------------- notas de voz

def transcribir(ruta):
    """El texto de un audio, con el Whisper del Mac. "" si no se oye nada; None si no se ha podido."""
    env = dict(os.environ, HF_HUB_OFFLINE="1", PATH="/opt/homebrew/bin:/usr/bin:/bin")
    try:
        r = subprocess.run([TRANSCRIPTOR, os.path.join(comun.AQUI, "voz.py"), ruta], capture_output=True, text=True, timeout=240, env=env)
        return str(json.loads(r.stdout.strip().splitlines()[-1])["texto"])
    except (OSError, subprocess.TimeoutExpired, ValueError, KeyError, IndexError) as ex:
        comun.log("voz: %s" % type(ex).__name__)
        return None


def de_viva_voz(texto):
    """Como se habla no es como se escribe: fuera el «oye, …» del principio y el «que» de «apunta que …»."""
    texto = re.sub(r"^(?:(?:hey|ok(?:ay)?|so|well|hi|hello|look|please|uh+|um+|ursa)\b[\s,.:]*)+", "", texto.strip(), flags=re.I)
    return re.sub(r"^((?:note(?: down)?|jot(?: down)?|write down)[\s,:]+)(?:that\s+|to\s+(?=\w+\b))", r"\1", texto, flags=re.I)


def nota_de_voz(v, t, escribir):
    """(texto, botones) para una nota de voz. Siempre enseña lo que ha entendido, y siempre se puede apuntar."""
    if v.get("duration", 0) > VOZ_MAX:
        return "That’s a really long one 🙈 Up to %d minutes, and if it’s longer, in two." % (VOZ_MAX // 60), None
    escribir()
    with tempfile.TemporaryDirectory() as d:          # se borra al acabar: la nota no se queda en el Mac
        ruta = os.path.join(d, "nota.oga")
        telegram.bajar(v["file_id"], ruta)
        dicho = transcribir(ruta)
    if dicho is None:
        return "⚠️ I couldn’t turn the audio into text on the Mac. Type it out for me, if you can.", None
    if not dicho:
        return "I didn’t hear anything in the audio 🙈 Once more?", None
    cita = "🎙️ <i>«%s»</i>\n\n" % comun.e(dicho, 500)
    texto = de_viva_voz(dicho)
    clave = uuid.uuid4().hex[:8]
    comun.guardar_json("bot-voz.json", (comun.leer_json("bot-voz.json", []) + [{"id": clave, "texto": dicho}])[-10:])
    apuntalo = {"text": "📝 Note it down", "callback_data": "v:a:" + clave}
    if len(texto.split()) >= VOZ_LARGA and "?" not in texto and not APUNTA.match(texto):
        return cita + "What should I do with this?", [[apuntalo, {"text": "💬 Answer me", "callback_data": "v:c:" + clave}]]
    r, botones = contestar(texto, t, escribir)
    if APUNTA.match(texto) or botones:
        return cita + r, botones
    return cita + r, [[apuntalo]]


# ---------------------------------------------------------------------------- qué contestar

AYUDA = ("🐻 <b>Everything I can do</b>\n<i>Tap one, no need to type it.</i>\n\n"
         "<b>Your day</b>\n/now — one thing, the next one\n/today — your whole day\n/deadlines — what’s due\n\n"
         + ("<b>Studying</b>\n/study — where to start\n/reschedule — room for what didn’t get done\n/test — 3 exam questions\n/progress — what you’ve already got\n\n" if config.C["estudios"] else "") +
         "<b>Claude and your things</b>\n/waiting — which sessions need you\n/where — who to ask for what\n/projects — where you left off\n/day — how long you’ve been at it today\n/quota — how much Claude you have left\n/idea or /bug — to improve UrsaOS\n\n"
         "<b>No command</b>\n📝 “note buy batteries”\n🔀 “move Algebra to 17:00” (I ask you first)\n⏰ “remind me to call Ada at 10”\n💬 ask me anything\n🎙️ or send me a voice message\n\n"
         "Forgotten how? Type <b>help</b>.")
PIDE_AYUDA = re.compile(r"^(?:/(?:start|help|commands)\b.*|help|commands|menu|options|"
                        r"(?:tell me |show me |what are )?(?:all )?(?:the |your )?commands(?: do you have)?|"
                        r"what (?:else )?can you do|what can i (?:ask(?: you)?|do here)|how (?:do you work|do i use you))[\s?!.]*$", re.I)
APUNTA = re.compile(r"^/?(?:note(?: down| that)?|jot(?: down)?|write down|(?<=/)capture|capture(?=:))\b[\s:,.-]*(.*)$", re.I | re.S)
ATAJOS = [(re.compile(r"^(/now|(hey |so |and )*(what now|what.?s next|what (do|should) i do( now| next)?))[\s?¿!.]*$", re.I), "ahora"),
          (re.compile(r"^(/today|what(.?s on| do i have)( for)? today)[\s?¿!.]*$", re.I), "hoy"),
          (re.compile(r"^(/waiting|/inbox|(who|what|does anything|does anyone) needs? me|(who|what).?s waiting( for me)?|(do you )?need anything( from me)?)[\s?¿!.]*$", re.I), "espera"),
          (re.compile(r"^(/study|what (do|should) i (study|revise|review)( today| now)?|(let.?s|i.?m going to) study)[\s?¿!.]*$", re.I), "estudiar"),
          (re.compile(r"^(/projects|where did i leave (the |my )?projects)[\s?¿!.]*$", re.I), "proyectos"),
          (re.compile(r"^(/progress|((show me )?my )?progress|how am i doing)[\s?¿!.]*$", re.I), "progreso"),
          (re.compile(r"^/deadlines[\s?¿!.]*$", re.I), "plazos"), (re.compile(r"^/day[\s?¿!.]*$", re.I), "dia"),
          (re.compile(r"^(/quota|how much (claude|quota) (do i have|have i got|is) left|how much do i have left of claude|what.?s my quota)[\s?¿!.]*$", re.I), "cupo")]


RECOLOCA = re.compile(r"^(?:/reschedule\b.*|(?:please )?(?:reschedule|rearrange|reorgani[sz]e)(?: it| them| everything)?"
                      r"(?: [^\d]*\b(?:left|behind|pending|undone|missed|overdue)\b[^\d]*)?)[\s?!.]*$", re.I)
TEST = re.compile(r"^(?:/test|(?:quiz|test) me|(?:give me |i want |ask me )?(?:a |another |some )?(?:test|quiz|questions))(?:\s+(?:on |of |about |in )?([^?¿\d]{0,60}?))?[\s?!.]*$", re.I)


def contestar(texto, t, escribir=None):
    """(respuesta en HTML, botones o None). `escribir`: para avisar de que está pensando."""
    nucleo.refrescar_curso()               # el bot vive semanas: el 26 ene cambia el cuatrimestre
    dicho = (texto or "").strip()          # tal cual lo ha escrito: así se le pasa a Claude y así se guarda
    texto = dicho.lstrip("¿").strip()
    if not texto or PIDE_AYUDA.match(texto):
        return AYUDA, None
    m = APUNTA.match(texto)
    if m:
        return (respuestas.apuntar(m.group(1)) if m.group(1).strip() else "What should I note down? Write it in the same message: “note buy batteries”."), None
    m = BUZON.match(texto)
    if m:
        tipo = "fallo" if m.group(1).lower() != "idea" else "idea"
        if not m.group(2).strip():
            return "Write it in the same message: “/%s the summary should come out earlier”." % {"fallo": "bug"}.get(tipo, tipo), None
        ok, info, _ = buzon.guardar(tipo, m.group(2))
        return (buzon.TIPOS[tipo][0] + " Saved. You’ll see it when you open 🐻 UrsaOS in Claude." if ok else "🙈 " + comun.e(info.capitalize())), None
    m = respuestas.DONDE.match(texto)
    if m:
        if escribir and m.group(1).strip(" ?¿!.") and not sesiones.mesa_de(m.group(1)):
            escribir()
        return respuestas.donde(m.group(1), t, conversacion.preguntar), None
    r = respuesta_escrita(texto, t)
    if r:
        return r
    if config.C["estudios"] and RECOLOCA.match(texto):
        return conversacion.recoloca(texto, t)
    m = TEST.match(texto)
    if m and (texto.startswith("/") or not m.group(1) or nucleo.asignatura_de(m.group(1))):
        return test(m.group(1), t)
    for patron, que in ATAJOS:
        if patron.match(texto):
            if que == "plazos":
                return respuestas.plazos(t)
            if que == "progreso":
                return preguntas.progreso(t.date()), None
            return {"ahora": respuestas.ahora, "hoy": respuestas.hoy, "espera": respuestas.espera, "dia": respuestas.dia, "cupo": respuestas.cupo, "estudiar": respuestas.estudiar, "proyectos": respuestas.proyectos}[que](t), None
    if texto.startswith("/"):
        return AYUDA, None
    if escribir:
        escribir()
    return conversacion.conversar(dicho, t)


def charlar(texto, t, escribir=None):
    """contestar(), y lo que no pasa por Claude (/hoy, «apunta…») también queda en la conversación."""
    r, botones = contestar(texto, t, escribir)
    ultimo = (comun.leer_json("bot-historial.json", []) or [{}])[-1]
    if not botones and r != AYUDA and not isinstance(r, Fallo) and not (isinstance(ultimo, dict) and ultimo.get("cuando") == t.isoformat()):
        conversacion.anotar(texto, comun.sin_html(r), t)
    return r, botones


def para_la_app(texto, t, en_ingles=False):
    """Lo mismo, para la app del Mac: sin HTML, y con el id del cambio en vez de los botones de Telegram."""
    r, botones = conversacion.conversar(texto, t, True) if en_ingles else charlar(texto, t)
    dato = botones[0][0]["callback_data"] if botones else ""
    if dato.startswith("c:s:"):
        ultimo = comun.leer_json("bot-historial.json", [])[-1]
        return {"texto": ultimo["yo"], "cambios": ultimo.get("cambios")}
    if dato.startswith("t:"):
        return {"texto": "You’ll find the test in Review, with its buttons.", "ir": "repaso"}
    if isinstance(r, Fallo):              # la app no tiene /ahora ni /hoy: ahí sobra la segunda frase
        return {"texto": re.split(r"(?<=\.) (?:Try|/)", r)[0], "fallo": r.que}
    return {"texto": comun.sin_html(r)}


# ---------------------------------------------------------------------------- el empujón (idea 8; apagado hasta que él diga)


# ---------------------------------------------------------------------------- «¿hacemos un test?»


# ---------------------------------------------------------------------------- Telegram


def pulsado(q):
    """Un botón. Los ✓ solo si están encendidos, y solo sobre una fila que siga igual (la huella)."""
    dato, aviso = str(q.get("data") or ""), ""
    if dato[:2] in ("t:", "v:"):
        return pulsado_test_o_voz(q, dato)
    if re.fullmatch(r"c:[sndo]:[0-9a-f]{10}(\.[0-9a-f]{10}){0,%d}" % (cambios.A_LA_VEZ - 1), dato):
        return pulsado_cambio(q, dato[2], dato[4:])
    m = re.fullmatch(r"([hu]):([rt]):([0-9a-f]{12})", dato)
    if dato.startswith("e:"):
        aviso = {"voy": "Let’s go! Just 10 minutes 💪", "ya": "Good for you! I’ll leave you to it 🙌",
                 "no": "OK, no problem 💛 With /reschedule I’ll find you another time."}.get(dato[2:], "")
    elif m and comun.opciones()["marcar"]:
        import hecho
        fichero = {"r": "recordatorios", "t": "tareas"}[m.group(2)]
        ok, r = (hecho.marcar if m.group(1) == "h" else hecho.deshacer)(fichero, m.group(3))
        aviso = ("Done ✅" if m.group(1) == "h" else "Undone") if ok else str(r.get("info", "I couldn’t"))
        if ok and m.group(1) == "h":
            comun.mandar("✅ %s" % comun.e(r["titulo"]), [[{"text": "Undo", "callback_data": "u:%s:%s" % (m.group(2), r["id"])}]])
    else:
        aviso = "That button is switched off"
    telegram.api("answerCallbackQuery", {"callback_query_id": q["id"], "text": aviso[:190]})
    if dato == "e:voy":
        quitar_botones(q)
        comun.mandar(respuestas.estudiar(nucleo.ahora()))          # qué toca y dónde: se estudia en Claude, no aquí


def quitar_botones(q):
    """Los botones usados se quitan: que no se conteste dos veces ni se apunte dos veces."""
    m = q.get("message") or {}
    if m.get("message_id"):
        try:
            telegram.api("editMessageReplyMarkup", {"chat_id": telegram.chat_id(), "message_id": m["message_id"], "reply_markup": {"inline_keyboard": []}})
        except (telegram.ErrorTelegram, OSError):
            pass


def pulsado_cambio(q, que, ids):
    """El «Sí», el «No» y el «Deshacer» de lo que le he propuesto (uno o varios)."""
    telegram.api("answerCallbackQuery", {"callback_query_id": q["id"]})      # ya: el calendario tarda un par de segundos
    if que == "o":                       # «Otro rato»: esos no, y busca más
        quitar_botones(q)
        r, b = conversacion.recoloca("Another session", nucleo.ahora(), True)
        return comun.mandar(r, b)
    rs = cambios.varios(ids, {"s": "si", "n": "no", "d": "deshacer"}[que], nucleo.ahora(), "Telegram")
    quitar_botones(q)
    bien = [c["id"] for c, ok, _ in rs if ok]
    L = list(dict.fromkeys(info for _, _, info in rs)) if que != "s" else ["%s%s" % (info, "\n" + c["texto"] if ok or len(rs) > 1 else "") for c, ok, info in rs]
    comun.mandar(html.escape("\n".join(L)), [[{"text": "Undo", "callback_data": "c:d:" + ".".join(bien)}]] if bien and que == "s" else None)


def pulsado_test_o_voz(q, dato):
    """t:r:<id>:<n> responde · t:s:<id>:<n> sigue · t:x:<id> está mal · t:o:<asig> otro test · t:f fin · t:l luego · t:n hoy no · v:a|c:<id> la nota de voz."""
    t, p, sale = nucleo.ahora(), dato.split(":"), None
    nucleo.refrescar_curso()
    telegram.api("answerCallbackQuery", {"callback_query_id": q["id"]})      # ya: si no, el botón se queda pensando
    if p[0] == "t" and p[1] in ("r", "s", "x") and len(p) == 4 and p[3].isdigit():
        n = int(p[3])
        sale = preguntas.responder(p[2], n, t.date()) if p[1] == "r" else preguntas.seguir(p[2], 3 if p[1] == "x" else n, t.date())
    elif p[1] == "o" and len(p) == 3 and p[2] in nucleo.ASIGNATURAS:
        propone.ha_contestado(t)
        sale = test(p[2], t)
    elif p[1] == "l":
        sale = ("OK, I’ll tell you in a couple of hours 🕓" if propone.ha_contestado(t, luego=True) else "OK, tomorrow’s another day 💛", None)
    elif p[1] == "n":
        propone.ha_contestado(t)
        sale = ("OK, not today 💛 If you change your mind, /test.", None)
    elif p[1] == "f":
        sale = ("Well done! On to the next thing 🙌", None)
    elif p[0] == "v" and len(p) == 3:
        if p[1] == "c":
            telegram.api("sendChatAction", {"chat_id": telegram.chat_id(), "action": "typing"})
        dicho = next((x["texto"] for x in comun.leer_json("bot-voz.json", []) if x.get("id") == p[2]), None)
        sale = (("I don’t have that voice message any more 🙈 Send it to me again.", None) if not dicho else (respuestas.apuntar(dicho), None) if p[1] == "a"
                else conversacion.conversar(dicho, t))
    quitar_botones(q)
    if sale:
        comun.mandar(*sale)


def atender(u, yo):
    """Un aviso de Telegram. Solo su chat privado; a cualquier otro, ni contestar ni apuntar qué dice."""
    q = u.get("callback_query")
    if q:
        if (q.get("from") or {}).get("id") == yo and ((q.get("message") or {}).get("chat") or {}).get("id") == yo:
            pulsado(q)
        return
    m = u.get("message") or {}
    if (m.get("chat") or {}).get("id") != yo or (m.get("from") or {}).get("id") != yo or (m.get("chat") or {}).get("type") != "private":
        return
    def escribir():
        try:
            telegram.api("sendChatAction", {"chat_id": yo, "action": "typing"})
        except (telegram.ErrorTelegram, OSError):
            pass                                  # solo es el «escribiendo…»: sin él se contesta igual
    voz = m.get("voice") or m.get("audio")
    if voz:
        comun.mandar(*nota_de_voz(voz, nucleo.ahora(), escribir))
        return
    if not m.get("text"):
        comun.mandar("For now I understand text and voice messages 🙈")
        return
    texto, botones = charlar(m["text"], nucleo.ahora(), escribir)
    comun.mandar(texto, botones)


_suyos = None


def version():
    """La hora de los ficheros que usa: si cambian (un arreglo), el bot sale y el motor lo arranca con lo nuevo."""
    global _suyos
    # Los que ha cargado de aquí, los que sean: escritos a mano se quedaban fuera los nuevos (24 dic: camino, buzon y organizador)
    _suyos = _suyos or sorted({os.path.realpath(f) for f in [getattr(x, "__file__", None) for x in list(sys.modules.values())] if f and os.path.realpath(f).startswith(os.path.realpath(comun.URSA) + os.sep)})
    fs = _suyos + [config.FICHERO, os.path.join(comun.URSA, "panel", "servidor.py"), os.path.join(comun.URSA, "panel", "hecho.py")]
    return [os.path.getmtime(f) for f in fs if os.path.exists(f)]


MENU = [("now", "One thing, the next one"), ("today", "Your day"), ("study", "Where to start"), ("reschedule", "Room for what didn’t get done"), ("test", "3 exam questions"),
        ("progress", "What you’ve already got"), ("deadlines", "What’s due"),
        ("waiting", "Which sessions need you"), ("projects", "Where you left off"), ("where", "Who to ask for what"), ("day", "How long you’ve been at it today"), ("quota", "How much Claude you have left"), ("idea", "An idea for UrsaOS"), ("bug", "Something that’s not working"), ("help", "Everything I can do")]
if not config.C["estudios"]:
    MENU = [m for m in MENU if m[0] not in ("study", "reschedule", "test", "progress")]


def poner_menu():
    """La lista que sale en Telegram al escribir «/»."""
    try:
        telegram.api("setMyCommands", {"commands": [{"command": c, "description": d} for c, d in MENU]})
    except (telegram.ErrorTelegram, OSError) as ex:
        comun.log("menu: %s" % str(ex)[:100])


def escuchar():
    yo = telegram.chat_id()
    poner_menu()
    comun.log("escuchando")
    mia = version()
    fallos, ultimo, ultimo_test = 0, 0, 0
    while True:
        if version() != mia:
            comun.log("there’s new code: starting again")
            return
        try:
            if comun.opciones()["empujon"] and time.time() - ultimo > 240:
                ultimo = time.time()
                propone.empujon(nucleo.ahora())
        except Exception as ex:
            comun.log("nudge: %s: %s" % (type(ex).__name__, ex))
        try:
            if comun.opciones()["test"] and time.time() - ultimo_test > 240:
                ultimo_test = time.time()
                propone.proponer_test(nucleo.ahora())
        except Exception as ex:
            comun.log("offering the test: %s: %s" % (type(ex).__name__, ex))
        try:
            ups = telegram.api("getUpdates", {"offset": leer_offset(), "timeout": ESPERA,
                                              "allowed_updates": ["message", "callback_query"]}, timeout=ESPERA + 15)
            if fallos:
                comun.log("back online")
            fallos = 0
        except (telegram.ErrorTelegram, OSError, ValueError) as ex:
            fallos += 1
            if "conflict" in str(ex).lower() and fallos == 1:
                comun.log("another program is reading this bot’s messages (Claude’s Telegram plugin?)")
            if fallos == 3:         # uno suelto es normal (el Mac al despertar): no llena el registro
                comun.log("no Telegram: %s" % str(ex)[:150])
            time.sleep(min(300, 5 * 2 ** min(fallos, 6)))
            continue
        for u in ups:
            # Antes de atenderlo: si algo revienta a medias, no se repite (ni una captura doble ni un bucle)
            try:
                guardar_offset(u["update_id"] + 1)
            except telegram.ErrorTelegram as ex:
                comun.log(str(ex))
                time.sleep(60)
                break
            try:
                atender(u, yo)
            except Exception as ex:
                comun.log("handling a message: %s: %s" % (type(ex).__name__, str(ex)[:150]))
                try:
                    comun.mandar("⚠️ Something failed on the Mac with that message. Try again.")
                except Exception:
                    pass


def leer_offset():
    return telegram.leer_estado().get("offset", 0)


def guardar_offset(n):
    d = telegram.leer_estado()
    if not d.get("chat_id"):
        raise telegram.ErrorTelegram("telegram.json can’t be read: I’m not overwriting it")
    d["offset"] = n
    telegram.guardar_estado(d)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--probar":
        r, b = contestar(sys.argv[2], nucleo.ahora())
        print(html.unescape(re.sub(r"<[^>]+>", "", r)))
        if b:
            print("botones:", [x["text"] for f in b for x in f])
    elif sys.argv[1:] in (["--app"], ["--app", "--ingles"]):           # el panel, para la app: la pregunta entra por stdin (así no sale en la lista de procesos)
        print(json.dumps(para_la_app(sys.stdin.read(), nucleo.ahora(), "--ingles" in sys.argv), ensure_ascii=False))
    elif len(sys.argv) == 1:
        try:
            escuchar()
        except telegram.ErrorTelegram as ex:
            comun.log("it won’t start: %s" % ex)
            time.sleep(60)          # el motor lo vuelve a levantar: que no sea cada segundo
            sys.exit(1)
    else:
        print(__doc__)
        sys.exit(2)
