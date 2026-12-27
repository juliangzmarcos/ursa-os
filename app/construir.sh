#!/bin/zsh
# construir.sh — hace la app de UrsaOS para el Mac.
#   app/construir.sh              → la deja en app/hecha.noindex/UrsaOS.app y pasa sus pruebas
#   app/construir.sh --rapido     → lo mismo sin optimizar, para ir probando (nunca para instalar)
#   app/construir.sh --instalar   → además, la pone en ~/Applications (cambia la que hubiera; si estaba abierta, sale «Estrenarla» en Hoy)
# Sin proyecto de Xcode ni cuenta de Apple: basta el compilador (xcode-select --install). Con Xcode entero, además, las órdenes de Siri.
# Dentro van los widgets (widgets/, una app pequeña aparte) y la lista de órdenes para Siri, Spotlight y Atajos (fuentes/mac/ordenes.swift).
set -e
# Lanzado desde el python3 de Apple (el instalador, la demostración) llegan puestos el SDK y las rutas de las herramientas básicas,
# y con Xcode elegido no compila: «SwiftUIMacros not found» (24 dic). Que lo elija xcode-select
unset SDKROOT CPATH LIBRARY_PATH
cd "$(dirname "$0")"
D=hecha.noindex A="hecha.noindex/UrsaOS.app"      # .noindex: Spotlight no la mira, y así solo sale la instalada
rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" "$D/tmp"
cp info.plist "$A/Contents/Info.plist"
[ -d muestras ] && cp -R muestras "$A/Contents/Resources/"      # las fotos de cada mundo, para elegirlo en Ajustes
T=arm64-apple-macos26.0 O="$D/tmp/ordenes"; mkdir -p "$O"
# Las órdenes se leen del código al compilar todo junto, y eso solo se hace en la buena: la rápida va sin Siri
todo=(fuentes/**/*.swift)
modo=(-O -wmo -emit-const-values-path "$O/app.swiftconstvalues" -Xfrontend -const-gather-protocols-file -Xfrontend ordenes.json)
siri=1; xcrun --find appintentsmetadataprocessor >/dev/null 2>&1 && xcodebuild -version >/dev/null 2>&1 || siri=
if [ -z "$siri" ]; then
  modo=(-O -wmo)
  # Desde el SDK 27, @State es una macro que solo trae Xcode. Las herramientas básicas guardan también el SDK 26, y con ese no hace falta
  sdk="$(xcode-select -p)/SDKs/MacOSX26.sdk"; [ -d "$sdk" ] && export SDKROOT="$sdk"
fi
[ "$1" = --rapido ] && modo=(-Onone -j 6)
swiftc $modo -swift-version 5 -module-name UrsaOS -target $T $todo -o "$A/Contents/MacOS/UrsaOS" &
app=$!
W="$A/Contents/PlugIns/Widgets.appex/Contents"; mkdir -p "$W/MacOS"; cp widgets/info.plist "$W/Info.plist"
. ./widgets/fuentes.sh
swiftc ${modo[1]} -swift-version 5 -parse-as-library -application-extension -module-name Widgets -target $T $delwidget -o "$W/MacOS/Widgets" -Xlinker -e -Xlinker _NSExtensionMain &
wid=$!
if [ ! -f "$D/icono.icns" ] || [ icono.swift -nt "$D/icono.icns" ]; then
  swiftc icono.swift -o "$D/tmp/icono" && "$D/tmp/icono" "$D/tmp/icono.png"
  I="$D/tmp/icono.iconset"; rm -rf "$I"; mkdir -p "$I"
  for t in 16 32 128 256 512; do
    sips -z $t $t "$D/tmp/icono.png" --out "$I/icon_${t}x${t}.png" >/dev/null
    sips -z $((t * 2)) $((t * 2)) "$D/tmp/icono.png" --out "$I/icon_${t}x${t}@2x.png" >/dev/null
  done
  iconutil -c icns "$I" -o "$D/icono.icns"
  rm -rf "$I"      # sus nombres los pone Apple (icon_32x32@2x.png) y saltaban en el verificador
