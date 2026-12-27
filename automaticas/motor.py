#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
motor.py — lo que hace funcionar UrsaOS por dentro: enciende el panel y el bot, y lanza cada tarea a su hora (25 dic 2026).

Lo arranca la app y se apaga con ella.

  python3 motor.py --padre PID      → en marcha, mientras viva ese proceso (la app)
  python3 motor.py                  → lo mismo, suelto: hasta que lo paren
  python3 motor.py --piezas         → qué lleva, si está encendido y cuándo le toca, en JSON. Solo mira
  python3 motor.py --poner PIEZA si|no

Qué está encendido: estado/motor.json. Cómo va: estado/motor-va.json. Una tarea a la que se le pasó la hora (el Mac dormido, la app cerrada) se
hace al volver, si aún sirve.
"""
import fcntl
import json
import os
import signal
import subprocess
import sys
import threading
import time
from datetime import datetime, timedelta

AQUI = os.path.dirname(os.path.abspath(__file__))
URSA = os.path.dirname(AQUI)
ESTADO = os.environ.get("URSA_ESTADO") or os.path.join(URSA, "estado")
ABRIR = os.environ.get("URSA_OPEN") or "/usr/bin/open"
PYTHON = "/usr/bin/python3"
CONFIG, VA, HORAS = (os.path.join(ESTADO, f) for f in ("motor.json", "motor-va.json", "motor-horas.json"))
OTRA_VEZ = 75            # con lo que sale quien quiere que lo vuelvan a arrancar: ha cambiado su código
TODOS, DOMINGO = None, 6


class Pieza:
    """`horas`: [(día de la semana o TODOS, hora, minuto)], None si está siempre en marcha, o un número: cada tantos minutos.
    `sirve`: cuánto después de su hora aún merece la pena hacerla."""

    def __init__(self, id, nombre, que, programa, horas=None, sirve=timedelta(minutes=4), cuando="siempre"):
        self.id, self.nombre, self.que, self.programa, self.horas, self.sirve, self.cuando = id, nombre, que, programa, horas, sirve, cuando

    @property
    def fichero(self):
        return os.path.join(URSA, self.programa[0])

    def orden(self):
        return [PYTHON if self.fichero.endswith(".py") else "/bin/zsh", self.fichero] + self.programa[1:]

    def tocaba(self, t):
        """La última hora que le tocaba hasta `t`."""
        if isinstance(self.horas, int):
            return t.replace(minute=t.minute - t.minute % self.horas, second=0, microsecond=0)
        return max(x for x in self._de(t, -8, 1) if x <= t)

    def toca(self, t):
        """La próxima."""
        if isinstance(self.horas, int):
            return self.tocaba(t) + timedelta(minutes=self.horas)
        return min(x for x in self._de(t, 0, 9) if x > t)

    def _de(self, t, desde, hasta):
        for n in range(desde, hasta):
            d = t.date() + timedelta(days=n)
            for dia, h, m in self.horas:
                if dia is TODOS or dia == d.weekday():
                    yield datetime(d.year, d.month, d.day, h, m)


PIEZAS = [
    Pieza("panel", "El día", "Calcula lo que ves en la app. Sin él, no hay nada que enseñar", ["panel/servidor.py"]),
    Pieza("bot", "Telegram", "Contesta cuando le escribes al bot", ["automaticas/ursaos-bot"]),
    Pieza("resumen", "Resumen de la mañana", "Tu día, por Telegram, antes de salir de casa", ["automaticas/resumen.sh"], 5, cuando="por la mañana"),
    Pieza("borrador", "Ordenar mañana", "Claude deja preparado el día siguiente", ["automaticas/borrador-manana.sh"], [(TODOS, 22, 30)], timedelta(hours=12), "a las 22:30"),
    Pieza("correo", "Correo", "El Gmail que tengas conectado en Claude. Avisa solo si hay algo que importe", ["automaticas/correo.sh"], [(TODOS, 9, 5), (TODOS, 15, 30), (TODOS, 20, 0)], timedelta(hours=6),
          "a las 9:05, 15:30 y 20:00"),
    Pieza("revision", "Revisión de la semana", "La deja preparada para hacerla contigo", ["automaticas/revision-semanal.sh"], [(DOMINGO, 20, 0)], timedelta(hours=24),
          "los domingos a las 20:00"),
    Pieza("latido", "Comprobar que todo va", "Y avisar si algo se ha roto", ["automaticas/latido.sh"], [(TODOS, 9, 15)], timedelta(hours=10), "a las 9:15"),
]


def piezas():
    """Las que hay en esta carpeta y le sirven a quien la usa: la revisión de la semana la sabe hacer la skill de un organizador, si la tiene."""
    return [p for p in PIEZAS if os.path.exists(p.fichero) and (p.id != "revision" or os.path.exists(_organizador(".claude", "skills", "organizar", "6-revision-semanal.md")))]


def _organizador(*mas):
    sys.path.insert(0, os.path.join(URSA, "panel"))
    try:
        import config
        return config.en("organizador", *mas)
    except ImportError:
        return ""


# ---------------------------------------------------------------------------- qué está encendido

def lee(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def guarda(ruta, d):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    tmp = "%s.%d.tmp" % (ruta, os.getpid())
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, indent=1)
    os.replace(tmp, ruta)


def dentro():
    """¿Está puesto? Lo dice el instalador, y lo quita «instalar.py --quitar»."""
    return lee(CONFIG).get("dentro") is True


def encendidas():
    l = lee(CONFIG).get("encendidas")
    return {x for x in l if isinstance(x, str)} if isinstance(l, list) else {"panel"}


def configurar(si, cuales):
    """`cuales`, en el orden de siempre. El panel, siempre: es quien lo calcula todo."""
    guarda(CONFIG, {"dentro": si, "encendidas": [p.id for p in PIEZAS if p.id in cuales or p.id == "panel"]})


def poner(id, si):
    if id not in {p.id for p in piezas()}:
        return {"ok": False, "info": "No sé qué es «%s»" % id}
    if id == "panel" and not si:
        return {"ok": False, "info": "Sin eso la app no tiene nada que enseñar"}
    configurar(dentro(), encendidas() | {id} if si else encendidas() - {id})
    return {"ok": True, "info": ""}


def falta(id):
    """Lo que hay que poner antes de encenderla. "" si nada."""
    if id in ("bot", "resumen") and not lee(os.path.join(ESTADO, "telegram.json")).get("chat_id"):
        return "Antes, crea tu bot de Telegram: docs/telegram.md"
    return ""


def lista(t=None):
    """Para Ajustes: cada pieza, si está encendida, si va y cuándo le toca."""
    t, va, si = t or datetime.now(), lee(VA), encendidas()
    vivo, otras = _vive(va.get("pid")), lee(HORAS).get("otra_vez") or {}
    out = []
    for p in piezas():
        s = (va.get("piezas") or {}).get(p.id) or {}
        en = dentro() and p.id in si
        otra = _hora((otras.get(p.id) or [""])[0])
        cuando = p.cuando + (". Se quedó sin cupo de Claude: lo repite a la%s %d:%02d" % ("" if otra.hour == 1 else "s", otra.hour, otra.minute)
                             if otra and en and vivo else "")
        out.append({"id": p.id, "nombre": p.nombre, "que": p.que, "cuando": cuando, "encendida": en, "fija": p.id == "panel",
                    "pid": (s.get("pid") or 0) if vivo else 0, "fallo": s.get("fallo", "") if vivo else "", "falta": falta(p.id),
                    "proxima": p.toca(t).strftime("%Y-%m-%d %H:%M") if isinstance(p.horas, list) and en else ""})
    return {"dentro": dentro(), "vivo": vivo, "piezas": out}


def _vive(pid):
    try:
        return int(pid) > 0 and os.kill(int(pid), 0) is None      # el 0 no es nadie: para kill es «todo mi grupo», y diría que sí
    except (OSError, TypeError, ValueError):
        return False


# ---------------------------------------------------------------------------- en marcha

def log(texto, quien="motor"):
    try:
        with open(os.path.join(ESTADO, "automaticas.log"), "a", encoding="utf-8") as f:
            f.write("%s [%s] %s\n" % (datetime.now().strftime("%Y-%m-%d %H:%M:%S"), quien, texto))
    except OSError:
        pass


def restos():
    """Si al motor de antes lo mataron de golpe, lo suyo sigue vivo y serían dos bots. Solo los que siguen siendo lo que se apuntó."""
    for p in piezas():
        pid = ((lee(VA).get("piezas") or {}).get(p.id) or {}).get("pid")
        if not isinstance(pid, int) or not _vive(pid):
            continue
        if p.fichero in subprocess.run(["/bin/ps", "-o", "command=", "-p", str(pid)], capture_output=True, text=True).stdout:
            log("quedaba %s de antes: lo paro" % p.id)
            for señal in (signal.SIGTERM, signal.SIGKILL):
                try:
                    os.killpg(pid, señal)
                except OSError:
                    break
                fin = time.time() + 3
                while _vive(pid) and time.time() < fin:
                    time.sleep(0.05)


class Motor:
    def __init__(self, padre=0):
        self.padre, self.parar = padre, threading.Event()
        self.van, self.nacio, self.espera, self.fallos, self.dice = {}, {}, {}, {}, {}
        h = lee(HORAS)
        medias, otras = h.pop("a_medias", None), h.pop("otra_vez", None)
        # Las que se quedaron sin cupo de Claude: {id: (cuándo se repite, cuántas van)}
        self.otras = {k: (_hora(v[0]), int(v[1])) for k, v in otras.items() if _hora(v[0])} if isinstance(otras, dict) else {}
        self.horas = {k: _hora(v) for k, v in h.items()}
        # Lo que estaba a medias cuando se cerró la app vuelve a tocar: el latido del 26 dic se perdió así hasta el día siguiente
        self.horas.update({k: _hora(v) for k, v in medias.items()} if isinstance(medias, dict) else {})
        self.a_medias, self.antes = {}, None

    # -- cada proceso, en su grupo: al pararlo se van también los que haya abierto él (Claude, osascript…)
    def arranca(self, p):
        os.makedirs(os.path.join(URSA, "panel", "cache"), exist_ok=True)
        ruta = os.path.join(URSA, "panel", "cache", "servidor.log") if p.id == "panel" else os.path.join(ESTADO, "automaticas.log")
        self.deja_dicho(p)                                # por si quedó de una que se cortó
        try:
            with open(ruta, "ab") as f:
                self.van[p.id] = subprocess.Popen([PYTHON, os.path.join(AQUI, "lanzar.py")] + p.orden(), stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, cwd=URSA,
                                                  env=dict(os.environ, URSA_MOTOR="1", URSA_OTRA_VEZ=str(self.otras.get(p.id, (None, 0))[1])),
                                                  start_new_session=True)
        except OSError as e:
            log("no puedo arrancar %s: %s" % (p.id, e))
            self.espera[p.id] = time.time() + 300
            return
        self.nacio[p.id] = time.time()

    def apaga(self, ids, tope=4):
        for señal in (signal.SIGTERM, signal.SIGKILL):
            for i in ids:
                if i in self.van and self.van[i].poll() is None:
                    try:
                        os.killpg(self.van[i].pid, señal)
                    except OSError:
                        pass
            fin = time.time() + tope
            while time.time() < fin and any(self.van[i].poll() is None for i in ids if i in self.van):
                time.sleep(0.05)
        for i in ids:
            self.van.pop(i, None)

    def recoge(self):
        """Los que han acabado. Uno de los que están siempre, vuelve: enseguida si lo pide él, y cada vez más tarde si se cae nada más empezar."""
        for p in piezas():
            if p.id not in self.van or self.van[p.id].poll() is None:
                continue
            c, vivio = self.van.pop(p.id).returncode, time.time() - self.nacio[p.id]
            if p.horas is not None:
                medias, (antes, n), cuando = self.a_medias.pop(p.id, None), self.otras.pop(p.id, (None, 0)), self.deja_dicho(p)
                if cuando:
                    self.otras[p.id] = (cuando, n + 1)
                if medias or antes or cuando:
                    self.guarda_horas()
                continue
            if c == OTRA_VEZ or vivio > 60:
                self.fallos[p.id], self.espera[p.id] = 0, 0
                self.dice.pop(p.id, None)
            else:
                n = self.fallos[p.id] = self.fallos.get(p.id, 0) + 1
                self.espera[p.id] = time.time() + min(300, 5 * 2 ** (n - 1))
                if n in (1, 5):
                    log("%s se ha parado nada más empezar (salió con %s, van %d)" % (p.id, c, n))
                if n >= 3:
                    self.dice[p.id] = "No consigue arrancar"

    def deja_dicho(self, p):
        """Sin cupo de Claude, la tarea deja escrito cuándo se puede repetir (lib.sh, `sin_cupo`). Se lee una vez."""
        f = os.path.join(ESTADO, "otra-vez-%s.txt" % p.id)
        try:
            with open(f, encoding="utf-8") as x:
                cuando = _hora(x.read().strip())
            os.remove(f)
            return cuando
        except (OSError, ValueError):
            return None

    def vuelta(self, t):
        si = encendidas()
        self.recoge()
        sobran = [i for i in self.van if i not in si]
        if sobran:
            self.apaga(sobran)
        for p in piezas():
            if p.id not in si or p.id in self.van:
                continue
            if p.horas is None:
                if time.time() >= self.espera.get(p.id, 0):
                    self.arranca(p)
                continue
            tocaba, ultima = p.tocaba(t), self.horas.get(p.id)
            if ultima is None or ultima > t:              # recién encendida (o han cambiado la hora del Mac): a esperar a la próxima
                self.apunta(p, tocaba)
            elif tocaba > ultima:
                sirve = t - tocaba < p.sirve
                self.a_medias.pop(p.id, None)
                self.otras.pop(p.id, None)                # la de ahora ya lo cubre
                if sirve:
                    self.a_medias[p.id] = ultima
                self.apunta(p, tocaba)
                if sirve:
                    self.arranca(p)
            elif p.id in self.otras and t >= self.otras[p.id][0]:
                if t - tocaba < p.sirve:
                    self.arranca(p)
                else:
                    log("falló: Claude no tenía cupo, y cuando volvió ya era tarde para hacerlo", p.id)
                    del self.otras[p.id]
                    self.guarda_horas()
        for i in [i for i in self.horas if i not in si]:   # apagada: al volver a encenderla no recupera lo de estos días
            del self.horas[i]
            self.a_medias.pop(i, None)
            self.otras.pop(i, None)
        self.cuenta()

    def apunta(self, p, cuando):
        self.horas[p.id] = cuando
        self.guarda_horas()

    def guarda_horas(self):
        dice = lambda v: v.strftime("%Y-%m-%d %H:%M")      # noqa: E731
        d = {k: dice(v) for k, v in self.horas.items()}
        if self.a_medias:
            d["a_medias"] = {k: dice(v) for k, v in self.a_medias.items()}
        if self.otras:
            d["otra_vez"] = {k: [dice(v), n] for k, (v, n) in self.otras.items()}
        guarda(HORAS, d)

    def cuenta(self):
        d = {"pid": os.getpid(), "piezas": {i: {"pid": x.pid, "desde": datetime.fromtimestamp(self.nacio[i]).strftime("%Y-%m-%d %H:%M:%S")} for i, x in self.van.items()}}
        for i, dice in self.dice.items():
            d["piezas"].setdefault(i, {})["fallo"] = dice
        if d != self.antes:
            self.antes = d
            guarda(VA, d)

    def huerfano(self):
        return bool(self.padre) and os.getppid() != self.padre

    def anda(self, cada=2):
        mio = vista = _version()
        while not self.parar.is_set():
            if self.huerfano():
                return self._se_ha_ido_la_app()
            if not dentro() and self.padre:                # lo han quitado mientras corría (instalar.py --quitar)
                return 0
            self.vuelta(datetime.now())
            v = _version()
            if v != mio and v == vista and not any(p.id in self.van for p in piezas() if p.horas is not None):       # código nuevo, quieto y sin nada a medias
                if _compila():
                    log("hay código nuevo: vuelvo a arrancar")
                    return OTRA_VEZ
                mio = v
            vista = v
            self.parar.wait(cada)
        return 0

    def _se_ha_ido_la_app(self):
        """Si la cierra él, avisa antes (SIGTERM). Si no ha avisado, se ha caído: se abre otra vez, pero no en bucle."""
        app, antes = os.environ.get("URSA_REABRIR", ""), lee(os.path.join(ESTADO, "motor-caida.json")).get("cuando", 0)
        if app and dentro() and time.time() - antes > 600:
            guarda(os.path.join(ESTADO, "motor-caida.json"), {"cuando": time.time()})
            log("la app se ha cerrado sola: la vuelvo a abrir")
            self.apaga(list(self.van))
            subprocess.run([ABRIR, app], capture_output=True)
        return 0


def _hora(s):
    try:
        return datetime.strptime(s, "%Y-%m-%d %H:%M")
    except (TypeError, ValueError):
        return None


def _version():
    try:
        return os.path.getmtime(os.path.abspath(__file__))
    except OSError:
        return 0


def _compila():
    try:
        with open(os.path.abspath(__file__), encoding="utf-8") as f:
            compile(f.read(), "motor.py", "exec")
        return True
    except (OSError, SyntaxError, ValueError):
        return False


def main(a):
    if a == ["--piezas"]:
        print(json.dumps(lista(), ensure_ascii=False))
        return 0
    if len(a) == 3 and a[0] == "--poner" and a[2] in ("si", "no"):
        r = poner(a[1], a[2] == "si")
        print(json.dumps(r, ensure_ascii=False))
        return 0 if r["ok"] else 1
    if a and not (len(a) == 2 and a[0] == "--padre" and a[1].isdigit()):
        print(__doc__)
        return 2
    m = Motor(int(a[1]) if a else 0)
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):      # lo primero: si lo paran nada más empezar, que recoja igual
        signal.signal(s, lambda *_: m.parar.set())
    os.makedirs(ESTADO, exist_ok=True)
    cerrojo = open(os.path.join(ESTADO, ".motor.lock"), "a")
    fin = time.time() + 12                                # el de antes puede estar recogiendo
    while True:
        try:
            fcntl.flock(cerrojo, fcntl.LOCK_EX | fcntl.LOCK_NB)
            break
        except OSError:
            if time.time() > fin:
                log("ya hay otro motor en marcha")
                return 3 if a else 0
            time.sleep(0.3)
    restos()
    log("en marcha")
    try:
        c = m.anda()
    finally:
        m.apaga(list(m.van))
        guarda(VA, {"pid": 0, "piezas": {}})
    log("parado")
    return c


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
