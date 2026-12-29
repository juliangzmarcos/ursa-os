#!/bin/zsh
# lib.sh — lo común de lo que UrsaOS hace por su cuenta. Se carga con `source`, con TAREA puesta.
#
# Regla de todas (27 sep): SOLO MIRAN Y PREPARAN. Nunca cambian nada de quien usa el Mac: ni correos, ni calendario, ni
# recordatorios, ni ficheros suyos. Lo que encuentran lo dejan en estado/ y la app lo enseña. Los avisos, por avisos.py.

URSA="${0:A:h:h}"
# Quién es, sus carpetas, dónde está Claude y qué le importa del correo: todo sale de ursaos.json
NOMBRE="" RAIZ="" ORGANIZADOR="" ESTUDIOS="" DIARIO="" CLAUDE="" PRIVADO="" VEDADO="" ZONA="" CORREO="" CORREO_BUSCA="" CORREO_URGENTE="" CORREO_OTRO=""
eval "$(/usr/bin/python3 "$URSA/panel/config.py" --tareas)"
# Para que los hooks de Claude Code de sus carpetas no corran en las tareas: no les sirven y gastan tokens (5 oct).
export URSA_AUTOMATICA=1
ESTADO="${URSA_ESTADO:-$URSA/estado}"   # URSA_ESTADO: otra carpeta, para probar sin tocar la de verdad (20 dic)
LOG="$ESTADO/automaticas.log"
mkdir -p "$ESTADO"

log() { echo "$(date '+%F %T') [$TAREA] $*" >> "$LOG"; }

# Que estado/ no acumule (27 sep): borra los ficheros con fecha en el nombre
# (borrador-AAAA-MM-DD.json, revision-AAAA-MM-DD.md) de más de 30 días, y deja el registro en sus
# últimas 500 líneas. No toca automaticas.json, hoy.json ni correo-ultimo.md, que se reescriben solos.
limpiar_estado() {
  local dir="$1" viejos
  viejos=$(find "$dir" -maxdepth 1 -type f \( -name 'borrador-20??-??-??.json' -o -name 'revision-20??-??-??.md' \) -mtime +30 -print)
  [ -n "$viejos" ] && echo "$viejos" | while read -r f; do rm -f "$f"; done
  # El registro, con cerrojo y reescrito en su sitio (20 dic): el correo y la revisión del domingo arrancan a la vez y
  # las dos lo rotaban con el mismo automaticas.log.tmp; una vació el de la otra y se perdió todo el registro. Con -t 0,
  # si otra tarea tiene el cerrojo, esta no lo toca. En su sitio (sin mv), lo que otros escriben en él no se pierde.
  if [ -f "$dir/automaticas.log" ] && [ "$(wc -l < "$dir/automaticas.log")" -gt 500 ]; then
    /usr/bin/lockf -k -t 0 "$dir/.automaticas.lock" /bin/zsh -c 'u=$(tail -n 500 "$1") && print -r -- "$u" > "$1"' \
      _ "$dir/automaticas.log" 2>/dev/null
  fi
  [ -n "$viejos" ] && log "limpieza: $(echo "$viejos" | wc -l | tr -d ' ') fichero(s) de más de 30 días"
}
limpiar_estado "$ESTADO"

# Permisos de Calendario y Recordatorios: la tarea los pide ella misma la primera
# vez (si no, macOS no avisa y salen vacíos). Ver pedir-permisos.js. Queda apuntado en el registro.
# Tope de 90 s: el aviso de macOS se queda esperando respuesta, y de noche no hay nadie (27 sep).
log "permisos: $(perl -e 'alarm shift; exec @ARGV' 90 osascript -l JavaScript "$URSA/automaticas/pedir-permisos.js" 2>&1 || echo "sin respuesta en 90 s: se sigue")"