fi
wait $app; wait $wid
if [ "$1" != --rapido ] && [ -z "$siri" ]; then
  echo "Without the full Xcode: the app comes out complete, except for the Siri and Shortcuts commands."
elif [ "$1" != --rapido ]; then
  print -l "$PWD"/$^todo > "$O/fuentes.txt"; echo "$PWD/$O/app.swiftconstvalues" > "$O/valores.txt"
  xcrun appintentsmetadataprocessor --output "$A/Contents/Resources" --toolchain-dir "$(xcode-select -p)/Toolchains/XcodeDefault.xctoolchain" --module-name UrsaOS \
    --sdk-root "$(xcrun --sdk macosx --show-sdk-path)" --xcode-version "$(xcodebuild -version | awk 'END { print $3 }')" --platform-family macOS --deployment-target 26.0 --target-triple $T \
    --source-file-list "$O/fuentes.txt" --swift-const-vals-list "$O/valores.txt" --force --no-app-shortcuts-localization >"$O/salida.txt" 2>&1 || { tail -5 "$O/salida.txt"; exit 1; }
  [ -d "$A/Contents/Resources/Metadata.appintents" ] || { echo "✗ The Siri commands didn’t come out"; exit 1; }
fi
# PANEL=http://127.0.0.1:8766 → una copia de pruebas que habla con un panel de prueba (también sus widgets)
[ -n "$PANEL" ] && for p in "$A/Contents/Info.plist" "$W/Info.plist"; do plutil -insert UrsaPanel -string "$PANEL" "$p"; done
# La instalada sabe dónde está UrsaOS: la carpeta desde la que se ha hecho
[ "$1" = --instalar ] && plutil -insert UrsaRaiz -string "$(cd .. && pwd)" "$A/Contents/Info.plist"
cp "$D/icono.icns" "$A/Contents/Resources/"
./huella.sh > "$A/Contents/Resources/version.txt"      # para saber si la instalada es la de este código
codesign -s - --force --entitlements widgets/permisos.plist "$A/Contents/PlugIns/Widgets.appex" 2>/dev/null
codesign -s - --force "$A" 2>/dev/null
"$A/Contents/MacOS/UrsaOS" --pruebas
# Que el Mac se olvide de las copias de trabajo (esta y las que ya no existen): con el mismo nombre, se quedaba con sus widgets
# en vez de con los de la app instalada (25 dic)
L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
olvida() { pluginkit -r "$1/Contents/PlugIns/Widgets.appex" 2>/dev/null || true; "$L" -u "$1" >/dev/null 2>&1 || true; }
olvida "$PWD/$A"
if [ "$1" = --instalar ]; then
  mkdir -p ~/Applications
  N=~/Applications/.UrsaOS-nueva.app; rm -rf "$N"; cp -R "$A" "$N"      # primero la nueva: si falla la copia, la de antes sigue ahí
  rm -rf ~/Applications/UrsaOS.app; mv "$N" ~/Applications/UrsaOS.app
  # Que el Mac sepa de la nueva: sus widgets, sus órdenes y los enlaces ursaos://
  pluginkit -m -A -v -i local.ursaos.app.widgets 2>/dev/null | sed -n 's|.*[[:space:]]\(/.*UrsaOS\.app\)/Contents/PlugIns/.*|\1|p' | while read -r otra; do
    [ "$otra" = "$HOME/Applications/UrsaOS.app" ] || olvida "$otra"
  done
  "$L" -f ~/Applications/UrsaOS.app
  # Quitar otra copia puede llevarse también los buenos unos segundos después: se mira un rato y se vuelven a apuntar
  W=~/Applications/UrsaOS.app/Contents/PlugIns/Widgets.appex; pluginkit -a "$W" || true
  for i in 1 2 3 4 5; do sleep 2; pluginkit -m -A -v -i local.ursaos.app.widgets 2>/dev/null | grep -qF "$W" || pluginkit -a "$W" || true; done
  echo "Installed in ~/Applications/UrsaOS.app"
fi
