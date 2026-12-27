#!/bin/zsh -l
# Doble clic: pone UrsaOS en tu iPhone, o la renueva. La firma Xcode con tu cuenta de Apple; vale la gratis, y entonces dura 7 días.
# Aquí no se escribe ninguna contraseña: si falta entrar en la cuenta, se hace en Xcode.
unset SDKROOT CPATH LIBRARY_PATH
cd "$(dirname "$0")/.." || exit 1
no() { echo; echo "✋ $1"; shift; for l in "$@"; do echo "   $l"; done; echo; exit 1; }
H="$PWD/hecha.noindex/iphone"; E="${URSA_ESTADO:-$PWD/../estado}"; mkdir -p "$H" "$E"
xcodebuild -version >/dev/null 2>&1 || no "Hace falta Xcode entero (gratis, en la App Store)." "Cuando lo tengas y lo hayas abierto una vez, vuelve aquí."

vetada() {
  no "Apple no acepta la firma de esa cuenta. Les pasa a algunas gratis, casi siempre por haberlas usado con AltStore o parecidos; para lo demás sigue bien." \
     "1. Crea otra cuenta de Apple, gratis, en account.apple.com. El iPhone se queda con la de siempre" "2. Xcode → Settings (⌘,) → Apple Accounts → + y entra con la nueva" \
     "3. Vuelve a lanzar esto: usará la nueva" "" "Para volver a probar con la misma, borra estado/iphone-vetados.txt"
}
# 1. Con qué cuenta se firma: la que haya puesta en Xcode
eq=$(/usr/bin/python3 iphone/cuenta.py)
case $? in
  0) ;;
  2) no "Tu cuenta ya está en Xcode, pero le falta la firma. Es una vez:" "1. Xcode → Settings (⌘,) → Apple Accounts → pulsa en tu cuenta → Manage Certificates…" "2. Abajo a la izquierda, + → Apple Development" "3. Vuelve a lanzar esto" ;;
  3) vetada ;;
  *) no "Falta tu cuenta de Apple en Xcode. Es una vez:" "1. Abre Xcode → Settings (⌘,) → Apple Accounts → +" "2. Entra con tu Apple ID (el gratis vale)" "3. Vuelve a lanzar esto" ;;
esac
echo "🔑 Cuenta lista."
# 2. Qué iPhone
ap=$(/usr/bin/python3 iphone/cuenta.py --iphone) || no "No encuentro tu iPhone." "Conéctalo con el cable, desbloquéalo y, si pregunta, pulsa «Confiar»."
id="${ap%%|*}"; nombre="${${ap#*|}%%|*}"; dev="${ap##*|}"
[ "$dev" = disabled ] && no "En el iPhone falta el modo desarrollador. Es una vez:" "Ajustes → Privacidad y seguridad → Modo desarrollador → activarlo y reiniciar."
echo "📱 $nombre"
# 3. Hacerla y firmarla
echo "🔨 Haciendo la app (un minuto)…"
. ./iphone/iconos.sh "$H/preparado"
bid=$(/usr/bin/python3 iphone/proyecto.py --equipo "$eq" | tail -1)
xcodebuild -project "$H/UrsaOS.xcodeproj" -scheme UrsaOS -configuration Release -destination "id=$id" -derivedDataPath "$H/xc" -allowProvisioningUpdates -allowProvisioningDeviceRegistration build > "$H/salida.txt" 2>&1 || {
  if grep -q "No profiles for\|requires a provisioning profile\|No Account for Team\|Failed Registering Bundle" "$H/salida.txt"; then no "Apple no ha dejado firmarla." "$(grep -m1 'error:' "$H/salida.txt" | cut -c1-200)" "Abre Xcode una vez con el iPhone conectado y vuelve a probar."
  elif grep -q "is not available\|Unable to find a destination\|Developer Mode\|is locked\|not connected" "$H/salida.txt"; then no "No llego al iPhone." "Desbloquéalo y conéctalo con el cable; si pregunta, «Confiar»."
  else no "No ha salido:" "$(grep -m2 'error' "$H/salida.txt" | cut -c1-200)" "Está todo en $H/salida.txt"; fi; }
A="$H/xc/Build/Products/Release-iphoneos/UrsaOS.app"
# 4. Ponerla
echo "📲 Pasándola al iPhone…"
xcrun devicectl device install app --device "$id" "$A" > "$H/salida.txt" 2>&1 || {
  grep -q "0xe8008018\|0xe8008024" "$H/salida.txt" && { echo "$eq" >> "$E/iphone-vetados.txt"; vetada; }
  no "No la he podido pasar." "$(grep -m1 -i 'error' "$H/salida.txt" | cut -c1-200)" "Con el iPhone desbloqueado y conectado, vuelve a probar."; }
/usr/bin/python3 iphone/cuenta.py --apuntar "$A/embedded.mobileprovision" "$E/iphone.json" "$nombre" "$bid"
xcrun devicectl device process launch --device "$id" "$bid" >/dev/null 2>&1 || { echo; echo "👉 La primera vez el iPhone pide permiso: Ajustes → General → VPN y gestión de dispositivos → tu cuenta → Confiar."; }
echo; echo "✅ Ya está en tu iPhone. Para enlazarla: en el Mac, UrsaOS → Ajustes (⌘,) → iPhone."