# Herramientas que puede usar el Claude de las tareas: SOLO leer. El conector de Gmail trae
# también enviar, reenviar, borrar, etiquetar… (comprobado el 27 sep): se prohíben una a una.
# ToolSearch: desde la versión de Claude Code del 10 oct, las herramientas de los conectores llegan
# «diferidas» y hay que cargarlas con él antes de usarlas. Solo carga su descripción: no lee ni escribe.
SOLO_LEER="Read Grep Glob ToolSearch mcp__claude_ai_Gmail__search_threads mcp__claude_ai_Gmail__get_thread mcp__claude_ai_Gmail__get_message"
# Las de escribir de Gmail, con los dos nombres que puede tener el conector (20 dic): `claude_ai_Gmail` y el que le ponga la
# app de Claude («correo» → «conector» en ursaos.json), que puede tener algún permiso dado en su carpeta. Con un
# solo nombre, si llegara con el otro, la prohibición no lo cubriría. También WebSearch (sacaría datos fuera).
GMAIL_ESCRIBE=(send_message reply forward create_draft update_draft delete_draft trash_message trash_thread
  untrash_message untrash_thread label_message label_thread unlabel_message unlabel_thread update_message_labels
  create_label delete_label update_label mark_message_spam mark_thread_spam unmark_message_spam unmark_thread_spam
  apply_sensitive_message_label apply_sensitive_thread_label download_gmail_attachment)
PROHIBIDAS=(Write Edit NotebookEdit WebFetch WebSearch)
for _s in claude_ai_Gmail $CORREO_OTRO; do
  for _h in $GMAIL_ESCRIBE; do PROHIBIDAS+=("mcp__${_s}__${_h}"); done
done
unset _s _h
# Lo privado y el diario (29 dic): no basta con no dárselo ni con pedirle que no lo lea. Con esto no puede abrirlo.
for _p in ${(f)VEDADO}; do PROHIBIDAS+=("Read(/$_p/**)"); done
unset _p
# Y las escrituras en Apple (24 nov): los permisos de la carpeta (el settings.local.json del organizador, como antes
# el de universidad) dejan usar clases.js y recordatorios.js enteros, y también valen en `claude -p`. Las tareas
# solo miran, así que se les cierran los modos que escriben. El aviso urgente lo crea el script (abajo), no Claude.
NUNCA_APPLE=(
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js crear:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js borrar:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js cambiar:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js crear:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js completar:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js borrar:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js reabrir:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js soloalahora:*)"
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js repetidos borrar:*)"
)

# Esperar a que el Mac esté despierto de verdad (15 oct). Con la tapa cerrada y sin cargador, macOS se
# despierta unos segundos a medias, sin pantalla (DarkWake), y ahí se lanza la tarea que tocaba: el
# Mac se vuelve a dormir con Claude a medio arrancar, y este sigue sin los conectores. Los 7 «sin Gmail»
# del 1.er intento del correo (11–15 oct) empezaron todos así (cruzado con `pmset -g log`). Despierto de
# verdad, `pmset -g systemstate` dice «Graphics»; a medias, no. Mientras duerme, la espera se congela; al
# despertar sigue, y da 15 s más para que vuelva el wifi. Si `pmset` no contesta, no espera.
esperar_despierto() {
  local antes=$(date +%s) espero=0 estado
  while estado=$(pmset -g systemstate 2>/dev/null) && [ -n "$estado" ] && [[ "$estado" != *Graphics* ]]; do
    espero=1; sleep 30
  done
  [ $espero = 1 ] || return 0
  sleep 15
  log "esperó a que el Mac despertara de verdad ($(( ($(date +%s) - antes + 59) / 60 )) min)"
}

# Esperar a que responda la API de Anthropic (28 oct). Despierto no es con red: el 28 oct se abrió la
# tapa a las 9:05:27, el correo arrancó 1 s después (ya había «Graphics», así que no esperó nada) y el
# 1.er intento dio «Can't reach the API server». Se mira siempre, cada 5 s y 3 min como mucho; vale
# cualquier respuesta HTTP (la raíz da 404). Sin respuesta en 3 min se llama igual: lo cubren los dos intentos.
esperar_api() {
  local antes=$(date +%s) espero=0
  until [ "$(curl -s -o /dev/null -m 5 -w '%{http_code}' https://api.anthropic.com 2>/dev/null)" != 000 ]; do
    espero=1
    if [ $(( $(date +%s) - antes )) -ge "${URSA_ESPERA_API:-180}" ]; then
      log "la API no responde en 3 min: se llama igual"; return 0
    fi
    sleep 5
  done
  [ $espero = 1 ] && log "esperó a que respondiera la API ($(( $(date +%s) - antes )) s)"
  return 0
}

