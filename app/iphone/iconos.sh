# iconos.sh — el icono de la app en las medidas del iPhone. Se usa con «. ./iphone/iconos.sh <carpeta>» desde app/.
mkdir -p hecha.noindex/tmp "$1"
[ -f hecha.noindex/tmp/icono-iphone.png ] && [ ! icono.swift -nt hecha.noindex/tmp/icono-iphone.png ] || { swiftc icono.swift -o hecha.noindex/tmp/icono-iphone && hecha.noindex/tmp/icono-iphone hecha.noindex/tmp/icono-iphone.png entero; }
sips -z 180 180 hecha.noindex/tmp/icono-iphone.png --out "$1/icono@3x.png" >/dev/null; sips -z 120 120 hecha.noindex/tmp/icono-iphone.png --out "$1/icono@2x.png" >/dev/null
