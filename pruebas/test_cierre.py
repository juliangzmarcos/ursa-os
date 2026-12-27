# -*- coding: utf-8 -*-
"""El cierre del día sin Claude (cierre.py): qué noche es, qué se le enseña, y que lo que guarda sirve por la mañana y no pisa nada."""
import json
import os
import sys
import tempfile
import unittest
from datetime import date, datetime
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import cierre  # noqa: E402
import momento  # noqa: E402
import nucleo  # noqa: E402

NOCHE = datetime(2027, 5, 11, 22, 45)
FILA = "| [ ] | 2027-05-12 | — | ENTREGA de Óptica: práctica 2 | — | — |\n"


class Cierre(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.TemporaryDirectory()
        r = lambda x: os.path.join(self.d.name, x)      # noqa: E731
        os.makedirs(r("diario"))
        p = [mock.patch.dict(nucleo.RUTAS, {"hoy": r("hoy.json"), "hechos": r("hechos.json"), "diario": r("diario"), "recordatorios": r("r.md"), "tareas": r("t.md")}),
             mock.patch.object(cierre.sesiones, "oficina", lambda t: {"hoy": [{"titulo": "Bloque 2 de Óptica", "area": "uni", "emoji": "🎓"}]})]
        for x in p:
            x.start()
            self.addCleanup(x.stop)
        self.addCleanup(self.d.cleanup)
        self.r = r

    def pon(self, nombre, j):
        with open(self.r(nombre), "w", encoding="utf-8") as f:
            f.write(j if isinstance(j, str) else json.dumps(j, ensure_ascii=False))

    def lee(self, nombre):
        with open(self.r(nombre), encoding="utf-8") as f:
            return f.read()

    def test_que_noche_es(self):
        self.assertEqual(cierre.noches(NOCHE), (date(2027, 5, 11), date(2027, 5, 12)))
        self.assertEqual(cierre.noches(datetime(2027, 5, 12, 1, 30)), (date(2027, 5, 11), date(2027, 5, 12)))      # la 1 y media sigue siendo anoche
        self.assertEqual(cierre.noches(datetime(2027, 5, 12, 5, 0)), (date(2027, 5, 12), date(2027, 5, 13)))

    def test_lo_hecho(self):
        self.pon("hechos.json", [{"titulo": "**Comprar** folios", "cuando": "2027-05-11 18:00"}, {"titulo": "De anteayer", "cuando": "2027-05-10 18:00"},
                                 {"titulo": "De esta madrugada", "cuando": "2027-05-11 02:00"}, {"titulo": "bloque 2 de optica", "cuando": "2027-05-11 19:00"}])
        self.assertEqual([x["texto"] for x in cierre.hecho_hoy(date(2027, 5, 11), NOCHE)], ["Comprar folios", "bloque 2 de optica"])     # sin repetir lo mismo

    def test_el_plan_sale_del_borrador_o_de_las_reglas(self):
        m = date(2027, 5, 12)
        self.assertEqual(cierre.plan(m)[1], "reglas")
        self.pon("borrador-2027-05-12.json", {"fecha": "2027-05-12", "frase": "A por ello", "lista": [{"titulo": "Repasar lentes", "por": "10:00", "tipo": "estudio"}]})
        lista, de, _ = cierre.plan(m)
        self.assertEqual((lista[0]["titulo"], de), ("Repasar lentes", "borrador"))
        self.pon("hoy.json", {"fecha": "2027-05-11", "confirmado": "22:00", "lista": [{"titulo": "Lo de ayer"}]})
        self.assertEqual(cierre.plan(m)[1], "borrador")                          # el plan de otro día no vale

    def test_lo_que_ve(self):
        e = {"semana": {"eventos": [{"inicio": "2027-05-12T11:00", "titulo": "Óptica", "tipo": "clase"}, {"inicio": "2027-05-13T09:00", "titulo": "Otro día", "tipo": "clase"}],
                        "siguiente": [{"inicio": "2027-05-12T18:00", "titulo": "Cena", "titulo_corto": "Cena", "tipo": "personal"}]}}
        d = cierre.mira(NOCHE, e)
        self.assertEqual((d["manana"], d["levantarse"], [x["titulo"] for x in d["eventos"]]), ("2027-05-12", "09:15", ["Óptica", "Cena"]))
        self.assertEqual(cierre.mira(NOCHE, {"semana": {"error": "sin permiso"}})["eventos"], [])
        self.assertTrue(cierre.mira(NOCHE, None)["diario"])

    def test_guardar_sirve_por_la_manana(self):
        self.pon("borrador-2027-05-12.json", {"fecha": "2027-05-12", "frase": "A por ello", "lista": [{"titulo": "x"}]})
        self.assertFalse(cierre.cerrado(NOCHE)["hecho"])
        ok, _ = cierre.guarda({"manana": "2027-05-12", "levantarse": "8:30", "bien": "He entendido\n las lentes ", "lista": [
            {"titulo": "Repasar  lentes", "por": "en papel", "tipo": "estudio", "etiqueta": "Óptica", "accion": {"accion": "estudiar", "asig": "optica", "x": ["no"]}, "raro": 1},
            {"titulo": ""}, "nada", {"titulo": "Llamar", "tipo": "inventado"}]}, NOCHE)
        self.assertTrue(ok)
        j = json.loads(self.lee("hoy.json"))
        self.assertEqual((j["fecha"], j["confirmado"], j["levantarse"], j["frase"]), ("2027-05-12", "22:45", "08:30", "A por ello"))
        self.assertEqual(j["lista"], [{"titulo": "Repasar lentes", "por": "en papel", "tipo": "estudio", "etiqueta": "Óptica", "accion": {"accion": "estudiar", "asig": "optica"}},
                                      {"titulo": "Llamar", "por": "", "tipo": "colocar", "etiqueta": ""}])
        h = momento.hoy_por_orden(datetime(2027, 5, 12, 9), {"lista": []}, [], [], {}, None)
        self.assertEqual((h["origen"], [i["titulo"] for i in h["lista"]]), ("claude", ["Repasar lentes", "Llamar"]))
        self.assertTrue(cierre.cerrado(NOCHE)["hecho"] and cierre.cerrado(datetime(2027, 5, 12, 1))["hecho"])
        self.assertFalse(cierre.cerrado(datetime(2027, 5, 12, 22))["hecho"])     # la noche siguiente se vuelve a ofrecer
        self.assertEqual(self.lee("diario/2027-05-11.md"), "# Diario · 2027-05-11\n\n## Cierre del día\n**Bien:** He entendido las lentes\n")

    def test_un_dia_sin_nada_a_proposito(self):
        self.pon("r.md", "| Hecho | Fecha | Hora | Qué | Lista | Aviso |\n|---|---|---|---|---|---|\n" + FILA)
        cierre.guarda({"manana": "2027-05-12", "lista": []}, NOCHE)
        self.assertEqual(momento.hoy_por_orden(datetime(2027, 5, 12, 9), {"lista": []}, [], [], {}, None), {"origen": "claude", "confirmado": "22:45", "lista": []})

    def test_con_su_casilla_y_sin_lo_que_ya_hizo(self):
        self.pon("t.md", "| Hecho | Fecha | Hora | Qué | Lista | Aviso |\n|---|---|---|---|---|---|\n| [ ] | 2027-05-13 | — | Comprar folios y cartuchos | — | — |\n"
                 "| [x] | 2027-05-12 | — | Devolver libros biblioteca | — | — |\n")
        cierre.guarda({"manana": "2027-05-12", "lista": [{"titulo": "Comprar folios"}, {"titulo": "Devolver libros biblioteca"}, {"titulo": "Pasear"}]}, NOCHE)
        l = momento.hoy_por_orden(datetime(2027, 5, 12, 9), {"lista": []}, [], [], {}, None)["lista"]
        self.assertEqual([(i["titulo"], i.get("hecho", {}).get("fichero")) for i in l], [("Comprar folios", "tareas"), ("Pasear", None)])

    def test_el_diario_no_se_pisa(self):
        d, r = date(2027, 5, 11), "diario/2027-05-11.md"
        self.pon(r, "# Diario · 2027-05-11\n\n## Bitácora\n- 20:00 · algo\n")
        cierre.apunta_bien(d, "Uno")
        cierre.apunta_bien(d, "Uno")                                              # dos veces lo mismo, una sola
        cierre.apunta_bien(d, "Dos \\1")
        self.assertEqual(self.lee(r), "# Diario · 2027-05-11\n\n## Bitácora\n- 20:00 · algo\n\n## Cierre del día\n**Bien:** Uno; Dos \\1\n")
        self.pon(r, "## Cierre del día\n**Costó:** madrugar\n")
        cierre.apunta_bien(d, "Tres")
        self.assertEqual(self.lee(r), "## Cierre del día\n**Bien:** Tres\n**Costó:** madrugar\n")
        self.assertFalse(cierre.apunta_bien(d, "  "))
        with mock.patch.dict(nucleo.RUTAS, {"diario": ""}):
            self.assertFalse(cierre.apunta_bien(d, "sin diario"))

    def test_si_ha_cambiado_el_dia_no_guarda(self):
        self.assertFalse(cierre.guarda({"manana": "2027-05-12", "lista": []}, datetime(2027, 5, 12, 9))[0])
        self.assertFalse(os.path.exists(self.r("hoy.json")))


if __name__ == "__main__":
    unittest.main()
