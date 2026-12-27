#!/bin/zsh
# resumen.sh — el resumen de la mañana por Telegram. Cero tokens: lo escribe
# resumen.py con lo mismo que el panel. El motor lo lanza cada 5 min, todo el día (si no toca nada, sale en
# un segundo y sin dejar rastro); el script decide:
#   · de día, hasta las 13:00: si ya es la hora de hoy (resumen.py --hora) y hoy no se ha mandado, lo manda.
#     Si falla, no se marca: lo intenta la siguiente vuelta, 5 min después.
#   · de noche (20:00–4:00) y después de mandarlo: programa el despertar del Mac para la próxima mañana,
#     30 s después de la vuelta que toca (duerme con la tapa cerrada y enchufado; lo quiere leer en el metro).
# El despertar va con `sudo -n pmset schedule wake`: solo lo deja la regla de /etc/sudoers.d/ursaos-despertar
# (la pone quien lo instala). Sin la regla, se apunta en el registro y el resumen llega al
# abrir la tapa.
DIR="${0:A:h}"
PY=/usr/bin/python3
H=$(date +%H)

# El despertar de la próxima mañana. Solo si cambia: el anterior se cancela (si no, despertaría dos veces).
programar_despertar() {
  local cuando=$($PY "$DIR/resumen.py" --despertar) antes pm
  antes=$(cat "$ESTADO/despertar.txt" 2>/dev/null)
  [ "$cuando" = "$antes" ] && return 0                                  # ya programado
  # Sin permiso la otra vez: se reintenta (por si ya está la regla), pero sin volver a apuntarlo cada 5 min
  local callar=0; [ "$cuando sin permiso" = "$antes" ] && callar=1
  [[ "$antes" == *" sin permiso" ]] && antes=""                           # ese nunca se programó: nada que cancelar
  pm=$(date -j -f '%Y-%m-%d %H:%M' "$cuando" '+%m/%d/%y %H:%M:30') || return 1
  if sudo -n /usr/bin/pmset schedule wake "$pm" 2>/dev/null; then
    [ -n "$antes" ] && sudo -n /usr/bin/pmset schedule cancel wake \
      "$(date -j -f '%Y-%m-%d %H:%M' "$antes" '+%m/%d/%y %H:%M:30')" 2>/dev/null
    echo "$cuando" > "$ESTADO/despertar.txt"
    log "wake-up scheduled: $cuando"
  elif [ $callar = 0 ]; then
    echo "$cuando sin permiso" > "$ESTADO/despertar.txt"
    log "not allowed to schedule the wake-up (/etc/sudoers.d/ursaos-despertar is missing): it will arrive when the lid is opened"
  fi
}

if (( 10#$H >= 20 || 10#$H < 4 )); then
  TAREA=resumen
  ESTADO="${0:A:h:h}/estado"; LOG="$ESTADO/automaticas.log"
  log() { echo "$(date '+%F %T') [$TAREA] $*" >> "$LOG"; }
  programar_despertar
  exit 0
fi

# Cada 5 min: si no toca, se sale sin dejar rastro (ni registro ni permisos). Por la tarde o ya mandado, sin
# abrir Python siquiera.
(( 10#$H >= 13 )) && exit 0
grep -q "\"resumen\": \"$(date +%F)" "${0:A:h:h}/estado/automaticas.json" 2>/dev/null && exit 0
# Que el Mac no se vuelva a dormir mientras mira y manda: despertado con la tapa cerrada, a los 10 s vuelve a
# dormirse (4 nov). Se suelta solo al acabar el script.
caffeinate -is -w $$ &
$PY "$DIR/resumen.py" --toca || exit 0

TAREA=resumen
source "$DIR/lib.sh"
log "starting: $($PY "$DIR/resumen.py" --hora)"
espera=$($PY -c 'import sys; sys.path.insert(0, sys.argv[1]); import telegram; print(telegram.esperar_red())' "$DIR")
[ "$espera" = None ] && log "Telegram hasn’t answered in 3 min: trying anyway"
[ -n "$espera" ] && [ "$espera" != None ] && [ "$espera" != 0 ] && log "waited for the network ($espera s)"
if r=$($PY "$DIR/resumen.py" --enviar 2>&1); then
  marcar resumen
  log "sent"
else
  log "couldn’t send it, trying again in 5 min: $(echo "$r" | tail -1 | head -c 200)"
fi
programar_despertar
exit 0
