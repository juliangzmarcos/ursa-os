#!/bin/zsh
# muestras.sh CARPETA [MUNDO…] — las fotos de cada mundo que salen en Ajustes (app/muestras/), hechas con la app de verdad y con datos de mentira.
# Se vuelven a hacer cuando cambia el dibujo de un mundo. CARPETA es la que deja `python3 pruebas/demo.py CARPETA 2027-05-12` (en mayo, que en invierno el bosque está nevado).
set -e
cd "${0:A:h}"; ada=${1:?carpeta con los datos de prueba}; app=hecha.noindex/UrsaOS.app/Contents/MacOS/UrsaOS; tmp=$(mktemp -d)
hora="$(sed -n 's/.*"generado": *"\([0-9-]*\).*/\1/p' "$ada/panel/cache/estado.json" | head -1) 16:20"
mundos=(${@:2}); (( $#mundos )) || mundos=(Bosque Papel Ciudad Periódico Consola Salidas Carrete)
for m in $mundos; do
  f=${${m:l}//ó/o}
  URSA_APP_RAIZ=$ada URSA_APP_PANEL=http://127.0.0.1:9 $app --foto $tmp/$f.png hoy --ahora "$hora" --estilo $m --ancho 1180 --alto 780
  sips -m '/System/Library/ColorSync/Profiles/sRGB Profile.icc' -s format jpeg -s formatOptions 72 -Z 620 $tmp/$f.png --out $tmp/$f.jpg >/dev/null
  # Sin los datos que guarda la cámara o el Mac dentro de la foto: solo la imagen
  /usr/bin/python3 - $tmp/$f.jpg muestras/$f.jpg <<'PY'
import sys
d = open(sys.argv[1], "rb").read(); s = bytearray(d[:2]); i = 2
while d[i] == 0xFF and d[i + 1] != 0xDA:
    n = 2 + int.from_bytes(d[i + 2:i + 4], "big")
    if not 0xE1 <= d[i + 1] <= 0xEF and d[i + 1] != 0xFE: s += d[i:i + n]
    i += n
open(sys.argv[2], "wb").write(bytes(s + d[i:]))
PY
done
ls -la muestras
