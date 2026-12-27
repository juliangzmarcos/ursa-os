#!/bin/zsh
# motor-de-la-app.sh APP — prueba que la app enciende y apaga lo de dentro, con una carpeta de mentira. No toca nada de este Mac.
# APP: una copia con otro identificador (local.ursaos.prueba…), nunca la instalada.
set -e
APP="${1:?falta la app}"; AQUI="${0:A:h}"
case "$(plutil -extract CFBundleIdentifier raw "$APP/Contents/Info.plist")" in local.ursaos.prueba*) ;; *) echo "esa no es una copia de pruebas"; exit 2;; esac
D=$(mktemp -d); mkdir -p "$D/automaticas" "$D/panel" "$D/estado"
cp "$AQUI/../automaticas/motor.py" "$AQUI/../automaticas/lanzar.py" "$AQUI/../automaticas/ursaos-bot" "$D/automaticas/"
print -r -- "import os, time; open('$D/panel.vivo', 'a').write('%d\n' % os.getpid()); time.sleep(300)" > "$D/panel/servidor.py"
print -r -- "import os, time; open('$D/bot.vivo', 'a').write('%d\n' % os.getpid()); time.sleep(300)" > "$D/automaticas/bot.py"
echo '{"chat_id": 1}' > "$D/estado/telegram.json"
env URSA_MOTOR_PRUEBA=1 URSA_APP_RAIZ="$D" URSA_ESTADO="$D/estado" URSA_OPEN=/usr/bin/true \
  "$APP/Contents/MacOS/UrsaOS" --pruebas-motor
