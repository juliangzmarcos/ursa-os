# -*- coding: utf-8 -*-
"""La edición en inglés: que salga entera del código de ahora, sin enlaces rotos y con el Python bien escrito. Lo que falte por traducir lo dice `idiomas/traducir.py --faltan`."""
import ast
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

URSA = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TRADUCIR = os.path.join(URSA, "idiomas", "traducir.py")
sys.dont_write_bytecode = True


def orden(*a, **k):
    return subprocess.run(list(a), capture_output=True, text=True, timeout=120, **k)


class EnIngles(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.t = tempfile.mkdtemp()
        cls.addClassCleanup(shutil.rmtree, cls.t, True)
        cls.de = URSA
        if os.path.exists(os.path.join(URSA, "publicar", "exportar.py")):      # donde se escribe: las guías están en otra carpeta, así que se mira la copia que sale
            cls.de = os.path.join(cls.t, "copia")
            r = orden(sys.executable, "-B", os.path.join(URSA, "publicar", "exportar.py"), cls.de, "--usuario", "ada")
            assert r.returncode == 0, r.stdout[-600:] + r.stderr[-600:]
            for x in (("init", "-q"), ("add", "-A")):
                orden("git", *x, cwd=cls.de)
        elif orden("git", "ls-files", cwd=URSA).returncode:
            raise unittest.SkipTest("hace falta git para saber qué ficheros hay")
        cls.en = os.path.join(cls.t, "en")
        cls.r = orden(sys.executable, "-B", os.path.join(cls.de, "idiomas", "traducir.py"), cls.en)

    def test_sale_entera(self):
        """Si has cambiado un texto que ya tenía inglés, aquí dice cuál: se cambia también en idiomas/en/textos."""
        self.assertEqual(self.r.returncode, 0, self.r.stdout[-600:] + self.r.stderr[-600:])
        for x in ("README.md", "install.sh", "INSTALL-WITH-AI.md", "docs/HOW-IT-WORKS.md", "instalar/perfiles/student/perfil.json"):
            self.assertTrue(os.path.exists(os.path.join(self.en, x)), x)
        for x in ("instalar.sh", "idiomas", ".github", "docs/index.html", "pruebas/test_ursa.py"):
            self.assertFalse(os.path.exists(os.path.join(self.en, x)), x)

    def test_nada_por_revisar(self):
        """Antes de subir. A quien propone un cambio allí no se le pide el inglés: lo dice la receta de GitHub al llegar a main."""
        if self.de == URSA:
            self.skipTest("solo donde se escribe")
        r = orden(sys.executable, "-B", os.path.join(self.de, "idiomas", "traducir.py"), "--faltan")
        self.assertEqual(r.returncode, 0, r.stdout[-900:])

    def test_se_puede_ejecutar(self):
        n = 0
        for d, _, fs in os.walk(self.en):
            for f in fs:
                p = os.path.join(d, f)
                if f.endswith((".py", ".json")) and "plantillas" not in d:      # las plantillas llevan huecos por rellenar
                    with open(p, encoding="utf-8") as x:
                        (ast.parse if f.endswith(".py") else json.loads)(x.read())
                    n += 1
                elif f.endswith((".sh", ".command")):
                    self.assertEqual(orden("zsh", "-n", p).returncode, 0, p)
        self.assertGreater(n, 60)

    def test_la_orden_y_el_instalador_hablan_ingles(self):
        c = dict(os.environ, URSA_CONFIG=os.path.join(self.en, "pruebas", "ursaos.json"), URSA_ESTADO=os.path.join(self.t, "estado"), URSA_CACHE=os.path.join(self.t, "cache"))
        self.assertIn("ursa today", orden(sys.executable, "-B", os.path.join(self.en, "panel", "orden.py"), "help", env=c).stdout)
        r = orden(sys.executable, "-B", os.path.join(self.en, "instalar", "instalar.py"), "--plan", os.path.join(self.en, "instalar", "answers.example.json"), env=dict(c, HOME=self.t))
        self.assertIn("university", r.stdout, r.stdout[-400:] + r.stderr[-400:])


if __name__ == "__main__":
    unittest.main()