# Cómo ve Claude Code el conector de Gmail, para el registro cuando un intento falla (28 oct): el 2.º
# intento de ese día llegó a la API y aun así no encontró Gmail, y no quedó nada con que saber por qué.
# `claude mcp list` comprueba cada conector (unos 4 s); tope de 60 s. Solo mira: no cambia nada.
# El token largo, de reserva (20 dic). El Claude de la terminal pierde la sesión cada ~30 días (20 nov y 20 dic, «OAuth
# session expired») y entonces fallan todas las tareas. Si se guarda un token de `claude setup-token` en el Llavero
# (servicio ursaos-claude), se usa SOLO cuando la sesión no está: con él puede que el correo no vea Gmail (no probado).
token_de_reserva() {
  perl -e 'alarm shift; exec @ARGV' 20 "$CLAUDE" auth status 2>/dev/null | grep -q '"loggedIn": true' && return 0
  local t
  t=$(security find-generic-password -a "$USER" -s ursaos-claude -w 2>/dev/null) && [ -n "$t" ] || return 0
  export CLAUDE_CODE_OAUTH_TOKEN="$t"
  log "sin sesión en la terminal: se usa el token de reserva del Llavero"
}

estado_gmail() {
  local l
  l=$(perl -e 'alarm shift; exec @ARGV' 60 "$CLAUDE" mcp list 2>&1 | grep -m1 "Gmail")
  log "conectores: ${l:-Gmail no aparece en «claude mcp list» (o no contestó en 60 s)}"
}

