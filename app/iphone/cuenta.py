#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
cuenta.py — lo que instalar.command necesita saber para firmar (24 dic 2026). No ve contraseñas ni entra en ninguna cuenta: solo lee qué equipos
apunta Xcode en sus preferencias y qué aparatos hay emparejados.

  cuenta.py                                        → el identificador del equipo. Si no hay, sale con: 1, sin cuenta en Xcode; 2, le falta la firma; 3, Apple no se la acepta
  cuenta.py --iphone                               → id|nombre|modo desarrollador, del iPhone emparejado
  cuenta.py --apuntar PERFIL SALIDA NOMBRE APP     → apunta hasta cuándo vale lo instalado
"""
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timezone

ESTADO = os.environ.get("URSA_ESTADO", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "estado"))


def equipos(x):
    """Todos los {teamID: …} que haya, estén donde estén: Xcode ha cambiado de sitio y de nombre esta lista entre versiones."""
    out = []
    if isinstance(x, dict):
        if re.fullmatch(r"[A-Z0-9]{10}", str(x.get("teamID") or "")):
            out.append((bool(x.get("isFreeProvisioningTeam")), x["teamID"]))
        for v in x.values():
            out += equipos(v)
    elif isinstance(x, (list, tuple)):
        for v in x:
            out += equipos(v)
    return out


def preferencias():
    r = subprocess.run(["defaults", "export", "com.apple.dt.Xcode", "-"], capture_output=True)
    try:
        return plistlib.loads(r.stdout)
    except Exception:       # noqa: BLE001 — sin preferencias, no hay cuenta
        return {}


def vetados():
    """Los equipos cuya firma ha rechazado ya el iPhone. Los apunta instalar.command: Apple bloquea algunas cuentas gratis usadas con AltStore."""
    try:
        with open(os.path.join(ESTADO, "iphone-vetados.txt"), encoding="utf-8") as f:
            return set(f.read().split())
    except OSError:
        return set()


def que_falta(d, no):
    """Por qué no hay con qué firmar: 1, ninguna cuenta; 2, a alguna le falta la firma; 3, a las que hay no se la acepta Apple."""
    n = sum(len(x) for x in d.get("DVTDeveloperAccountManagerAppleIDLists", {}).values())
    return 1 if not n else 3 if len({t for _, t in equipos(d)} & no) >= n else 2


def del_certificado(pem, no=()):
    """El equipo del primer certificado de desarrollo que no haya caducado: es su «OU»."""
    for c in re.findall(r"-----BEGIN CERTIFICATE-----.+?-----END CERTIFICATE-----", pem, re.S):
        r = subprocess.run(["/usr/bin/openssl", "x509", "-noout", "-subject", "-nameopt", "multiline", "-checkend", "0"], input=c, capture_output=True, text=True)
        m = re.search(r"organizationalUnitName\s*=\s*([A-Z0-9]{10})\s*$", r.stdout, re.M)
        if m and r.returncode == 0 and m.group(1) not in no:
            return m.group(1)
    return ""


def equipo():
    """El que Xcode apunta en sus preferencias. Con una cuenta recién puesta tarda en apuntarlo, y entonces vale el del certificado (26 dic)."""
    if os.environ.get("URSA_EQUIPO"):
        return os.environ["URSA_EQUIPO"]
    no = vetados()
    e = [t for _, t in sorted(equipos({k: v for k, v in preferencias().items() if "ProvisioningTeam" in k})) if t not in no]      # primero la de pago, si la hay
    return e[0] if e else del_certificado(subprocess.run(["security", "find-certificate", "-a", "-c", "Apple Development", "-p"], capture_output=True, text=True).stdout, no)


def elegir(d):
    """El iPhone de verdad (los simuladores también salen en la lista); mejor si está conectado."""
    l = []
    for x in d.get("result", {}).get("devices", []):
        c, p, h = x.get("connectionProperties", {}), x.get("deviceProperties", {}), x.get("hardwareProperties", {})
        if h.get("platform") == "iOS" and h.get("deviceType", "iPhone") == "iPhone" and c.get("pairingState") == "paired" and c.get("transportType") != "sameMachine":
            l.append(({"wired": 0, "localNetwork": 1}.get(c.get("transportType"), 2), h.get("udid") or x.get("identifier"), re.sub(r"[|\n]", " ", p.get("name") or "iPhone"), p.get("developerModeStatus") or "?"))
    return "%s|%s|%s" % sorted(l)[0][1:] if l else ""


def iphone():
    with tempfile.TemporaryDirectory() as t:
        f = os.path.join(t, "a.json")
        subprocess.run(["xcrun", "devicectl", "list", "devices", "--json-output", f], capture_output=True, timeout=60)
        try:
            with open(f, encoding="utf-8") as g:
                return elegir(json.load(g))
        except (OSError, ValueError):
            return ""


def apuntar(perfil, salida, nombre, app):
    d = plistlib.loads(subprocess.run(["security", "cms", "-D", "-i", perfil], capture_output=True).stdout)
    caduca = d["ExpirationDate"].replace(tzinfo=timezone.utc).astimezone()
    with open(salida, "w", encoding="utf-8") as f:
        json.dump({"aparato": nombre, "app": app, "instalada": datetime.now().strftime("%Y-%m-%d %H:%M"), "caduca": caduca.strftime("%Y-%m-%d %H:%M")}, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["--apuntar"] and len(a) == 5:
        apuntar(*a[1:])
        sys.exit(0)
    s = iphone() if a == ["--iphone"] else equipo()
    if s:
        print(s)
    sys.exit(0 if s else 1 if a else que_falta(preferencias(), vetados()))
