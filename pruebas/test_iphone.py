# -*- coding: utf-8 -*-
"""
Pruebas de lo que hace falta para el iPhone (24 dic 2026): con qué cuenta se firma, qué aparato se elige, el proyecto de Xcode que se escribe solo,
y lo que no sale nunca del Mac. Lo cifrado lo prueba la app (UrsaOS --pruebas y --pruebas-cartero).
"""
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "pruebas"), os.path.join(RAIZ, "app", "iphone")]
import test_cambios as tc     # noqa: E402,F401  (deja puesta la configuración de Ada y las rutas)
import cuenta     # noqa: E402
import proyecto   # noqa: E402
import rutas   # noqa: E402


def aparato(nombre, via, dev="enabled", par="paired", plataforma="iOS"):
    return {"identifier": nombre, "connectionProperties": {"pairingState": par, "transportType": via}, "deviceProperties": {"name": nombre, "developerModeStatus": dev}, "hardwareProperties": {"platform": plataforma, "udid": "U-" + nombre}}


class Cuenta(unittest.TestCase):
    def test_los_equipos_esten_donde_esten(self):
        d = {"IDEProvisioningTeamByIdentifier": {"X-1": [{"teamID": "AAAAAAAAAA", "isFreeProvisioningTeam": True}, {"teamID": "BBBBBBBBBB", "isFreeProvisioningTeam": False}]}}
        self.assertEqual(sorted(cuenta.equipos(d))[0], (False, "BBBBBBBBBB"))          # la de pago, si la hay
        self.assertEqual(cuenta.equipos({"IDEProvisioningTeams": {"ada@example.com": [{"teamID": "CCCCCCCCCC", "isFreeProvisioningTeam": 1}]}}), [(True, "CCCCCCCCCC")])
        self.assertEqual(cuenta.equipos({"a": [{"teamID": "corto"}], "b": None}), [])

    def test_con_la_cuenta_recien_puesta_vale_el_certificado(self):
        """Xcode tarda en apuntar el equipo de una cuenta nueva (26 dic, la primera vez que se puso en un iPhone)."""
        with tempfile.TemporaryDirectory() as t:
            def hace(equipo, dias):
                r = subprocess.run(["/usr/bin/openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", t + "/k", "-days", str(dias), "-subj",
                                    "/CN=Apple Development: Ada (ZZZZZZZZZZ)/OU=%s/O=Ada" % equipo], capture_output=True, text=True)
                return r.stdout
            uno, otro = hace("ADA1234567", 30), hace("BOB1234567", 30)
            self.assertEqual(cuenta.del_certificado("basura\n" + uno), "ADA1234567")
            self.assertEqual(cuenta.del_certificado(uno + otro, {"ADA1234567"}), "BOB1234567")
        self.assertEqual(cuenta.del_certificado(""), "")

    def test_se_sabe_que_falta(self):
        """Ninguna cuenta (1), le falta la firma (2) o Apple no se la acepta (3): cada una se arregla de una forma."""
        d = lambda cuentas, *equipos: {"DVTDeveloperAccountManagerAppleIDLists": {"IDE.Identifiers.Prod": [{"identifier": str(i)} for i in range(cuentas)]},      # noqa: E731
                                       "IDEProvisioningTeamByIdentifier": {t: [{"teamID": t, "isFreeProvisioningTeam": True}] for t in equipos}}
        a, b = "AAAAAAAAAA", "BBBBBBBBBB"
        for que, x, no in ((1, {}, set()), (1, d(0), {a}), (2, d(1), set()), (3, d(1, a), {a}), (2, d(2, a), {a}), (3, d(2, a, b), {a, b}), (2, d(1), {a})):
            self.assertEqual(cuenta.que_falta(x, no), que, (x, no))

    def test_la_que_apple_no_acepta_no_se_usa_mas(self):
        with tempfile.TemporaryDirectory() as t, mock.patch.object(cuenta, "ESTADO", t), \
                mock.patch.object(cuenta, "preferencias", return_value={"IDEProvisioningTeamByIdentifier": {"x": [{"teamID": e, "isFreeProvisioningTeam": True} for e in ("AAAAAAAAAA", "BBBBBBBBBB")]}}):
            self.assertEqual(cuenta.equipo(), "AAAAAAAAAA")
            with open(os.path.join(t, "iphone-vetados.txt"), "w") as f:
                f.write("AAAAAAAAAA\n")
            self.assertEqual(cuenta.equipo(), "BBBBBBBBBB")

    def test_el_iphone_de_verdad(self):
        l = lambda *a: {"result": {"devices": list(a)}}
        self.assertEqual(cuenta.elegir(l(aparato("sim", "sameMachine"), aparato("mio", "localNetwork"))), "U-mio|mio|enabled")
        self.assertEqual(cuenta.elegir(l(aparato("mio", "localNetwork"), aparato("otro", "wired", "disabled"))), "U-otro|otro|disabled")      # el del cable
        self.assertEqual(cuenta.elegir(l(aparato("x", "wired", par="unpaired"), aparato("reloj", "wired", plataforma="watchOS"))), "")
        self.assertEqual(cuenta.elegir({}), "")


