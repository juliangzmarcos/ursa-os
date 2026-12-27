#!/bin/zsh -l
# Doble clic para ver UrsaOS sin instalarlo: la app de verdad con los datos de Ada, una persona inventada.
# No lee nada tuyo, y al cerrarla no queda nada.
cd "$(dirname "$0")" || exit 1
if ! /usr/bin/xcrun --find swiftc >/dev/null 2>&1; then
  echo "Faltan las herramientas de Apple. Se abre una ventana para instalarlas; cuando acabe, vuelve a hacer doble clic aquí."
  /usr/bin/xcode-select --install 2>/dev/null
  exit 1
fi
exec /usr/bin/python3 pruebas/demo.py --ver
