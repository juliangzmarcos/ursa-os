#!/bin/zsh -l
# Doble clic para poner UrsaOS al día. Trae lo nuevo de GitHub y, si la app cambia, la construye otra vez. Tus ajustes y tus carpetas no se tocan.
cd "$(dirname "$0")" || exit 1
exec /usr/bin/python3 instalar/instalar.py --actualizar
