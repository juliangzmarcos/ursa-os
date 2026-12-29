#!/bin/zsh
# borrador-manana.sh — a las 22:30 prepara el BORRADOR del plan de mañana y avisa del Cierre del día. No toca el calendario ni
# confirma nada: el cierre lo hace la persona, y la promesa de mañana la elige ella. Lo privado no se lee.
# Si la skill «cierre-del-dia» de su organizador dice cómo se hace el borrador, la sigue. Si no (la que viene con UrsaOS no lo dice), lo ordena Claude
# sin herramientas (reordenar.py --manana).
# Si esa noche ya se hizo el cierre con el botón, no hace nada y no gasta cupo.
TAREA=borrador
source "$(dirname "$0")/lib.sh"

# Si llega tarde (el Mac dormido o la app cerrada a las 22:30), el día que falta por ordenar ya es hoy
TARDE=0; [ $(date +%-H) -lt 14 ] && TARDE=1
MANANA=$(date -v+$((1 - TARDE))d '+%F')
if [ -f "$ESTADO/hoy.json" ] && grep -q "\"fecha\": *\"$MANANA\"" "$ESTADO/hoy.json"; then
  log "mañana ya estaba preparado: no se hace nada"; exit 0
fi

CIERRE="$ORGANIZADOR/.claude/skills/cierre-del-dia/SKILL.md"
aviso_del_cierre() {   # haya salido el borrador o no: el cierre se puede hacer igual. Si se repite, ya se avisó la primera vez
  [ $TARDE = 1 ] || [ "${URSA_OTRA_VEZ:-0}" -gt 0 ] || avisar cierre "🌙 Cierre del día" "Dos minutos: lo de hoy, y mañana ya preparado. Está en la app; y si prefieres hablarlo, en el organizador."
}
if ! grep -qs "El borrador automático de las 22:30" "$CIERRE"; then
  log "empieza"
  esperar_despierto; esperar_api
  if r=$(/usr/bin/python3 "$URSA/automaticas/reordenar.py" --manana "$MANANA" 2>>"$LOG"); then marcar borrador; log "${r:-borrador guardado}"
  elif ! sin_cupo "$r"; then log "falló: ${r:-sin respuesta}"; es_de_la_sesion "$r" && avisar_sesion; fi
  aviso_del_cierre; exit 0
fi

# Del diario, solo si hoy hay fichero (se crea al apuntar algo): qué pone no se mira, y Claude no puede abrirlo (lib.sh)
HUBO="hoy no hay nada en la bitácora"
[ -f "$DIARIO/$(date -v-${TARDE}d '+%F').md" ] && HUBO="hoy sí hay cosas en la bitácora"
ENCARGO="Tarea automática de UrsaOS: $NOMBRE NO está delante.
Sigue ${CIERRE/#$HOME/~}, § «El borrador automático de las 22:30»:
solo la parte de mañana de los pasos 1 y 4 (el plan, sin promesa), para el $MANANA. No preguntes nada, no
toques el calendario${PRIVADO:+ y no leas ${PRIVADO/#$HOME/~}}.${DIARIO:+ Su diario tampoco se lee; con saber esto basta: $HUBO.} Responde SOLO con el JSON del formato del paso 5.1,
pero sin las claves \"confirmado\" y \"levantarse\" (con \"frase\": la lee él esa mañana en el resumen, así
que escríbela para hoy, «Hoy…», no «Mañana…»).
Los scripts, siempre con su ruta literal y desde esta carpeta (p. ej. bash .claude/skills/organizar/scripts/plazos.sh 3),
sin \$S, cd ni variables: si no, el permiso no casa y se deniega."

# Del primer «{» al último «}»: así da igual que venga entre ``` o con texto alrededor (29 sep: falló por eso)
json_de() { echo "$1" | /usr/bin/python3 -c 'import sys; t=sys.stdin.read(); i,j=t.find("{"),t.rfind("}"); print(t[i:j+1] if i>=0 and j>i else "")'; }
# Vale si trae un JSON que se pueda leer. Si no, el motivo es lo que contestó (9 oct: falló sin saber por qué).
borrador_vale() {
  json_de "$1" | /usr/bin/python3 -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null && return 0
  echo "no era un JSON: $1"; return 1
}

log "empieza"
if salida=$(claude_dos_intentos borrador_vale "$ORGANIZADOR" "$ENCARGO" \
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js listar:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js agenda:*)" \
  "Bash(bash .claude/skills/organizar/scripts/plazos.sh:*)" \
  "Bash(bash .claude/skills/organizar/scripts/areas.sh:*)" \
  "Bash(python3 .claude/skills/organizar/scripts/estado-asignaturas.py:*)"); then
  json_de "$salida" > "$ESTADO/borrador-$MANANA.json"
  marcar borrador
  log "borrador guardado"
fi
aviso_del_cierre
exit 0