class Proyecto(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp(prefix="ursa-iphone-")
        self.addCleanup(shutil.rmtree, self.d)

    def test_las_mismas_fuentes_que_construir(self):
        a, w = proyecto.fuentes()
        for x in a + w:
            self.assertTrue(os.path.exists(os.path.join(proyecto.APP, x)), x)
        self.assertIn("fuentes/nucleo/cartero.swift", a)
        self.assertIn("iphone/movil.swift", a)
        self.assertNotIn("fuentes/mac/enlazado.swift", a)       # eso es del Mac
        self.assertNotIn("fuentes/nucleo/cartero.swift", w)        # un widget no abre sobres

    def test_sale_un_proyecto_que_xcode_entiende(self):
        d, ident = proyecto.generar("ABCDE12345", carpeta="/x", salida=self.d)
        self.assertEqual(ident, "local.ursaos.movil.abcde12345")
        f = os.path.join(d, "project.pbxproj")
        r = subprocess.run(["plutil", "-convert", "xml1", "-o", "-", f], capture_output=True)
        self.assertEqual(r.returncode, 0, r.stdout[-300:])
        p = plistlib.loads(r.stdout)
        o = p["objects"]
        usados = set(re.findall(r"\b[0-9A-F]{24}\b", r.stdout.decode()))
        self.assertEqual(usados - set(o), set())            # nada apunta a algo que no está
        ids = {v["buildSettings"].get("PRODUCT_BUNDLE_IDENTIFIER") for v in o.values() if v["isa"] == "XCBuildConfiguration"} - {None}
        self.assertEqual(ids, {ident, ident + ".widgets"})
        with open(os.path.join(self.d, "preparado", "permisos.plist"), "rb") as g:
            self.assertEqual(plistlib.load(g), {"com.apple.security.application-groups": ["group." + ident]})
        with open(os.path.join(self.d, "preparado", "app.plist"), "rb") as g:
            a = plistlib.load(g)
        self.assertEqual((a["UrsaGrupo"], a["UrsaCarpeta"], a["CFBundleURLTypes"][0]["CFBundleURLSchemes"]), ("group." + ident, "/x", ["ursaos"]))


class LoQueNoSale(unittest.TestCase):
    def test_nada_privado_en_el_sobre(self):
        d = {"estado": {"generado": "x", "promesas": {"hoy": "secreta"}, "diario": {"ultima": "secreta"}, "tareas": {"lista": [{"titulo": "secreta", "de_mente": True}, {"titulo": "pan"}]},
                        "hoy_por_orden": {"lista": [{"titulo": "secreta", "de_mente": True}, {"titulo": "clase"}]}}, "charla": [{"yo": "hola"}], "clases": None}
        s = rutas.sin_lo_privado(d)
        self.assertNotIn("secreta", repr(s))
        self.assertEqual([x["titulo"] for x in s["estado"]["tareas"]["lista"] + s["estado"]["hoy_por_orden"]["lista"]], ["pan", "clase"])
        self.assertIn("promesas", d["estado"])              # el de aquí, entero


if __name__ == "__main__":
    unittest.main()
