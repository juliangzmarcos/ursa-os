#!/bin/zsh -l
# Double-click: puts UrsaOS on your iPhone, or renews it. Xcode signs it with your Apple Account; a free one will do, and then it lasts 7 days.
# No password is ever typed here: if you need to sign in, you do it in Xcode.
unset SDKROOT CPATH LIBRARY_PATH
cd "$(dirname "$0")/.." || exit 1
no() { echo; echo "✋ $1"; shift; for l in "$@"; do echo "   $l"; done; echo; exit 1; }
H="$PWD/hecha.noindex/iphone"; E="${URSA_ESTADO:-$PWD/../estado}"; mkdir -p "$H" "$E"
xcodebuild -version >/dev/null 2>&1 || no "You need the full Xcode (free, in the App Store)." "Once you have it and you’ve opened it once, come back here."

vetada() {
  no "Apple doesn’t accept that account’s signature. It happens to some free ones, almost always because they’ve been used with AltStore or something like it; for everything else it’s still fine." \
     "1. Create another Apple Account, free, at account.apple.com. Your iPhone keeps the one it has" "2. Xcode → Settings (⌘,) → Apple Accounts → + and sign in with the new one" \
     "3. Run this again: it will use the new one" "" "To try again with the same one, delete estado/iphone-vetados.txt"
}
# 1. Con qué cuenta se firma: la que haya puesta en Xcode
eq=$(/usr/bin/python3 iphone/cuenta.py)
case $? in
  0) ;;
  2) no "Your account is already in Xcode, but it doesn’t have a signature yet. You only do this once:" "1. Xcode → Settings (⌘,) → Apple Accounts → click your account → Manage Certificates…" "2. Bottom left, + → Apple Development" "3. Run this again" ;;
  3) vetada ;;
  *) no "Your Apple Account isn’t in Xcode yet. You only do this once:" "1. Open Xcode → Settings (⌘,) → Apple Accounts → +" "2. Sign in with your Apple Account (a free one will do)" "3. Run this again" ;;
esac
echo "🔑 Account ready."
# 2. Qué iPhone
ap=$(/usr/bin/python3 iphone/cuenta.py --iphone) || no "I can’t find your iPhone." "Connect it with the cable, unlock it and, if it asks, tap “Trust”."
id="${ap%%|*}"; nombre="${${ap#*|}%%|*}"; dev="${ap##*|}"
[ "$dev" = disabled ] && no "Your iPhone needs Developer Mode. You only do this once:" "Settings → Privacy & Security → Developer Mode → turn it on and restart."
echo "📱 $nombre"
# 3. Hacerla y firmarla
echo "🔨 Building the app (a minute)…"
. ./iphone/iconos.sh "$H/preparado"
bid=$(/usr/bin/python3 iphone/proyecto.py --equipo "$eq" | tail -1)
xcodebuild -project "$H/UrsaOS.xcodeproj" -scheme UrsaOS -configuration Release -destination "id=$id" -derivedDataPath "$H/xc" -allowProvisioningUpdates -allowProvisioningDeviceRegistration build > "$H/salida.txt" 2>&1 || {
  if grep -q "No profiles for\|requires a provisioning profile\|No Account for Team\|Failed Registering Bundle" "$H/salida.txt"; then no "Apple didn’t let it be signed." "$(grep -m1 'error:' "$H/salida.txt" | cut -c1-200)" "Open Xcode once with the iPhone connected and try again."
  elif grep -q "is not available\|Unable to find a destination\|Developer Mode\|is locked\|not connected" "$H/salida.txt"; then no "I can’t reach the iPhone." "Unlock it and connect it with the cable; if it asks, “Trust”."
  else no "It didn’t work:" "$(grep -m2 'error' "$H/salida.txt" | cut -c1-200)" "It’s all in $H/salida.txt"; fi; }
A="$H/xc/Build/Products/Release-iphoneos/UrsaOS.app"
# 4. Ponerla
echo "📲 Sending it to the iPhone…"
xcrun devicectl device install app --device "$id" "$A" > "$H/salida.txt" 2>&1 || {
  grep -q "0xe8008018\|0xe8008024" "$H/salida.txt" && { echo "$eq" >> "$E/iphone-vetados.txt"; vetada; }
  no "I couldn’t send it." "$(grep -m1 -i 'error' "$H/salida.txt" | cut -c1-200)" "With the iPhone unlocked and connected, try again."; }
/usr/bin/python3 iphone/cuenta.py --apuntar "$A/embedded.mobileprovision" "$E/iphone.json" "$nombre" "$bid"
xcrun devicectl device process launch --device "$id" "$bid" >/dev/null 2>&1 || { echo; echo "👉 The first time, the iPhone asks for permission: Settings → General → VPN & Device Management → your account → Trust."; }
echo; echo "✅ It’s on your iPhone. To link it: on the Mac, UrsaOS → Settings (⌘,) → iPhone."
