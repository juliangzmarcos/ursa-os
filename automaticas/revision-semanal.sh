#!/bin/zsh
# revision-semanal.sh — el domingo a las 20:00 PREPARA la revisión semanal (skill «organizar» § 6, si su organizador la tiene)
# y el repaso del diario, sin cambiar nada: lo deja en estado/revision-AAAA-MM-DD.md para hacerla con Claude.
TAREA=revision
source "$(dirname "$0")/lib.sh"

HOY=$(date '+%F')
ENCARGO="Automatic UrsaOS task: $NOMBRE is NOT here and nothing gets changed.
Prepare the weekly review from the organize skill (§ 6, in .claude/skills/organize/6-weekly-review.md) in READ-ONLY MODE: what got done this
week, what still needs a slot, what’s coming next week. If there are entries in
${${DIARIO:-their diary}/#$HOME/~}/, add three lines: what went well, what keeps coming back and one suggestion.
No lectures and no lists of what they didn’t do. Answer only with the text in markdown (25 lines
at most), in English, starting with '# Weekly review'.
The scripts, always with their literal path and from this folder (e.g. bash .claude/skills/organize/scripts/plazos.sh 7),
without \$S, cd or variables: otherwise the permission doesn’t match and it’s denied.
Apple’s Reminders, only with recordatorios.js 7 (what’s overdue and what’s next)."

revision_vale() { echo "$1" | grep -q '^# Weekly review' && return 0; echo "$1"; return 1; }

[ -f "$ORGANIZADOR/.claude/skills/organize/6-weekly-review.md" ] || exit 0
log "starting"
salida=$(claude_dos_intentos revision_vale "$ORGANIZADOR" "$ENCARGO" \
  "Bash(bash .claude/skills/organize/scripts/areas.sh:*)" \
  "Bash(bash .claude/skills/organize/scripts/plazos.sh:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organize/scripts/recordatorios.js 7)" \
  "Bash(python3 .claude/skills/organize/scripts/estado-asignaturas.py:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organize/scripts/clases.js listar:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organize/scripts/clases.js agenda:*)") || exit 0
# Desde el título (20 dic): si viene con texto delante o entre ```, se guarda solo la revisión
echo "$salida" | sed -n '/^# Weekly review/,$p' | sed '/^```[a-z]*[[:space:]]*$/d' > "$ESTADO/revision-$HOY.md"
marcar revision
log "review ready"
# Sin aviso (23 dic): solo llega lo urgente, el Cierre del día y lo que haya que arreglar a mano.
exit 0
