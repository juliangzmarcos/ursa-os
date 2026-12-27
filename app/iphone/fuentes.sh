# fuentes.sh — de qué se hace la app del iPhone: las carpetas que comparte con la del Mac y lo suyo (las pestañas). Lo que hay en fuentes/mac
# (la ventana, la barra de arriba, ⌘K, los avisos) solo tiene sentido en el ordenador. La leen construir.sh y proyecto.py.
delmovil=(iphone/iphone.swift iphone/movil.swift)
for x in nucleo mundos piezas paginas edificio; do delmovil+=(fuentes/$x/**/*.swift); done
