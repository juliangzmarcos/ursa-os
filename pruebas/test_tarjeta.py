# -*- coding: utf-8 -*-
"""La tarjeta del día en el resumen de la mañana (23 dic): si falla, el texto sale igual."""
import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stderr
from datetime import datetime
from unittest import mock

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path[:0] = [os.path.join(RAIZ, "automaticas"), os.path.join(RAIZ, "panel")]
os.environ.setdefault("URSA_CONFIG", os.path.join(RAIZ, "pruebas", "ursaos.json"))      # la de Ada, no la de este Mac
import resumen    # noqa: E402
import telegram   # noqa: E402

T = datetime(2026, 12, 24, 9, 30)


class Tarjeta(unittest.TestCase):
    def manda(self, texto="<b>Hola</b>", **k):
        salido = []
        with mock.patch.object(resumen, "texto", return_value=texto), mock.patch.object(resumen, "tarjeta", **k), \
                mock.patch.object(telegram, "enviar", lambda s, **_: salido.append(("texto", s))), \
                mock.patch.object(telegram, "foto", lambda r, pie="", silencio=False: salido.append(("foto", pie))), redirect_stderr(io.StringIO()):
            resumen.enviar(T)
        return salido

    def test_con_tarjeta_el_texto_va_debajo(self):
        self.assertEqual(self.manda(return_value=True), [("foto", "<b>Hola</b>")])

    def test_si_no_cabe_van_los_dos(self):
        largo = "x" * 1500
        self.assertEqual(self.manda(largo, return_value=True), [("foto", ""), ("texto", largo)])

    def test_si_falla_sale_el_texto(self):
        for k in ({"return_value": False}, {"side_effect": OSError("no")}, {"side_effect": resumen.subprocess.TimeoutExpired("x", 30)}):
            self.assertEqual(self.manda(**k), [("texto", "<b>Hola</b>")])

    def test_si_falla_telegram_con_la_foto_va_el_texto(self):
        with mock.patch.object(resumen, "texto", return_value="t"), mock.patch.object(resumen, "tarjeta", return_value=True), \
                mock.patch.object(telegram, "foto", side_effect=telegram.ErrorTelegram("sendPhoto: HTTP 400")), \
                mock.patch.object(telegram, "enviar") as env, redirect_stderr(io.StringIO()):
            self.assertEqual(resumen.enviar(T), "enviado")
        env.assert_called_once_with("t")

    def test_la_foto_va_bien_formada(self):
        visto = {}

        class R(io.BytesIO):
            pass

        def abre(req, timeout=0):
            visto["cuerpo"], visto["tipo"] = req.data, req.headers["Content-type"]
            return R(json.dumps({"ok": True, "result": {}}).encode())
        with tempfile.NamedTemporaryFile(suffix=".png") as f, mock.patch.object(telegram, "token", return_value="T"), \
                mock.patch.object(telegram, "chat_id", return_value=7), mock.patch.object(telegram.urllib.request, "urlopen", abre):
            f.write(b"\x89PNG-datos"); f.flush()
            telegram.foto(f.name, "día ☀️")
        raya = visto["tipo"].split("boundary=")[1].encode()
        partes = visto["cuerpo"].split(b"--" + raya)
        self.assertEqual(partes[-1], b"--\r\n")
        self.assertTrue(any(p.endswith("día ☀️\r\n".encode()) for p in partes))
        self.assertTrue(any(b'name="photo"; filename="dia.png"' in p and p.endswith(b"\x89PNG-datos\r\n") for p in partes))

    def test_fuera_de_madrid_no_sale_su_tiempo(self):
        ev = {"todoElDia": True, "titulo": "🚆 Pirineos, del 22 al 27"}
        with mock.patch.object(resumen.agenda, "calendario", return_value=[ev]), mock.patch.object(resumen, "tiempo") as w:
            self.assertEqual(resumen.parte_tiempo(T.date()), [])
        w.assert_not_called()


if __name__ == "__main__":
    unittest.main()
