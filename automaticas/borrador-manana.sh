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
  log "tomorrow was already set up: nothing to do"; exit 0
fi

CIERRE="$ORGANIZADOR/.claude/skills/end-of-day/SKILL.md"
aviso_del_cierre() {   # haya salido el borrador o no: el cierre se puede hacer igual. Si se repite, ya se avisó la primera vez
  [ $TARDE = 1 ] || [ "${URSA_OTRA_VEZ:-0}" -gt 0 ] || avisar cierre "🌙 End of the day" "Two minutes: how today went, and tomorrow ready to go. It’s in the app; and if you’d rather talk it through, in the organizer."
}
if ! grep -qs "The automatic 22:30 draft" "$CIERRE"; then
  log "starting"
  esperar_despierto; esperar_api
  if r=$(/usr/bin/python3 "$URSA/automaticas/reordenar.py" --manana "$MANANA" 2>>"$LOG"); then marcar borrador; log "${r:-draft saved}"
  elif ! sin_cupo "$r"; then log "failed: ${r:-no answer}"; es_de_la_sesion "$r" && avisar_sesion; fi
  aviso_del_cierre; exit 0
fi

# Del diario, solo si hoy hay fichero (se crea al apuntar algo): qué pone no se mira, y Claude no puede abrirlo (lib.sh)
HUBO="there’s nothing in today’s log"
[ -f "$DIARIO/$(date -v-${TARDE}d '+%F').md" ] && HUBO="there are things in today’s log"
ENCARGO="Automatic UrsaOS task: $NOMBRE is NOT here.
Follow ${CIERRE/#$HOME/~}, § “The automatic 22:30 draft”:
only tomorrow’s part of steps 1 and 4 (the plan, without a promise), for $MANANA. Don’t ask anything, don’t
touch the calendar${PRIVADO:+ and don’t read ${PRIVADO/#$HOME/~}}.${DIARIO:+ Don’t read their diary either; knowing this is enough: $HUBO.} Answer ONLY with the JSON in the format of step 5.1,
but without the keys \"confirmado\" and \"levantarse\" (with \"frase\": they read it that morning in the summary, so
write it for today, “Today…”, not “Tomorrow…”). The keys stay in Spanish; the texts, in English.
The scripts, always with their literal path and from this folder (e.g. bash .claude/skills/organize/scripts/plazos.sh 3),
without \$S, cd or variables: otherwise the permission doesn’t match and it’s denied."

# Del primer «{» al último «}»: así da igual que venga entre ``` o con texto alrededor (29 sep: falló por eso)
json_de() { echo "$1" | /usr/bin/python3 -c 'import sys; t=sys.stdin.read(); i,j=t.find("{"),t.rfind("}"); print(t[i:j+1] if i>=0 and j>i else "")'; }
# Vale si trae un JSON que se pueda leer. Si no, el motivo es lo que contestó (9 oct: falló sin saber por qué).
borrador_vale() {
  json_de "$1" | /usr/bin/python3 -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null && return 0
  echo "it wasn’t JSON: $1"; return 1
}

log "starting"
if salida=$(claude_dos_intentos borrador_vale "$ORGANIZADOR" "$ENCARGO" \
  "Bash(osascript -l JavaScript .claude/skills/organize/scripts/clases.js listar:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organize/scripts/clases.js agenda:*)" \
  "Bash(bash .claude/skills/organize/scripts/plazos.sh:*)" \
  "Bash(bash .claude/skills/organize/scripts/areas.sh:*)" \
  "Bash(python3 .claude/skills/organize/scripts/estado-asignaturas.py:*)"); then
  json_de "$salida" > "$ESTADO/borrador-$MANANA.json"
  marcar borrador
  log "draft saved"
fi
aviso_del_cierre
exit 0
