#!/bin/zsh
# construir.sh — hace la app de UrsaOS para el iPhone, de momento solo para el simulador.
#   app/iphone/construir.sh          → app/hecha.noindex/iphone/UrsaOS.app
# Usa las pantallas de app/fuentes; aquí solo están las pestañas. Para un iPhone de verdad, iphone/instalar.command.
set -e
unset SDKROOT CPATH LIBRARY_PATH      # los que deja el python3 de Apple: ver app/construir.sh
cd "$(dirname "$0")/.."
A="hecha.noindex/iphone/UrsaOS.app"; rm -rf "$A"; mkdir -p "$A"
. ./iphone/fuentes.sh
SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"
# El llavero del simulador solo guarda a quien lleva su identificador escrito dentro: sin esto, no se puede enlazar
quien=hecha.noindex/iphone/simulador.plist; plutil -create xml1 $quien; plutil -insert application-identifier -string "SIMULADOR.local.ursaos.movil" $quien
swiftc -Onone -j 6 -swift-version 5 -sdk "$SDK" -target arm64-apple-ios26.0-simulator $delmovil -o "$A/UrsaOS" -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __entitlements -Xlinker $quien &
app=$!
W="$A/PlugIns/Widgets.appex"; mkdir -p "$W"
. ./widgets/fuentes.sh
swiftc -Onone -j 6 -swift-version 5 -parse-as-library -application-extension -module-name Widgets -sdk "$SDK" -target arm64-apple-ios26.0-simulator $delwidget -o "$W/Widgets" -Xlinker -e -Xlinker _NSExtensionMain &
wait $app; wait $!
cp iphone/info.plist "$A/Info.plist"
plutil -remove LSMinimumSystemVersion -o "$W/Info.plist" widgets/info.plist
plutil -replace CFBundleIdentifier -string local.ursaos.movil.widgets "$W/Info.plist"; plutil -replace CFBundleSupportedPlatforms -json '["iPhoneSimulator"]' "$W/Info.plist"
plutil -replace CFBundleShortVersionString -string "$(plutil -extract CFBundleShortVersionString raw "$A/Info.plist")" "$W/Info.plist"; plutil -insert MinimumOSVersion -string 26.0 "$W/Info.plist"
# PANEL=http://127.0.0.1:8766 → una app de pruebas que habla con un panel de prueba, no con el suyo
[ -n "$PANEL" ] && for p in "$A/Info.plist" "$W/Info.plist"; do plutil -insert UrsaPanel -string "$PANEL" "$p"; done
# CARPETA=/ruta → en vez de iCloud Drive, esa carpeta del Mac: para probar el cartero en el simulador
[ -n "$CARPETA" ] && plutil -insert UrsaCarpeta -string "$CARPETA" "$A/Info.plist"
. ./iphone/iconos.sh "$A"
codesign -s - --force "$W" 2>/dev/null; codesign -s - --force "$A" 2>/dev/null
echo "Hecha: app/$A"