# claude_solo_lee <carpeta> <encargo> [herramientas Bash extra permitidas…]
# Lo que responde sale por la salida estándar: es el script quien lo guarda, no Claude.
# LEER=nada (antes de cargar lib.sh o de llamar): sin carpetas extra. El correo lee mensajes de cualquiera y no necesita
# ninguna. El diario no se le da a nadie (29 dic).
claude_solo_lee() {
  esperar_despierto
  esperar_api
  token_de_reserva
  local carpeta="$1" encargo="$2"; shift 2
  local leer_tambien=() dirs=()
  if [ "${LEER:-todo}" != nada ]; then
    leer_tambien=("$URSA")                           # estado/ (hoy.json, borradores de mañana…)
    # Las tareas corren en el organizador (24 nov): lo de los estudios (RECORDATORIOS.md, estudio.md…) se lee de allí. Nunca lo
    # personal entero: hay carpetas privadas.
    [ -n "$ESTUDIOS" ] && [ "$carpeta" != "$ESTUDIOS" ] && leer_tambien+=("$ESTUDIOS")
    [ -d "$RAIZ/memoria" ] && leer_tambien+=("$RAIZ/memoria")      # la memoria general: la citan las skills
  fi
  [ ${#leer_tambien} -gt 0 ] && dirs=(--add-dir "${leer_tambien[@]}")
  cd "$carpeta" || return 1
  # --permission-mode manual: si sus sesiones empiezan en modo automático, las tareas
  # no deben heredarlo (podría aprobar solo algo fuera de la lista): lo que no está, no se hace.
  "$CLAUDE" -p "$encargo" --no-session-persistence --model "${URSA_MODELO:-sonnet}" --permission-mode manual \
    "${dirs[@]}" \
    --allowedTools ${=SOLO_LEER} "$@" \
    --disallowedTools "${PROHIBIDAS[@]}" "${NUNCA_APPLE[@]}" < /dev/null 2>>"$LOG"   # sin nadie delante: no hay nada que leer por la entrada
}

# claude_dos_intentos <comprobación> <carpeta> <encargo> [herramientas Bash extra…]
# Como claude_solo_lee, pero la respuesta pasa por <comprobación>: una función de cada tarea que
# devuelve 0 si vale y, si no, escribe el motivo. Si no vale (sin internet, un error de la cuenta,
# una respuesta que no es lo pedido), lo apunta, espera 5 minutos y lo intenta otra vez (10 oct:
# 5 fallos sueltos en dos semanas). Saca la respuesta buena; si las dos fallan, devuelve 1 y deja
# en el registro «falló 2 veces: <motivo>» (lo que mira la comprobación de cada mañana). Sin cupo no espera: ver `sin_cupo`.
claude_dos_intentos() {
  local comprobar="$1" intento r motivo; shift
  for intento in 1 2; do
    r=$(claude_solo_lee "$@")
    if [ $? -ne 0 ]; then motivo="${r:-sin respuesta}"
    elif motivo=$("$comprobar" "$r"); then echo "$r"; return 0
    fi
    motivo=$(echo "${motivo:-sin respuesta}" | head -c 200 | tr '\n' ' ')
    [[ "$motivo" == *"sin Gmail"* ]] && (cd "$1" && estado_gmail)   # antes de la línea del resultado
    sin_cupo "$motivo" && return 1
    if [ $intento = 1 ]; then
      log "1.er intento sin éxito, se repite en 5 min: $motivo"
      sleep "${URSA_ESPERA:-300}"
    else
      es_de_la_sesion "$motivo" && avisar_sesion     # antes de la línea del resultado (la que mira el verificador)
      log "falló 2 veces: $motivo"
    fi
  done
  return 1
}

# Sin cupo de Claude, repetirlo a los 5 minutos no sirve (26 dic: el borrador falló así las dos veces). Claude dice a qué hora vuelve: se
# deja escrita, y el motor lanza la tarea otra vez entonces, si aún merece la pena (motor.py, `otra_vez`). Tres veces como mucho.
sin_cupo() {
  local hora
  [ -n "$URSA_MOTOR" ] && [ "${URSA_OTRA_VEZ:-0}" -lt 3 ] || return 1
  hora=$(/usr/bin/python3 "$URSA/automaticas/claude.py" vuelve "$1" 2>/dev/null)
  [ -n "$hora" ] || return 1
  echo "$hora" > "$ESTADO/otra-vez-$TAREA.txt"
  log "sin cupo de Claude: se repite en cuanto vuelva (${hora#* })"
}

# ¿Ha fallado por la sesión de Claude? Entonces fallarán todas hasta que vuelva a entrar.
es_de_la_sesion() { [[ "${1:l}" == *(authenticat|oauth|/login|not logged in|logged out|api key)* ]]; }

# Aviso de la sesión caducada (20 dic): por Telegram y en el Mac, una vez al día. Hasta ahora no se enteraba hasta el
# latido de las 9:15 del día siguiente (el 20 dic fallaron correo y revisión a las 20:00 y el borrador a las 22:30).
avisar_sesion() {
  local hoy r
  hoy=$(date +%F)
  [ "$(cat "$ESTADO/aviso-sesion.txt" 2>/dev/null)" = "$hoy" ] && return 0
  echo "$hoy" > "$ESTADO/aviso-sesion.txt"
  r=$(/usr/bin/python3 "$URSA/automaticas/avisos.py" mandar sesion 2>&1 | tail -1)
  log "aviso de la sesión: ${r:-sin respuesta}"
}

# Apunta la hora de esta ejecución en estado/automaticas.json (lo lee la app). Con $2, esa hora
# (el correo apunta la de cuando EMPEZÓ a mirar). 20 dic: con cerrojo y sin escribir a medias. Dos tareas que acaban a la
# vez podían leerlo a medio escribir, empezar de cero y borrar las horas de las demás (el resumen se habría vuelto a mandar).
marcar() {
  /usr/bin/python3 - "$ESTADO/automaticas.json" "$1" "${2:-}" <<'EOF'
import datetime, fcntl, json, os, sys, tempfile
ruta, clave, cuando = sys.argv[1], sys.argv[2], sys.argv[3]
carpeta = os.path.dirname(ruta)
with open(os.path.join(carpeta, ".automaticas.lock"), "a") as cerrojo:
    fcntl.flock(cerrojo, fcntl.LOCK_EX)
    try:
        with open(ruta, encoding="utf-8") as f:
            d = json.load(f)
    except (OSError, ValueError):
        d = {}
    if not isinstance(d, dict):
        d = {}
    d[clave] = cuando or datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
    fd, tmp = tempfile.mkstemp(dir=carpeta, prefix=".automaticas-", suffix=".json")
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(json.dumps(d, ensure_ascii=False, indent=1))
    os.chmod(tmp, 0o644)
    os.replace(tmp, ruta)
EOF
}

# La última vez que corrió una tarea ("" si nunca): para no repetir avisos.
ultima() {
  /usr/bin/python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1], encoding="utf-8")).get(sys.argv[2], ""))
except Exception: print("")' "$ESTADO/automaticas.json" "$1"
}

# Lo que se le dice (23 dic): avisar TIPO TÍTULO TEXTO. Por Telegram y en la app de UrsaOS, con palabras normales.
# Antes iba con osascript (salía el icono de Editor de Scripts) y como recordatorio de la lista "UrsaOS": no los miraba.
# Qué se le dice y qué no, en avisos.py. El texto va como argumento: una «\» o unas comillas no rompen nada.
avisar() {
  local r
  r=$(/usr/bin/python3 "$URSA/automaticas/avisos.py" mandar "$1" "$2" "$3" 2>&1 | tail -1)
  log "aviso: ${r:-sin respuesta}"
}
