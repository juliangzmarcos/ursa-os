#!/bin/zsh
# huella.sh — la huella del código de la app: construir.sh la deja dentro al hacerla, y el verificador y el instalador la comparan para saber
# si la instalada es la de este código.
cd "$(dirname "$0")"; cat fuentes/**/*.swift info.plist icono.swift widgets/* | shasum | cut -c1-12
