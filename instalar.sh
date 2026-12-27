#!/bin/sh
# instalar.sh: UrsaOS en un Mac, con una sola línea en la Terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/juliangzmarcos/ursa-os/main/instalar.sh | sh
#
# Hace tres cosas: comprueba que están las herramientas de Apple (y si no, abre su ventana y espera), baja UrsaOS a ~/ursa-os y abre el instalador en
# tu navegador. No pide contraseña ni instala nada más: lo que se pone en tu Mac lo eliges ahí, y antes de hacerlo te enseña la lista entera.
#
# Para ponerlo en otra carpeta:  curl -fsSL … | URSA_CARPETA=~/mis-cosas/ursa-os sh
set -eu

di() { printf '%s\n' "$*"; }
no() { printf '✗ %s\n' "$*" >&2; exit 1; }

# Todo va dentro de una función que se llama en la última línea: si la descarga se corta, no se ejecuta nada a medias
principal() {
    repo=${URSA_REPO:-https://github.com/juliangzmarcos/ursa-os.git}
    carpeta=${URSA_CARPETA:-$HOME/ursa-os}

    [ "$(uname -s)" = Darwin ] || no "UrsaOS es una app de Mac. Sus skills para estudiar y programar sí van en Windows y Linux: mira el README."

    if ! /usr/bin/xcrun --find git >/dev/null 2>&1; then
        di "Faltan las herramientas de Apple (git, Python y el compilador). Se abre su ventana: pulsa «Instalar» y espero aquí. Son unos minutos."
        /usr/bin/xcode-select --install >/dev/null 2>&1 || true
        n=0
        until /usr/bin/xcrun --find git >/dev/null 2>&1; do
            n=$((n + 1))
            [ $n -lt 720 ] || no "Ha pasado una hora y siguen sin estar. Cuando terminen, vuelve a lanzar esto."
            sleep 5
        done
        di "✓ Ya están."
    fi

    if [ -f "$carpeta/instalar/instalar.py" ]; then
        di "UrsaOS ya está en ${carpeta}: abro su instalador. (Para traer lo nuevo: python3 instalar/instalar.py --actualizar)"
    elif [ -e "$carpeta" ] && [ -n "$(ls -A "$carpeta" 2>/dev/null || echo x)" ]; then
        no "Ya hay algo en ${carpeta} y no es UrsaOS. Elige otra carpeta, por ejemplo: curl -fsSL … | URSA_CARPETA=~/ursa sh"
    else
        di "Bajando UrsaOS a ${carpeta}…"      # con llaves: el sh del Mac se come la «…» como si fuera parte del nombre
        /usr/bin/git clone --quiet --depth 1 "$repo" "$carpeta" || no "No se ha podido bajar. ¿Hay conexión?"
    fi

    exec /usr/bin/python3 "$carpeta/instalar/instalar.py" "$@"
}

principal "$@"
