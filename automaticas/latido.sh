#!/bin/zsh
# latido.sh — cada mañana a las 9:15 comprueba que todo funciona (abajo, `comprueba`) y deja lo que
# haya que mirar en estado/latido.json (10 oct: los fallos de dos días no los vio nadie hasta mirar el registro a mano).
# Solo mira: no usa Claude (cero tokens). Avisa solo de lo que hay que hacer a mano (avisos.py).
TAREA=latido
source "$(dirname "$0")/lib.sh"

log "empieza"
# Con el Mac medio dormido no hay red ni panel al día (6 nov: las dos pasadas, a las 9:15 y a las 10:53, cayeron
# en un DarkWake y dieron por malos GitHub y los datos). Como las tareas con Claude, espera a «Graphics» (lib.sh).
esperar_despierto
despierto() { local e; e=$(pmset -g systemstate 2>/dev/null); [ -z "$e" ] || [[ "$e" == *Graphics* ]]; }
# Lo que hay que mirar AHORA. Los fallos de los últimos 7 días no: son historia, y el mismo fallo ya
# arreglado saldría una semana entera (los ve el verificador a mano y el mantenimiento del mes).
comprueba() { if [ -x "$URSA/ursa-verificar.sh" ]; then "$URSA/ursa-verificar.sh"; else /usr/bin/python3 "$URSA/instalar/instalar.py" --comprobar; fi; }
mirar() {   # comprueba (sale con 1 si hay algo: no es un fallo del latido), lo deja en $1 y dice cuántas son
  comprueba 2>&1 | /usr/bin/python3 -c '
import json, sys, datetime, os
avisos = [l.strip().replace("⚠️", "", 1).strip().replace(os.path.expanduser("~"), "~") for l in sys.stdin.read().splitlines()
          if l.strip().startswith("⚠️") and "en los últimos 7 días" not in l]
json.dump({"fecha": datetime.datetime.now().strftime("%Y-%m-%d %H:%M"), "avisos": avisos},
          open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(avisos))' "$1"
}
nuevo="$ESTADO/latido.json.nuevo"   # el panel no lo ve hasta que vale
mirar "$nuevo" | read -r n
# Si hay algo, se mira otra vez a los 15 min y vale esa (11 oct): corre al despertar el Mac, cuando
# aún no hay internet y el panel no se ha puesto al día, y salían avisos falsos cada mañana. 15 y no 10
# (6 nov): es lo que tarda el panel en recalcular lo caro. Si entretanto el Mac se ha vuelto
# a dormir, los 15 min vuelven a contar desde que despierte de verdad.
if [ "${n:-0}" != 0 ]; then
  log "1.ª pasada: $n cosa(s), se mira otra vez en 15 min (al despertar el Mac salen avisos falsos)"
  sleep "${URSA_ESPERA:-900}"
  while ! despierto; do esperar_despierto; sleep "${URSA_ESPERA:-900}"; done
  mirar "$nuevo" | read -r n
fi
mv "$nuevo" "$ESTADO/latido.json"
marcar latido
# Solo lo que hay que hacer a mano, en cristiano y una vez (avisos.py, 23 dic).
log "aviso: $(/usr/bin/python3 "$URSA/automaticas/avisos.py" latido "$ESTADO/latido.json" 2>&1 | tail -1)"
# Y la sesión de Claude, antes de que caduque: con ella caen el correo, el plan de mañana y el chat (sesion.py, 25 dic).
log "sesión de Claude: $(/usr/bin/python3 "$URSA/automaticas/sesion.py" --avisar 2>&1 | tail -1)"
if [ "${n:-0}" = 0 ]; then log "todo bien"; else log "$n cosa(s) que mirar"; fi
exit 0
