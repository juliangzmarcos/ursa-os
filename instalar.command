#!/bin/zsh -l
# Doble clic para instalar UrsaOS: abre el instalador en el navegador. No cambia nada hasta que se lo digas al final.
cd "$(dirname "$0")" || exit 1
if ! /usr/bin/xcrun --find python3 >/dev/null 2>&1; then
  echo "Faltan las herramientas de Apple. Se abre una ventana para instalarlas; cuando acabe, vuelve a hacer doble clic aquí."
  /usr/bin/xcode-select --install 2>/dev/null
  exit 1
fi
exec /usr/bin/python3 instalar/instalar.py
