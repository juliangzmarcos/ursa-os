#!/bin/zsh
# revision-semanal.sh — el domingo a las 20:00 PREPARA la revisión semanal (skill «organizar» § 6, si su organizador la tiene)
# y el repaso del diario, sin cambiar nada: lo deja en estado/revision-AAAA-MM-DD.md para hacerla con Claude.
TAREA=revision
source "$(dirname "$0")/lib.sh"

HOY=$(date '+%F')
ENCARGO="Tarea automática de UrsaOS: $NOMBRE NO está delante y no se cambia nada.
Prepara la revisión semanal de la skill organizar (§ 6, en .claude/skills/organizar/6-revision-semanal.md) en MODO SOLO LECTURA: qué se hizo esta
semana, qué quedó por colocar, qué viene la semana que viene. Añade, si hay entradas en
${${DIARIO:-su diario}/#$HOME/~}/, tres líneas: lo que fue bien, lo que se repite y una propuesta.
Sin sermones ni listas de lo que no hizo. Responde solo con el texto en markdown (máximo 25
líneas), empezando por '# Revisión de la semana'.
Los scripts, siempre con su ruta literal y desde esta carpeta (p. ej. bash .claude/skills/organizar/scripts/plazos.sh 7),
sin \$S, cd ni variables: si no, el permiso no casa y se deniega.
Recordatorios de Apple, solo con recordatorios.js 7 (lo vencido y lo próximo)."

revision_vale() { echo "$1" | grep -q '^# Revisión' && return 0; echo "$1"; return 1; }

[ -f "$ORGANIZADOR/.claude/skills/organizar/6-revision-semanal.md" ] || exit 0
log "empieza"
salida=$(claude_dos_intentos revision_vale "$ORGANIZADOR" "$ENCARGO" \
  "Bash(bash .claude/skills/organizar/scripts/areas.sh:*)" \
  "Bash(bash .claude/skills/organizar/scripts/plazos.sh:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/recordatorios.js 7)" \
  "Bash(python3 .claude/skills/organizar/scripts/estado-asignaturas.py:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js listar:*)" \
  "Bash(osascript -l JavaScript .claude/skills/organizar/scripts/clases.js agenda:*)") || exit 0
# Desde el título (20 dic): si viene con texto delante o entre ```, se guarda solo la revisión
echo "$salida" | sed -n '/^# Revisión/,$p' | sed '/^```[a-z]*[[:space:]]*$/d' > "$ESTADO/revision-$HOY.md"
marcar revision
log "revisión preparada"
# Sin aviso (23 dic): solo llega lo urgente, el Cierre del día y lo que haya que arreglar a mano.
exit 0
