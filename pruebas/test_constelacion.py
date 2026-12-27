# -*- coding: utf-8 -*-
"""Lo que Claude sabe de ti (constelacion.py): qué estrellas salen, cómo se unen, y que lo privado ni se mira."""
import os
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "panel"))
import config  # noqa: E402
import constelacion as c  # noqa: E402
import nucleo  # noqa: E402

AREA = {"nombre": "x", "letrero": "X", "emoji": "", "carpeta": "x", "para": "", "palabras": "x", "sala": "", "privacidad": "normal", "telegram": True}


class Constelacion(unittest.TestCase):
    def setUp(self):
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        self.dev, self.claude = os.path.join(d.name, "dev"), os.path.join(d.name, "claude")
        areas = [dict(AREA, nombre=n, letrero=n.capitalize(), carpeta=n, privacidad=p) for n, p in (("uni", "normal"), ("dinero", "discreta"), ("mente", "privada"))]
        for p in (mock.patch.object(nucleo, "DEV", self.dev), mock.patch.object(c, "PROYECTOS", self.claude), mock.patch.object(config, "AREAS", areas),
                  mock.patch.object(c.buscador, "PRIVADAS", ("mente", "diario"))):
            p.start()
            self.addCleanup(p.stop)

    def pon(self, ruta, texto, base=None):
        r = os.path.join(base or self.dev, ruta)
        os.makedirs(os.path.dirname(r), exist_ok=True)
        with open(r, "w", encoding="utf-8") as f:
            f.write(texto)

    def recuerda(self, carpeta, nombre, texto):
        os.makedirs(os.path.join(self.dev, carpeta), exist_ok=True)
        self.pon(os.path.join(c._apodo(os.path.join(self.dev, carpeta) if carpeta else self.dev), "memory", nombre + ".md"), texto, self.claude)

    def test_estrellas_e_hilos(self):
        self.pon("memoria/quien-es.md", "# Quién es Ada\n\nIntro.\n\n## Familia\nx\n\n## Estudios *(2027)*\ny\n")
        self.recuerda("uni", "como-estudia", '---\nname: como-estudia\ndescription: "le va el \\"papel\\""\nmetadata:\n  type: user\n---\n\nVer [[quien-es]] y (lentes.md).\n')
        self.recuerda("uni", "lentes", "---\nname: lentes\ndescription: >\n  las lentes,\n  de memoria\n---\ncuerpo")
        self.recuerda("uni", "MEMORY", "- índice")
        self.recuerda("uni", "vacia", "")
        self.pon("uni/.claude/skills/estudiar/SKILL.md", "---\nname: estudiar\ndescription: ayuda a estudiar\n---\n# Título largo de la skill\n")
        self.recuerda("proyectos/telescopio", "piezas", "Falta el espejo.")
        d = c.mira()
        self.assertEqual([(g["nombre"], [(e["nombre"], e["tipo"]) for e in g["estrellas"]]) for g in d["grupos"]], [
            ("De todo", [("Quién es Ada", "sabe")]), ("Uni", [("Como estudia", "sabe"), ("Lentes", "sabe"), ("Estudiar", "hace")]), ("Telescopio", [("Piezas", "sabe")])])
        que = {e["clave"]: e["que"] for g in d["grupos"] for e in g["estrellas"]}
        self.assertEqual((que["quien-es"], que["como-estudia"], que["lentes"], que["piezas"]), ("De Familia · Estudios", 'Le va el "papel"', "Las lentes, de memoria", "Falta el espejo."))
        corto = lambda r: os.path.basename(r)[:-3]      # noqa: E731
        self.assertEqual(sorted(tuple(sorted(map(corto, h))) for h in d["hilos"]), [("como-estudia", "lentes"), ("como-estudia", "quien-es")])
        self.assertNotIn("_texto", d["grupos"][0]["estrellas"][0])

    def test_lo_privado_ni_se_mira(self):
        leidos = []
        leer = nucleo.leer
        for x in ("mente", "dinero", "diario", "proyectos/secreto"):
            self.recuerda(x, "nota", "no se tiene que leer")
            self.pon(x + "/.claude/skills/algo/SKILL.md", "ni esto")
        self.pon("proyectos/secreto/.privado", "")
        with mock.patch.object(nucleo, "leer", lambda r: leidos.append(r) or leer(r)):
            self.assertEqual(c.mira(), {"grupos": [], "hilos": []})
        self.assertEqual(leidos, [])

    def test_sin_nada(self):
        self.assertEqual(c.mira(), {"grupos": [], "hilos": []})


if __name__ == "__main__":
    unittest.main()
