---
name: montar-el-curso
description: Montar el curso o el cuatrimestre con una foto del horario, las guías docentes y el calendario de exámenes, o añadir una asignatura suelta. Crea las carpetas, la evaluación, las fechas y el horario para el Calendario. Úsala al empezar un curso, cuando pase un horario o una guía docente, o cuando diga de añadir una asignatura.
---

# Montar el curso

De una foto del horario, las guías y el calendario de exámenes sale todo lo que UrsaOS necesita. **Cinco minutos de la persona; el resto es
tuyo.** Los formatos de los ficheros, en `00-general/formatos.md`; si no está, cópialo de `${CLAUDE_SKILL_DIR}/formatos.md`.

## 1. Qué hace falta

Mira antes si ya está en la carpeta. Lo que no, pídelo todo junto. Vale una foto, una captura, un PDF o dictarlo:

1. **El horario** de clase.
2. **La guía docente** de cada asignatura, o al menos cómo se evalúa.
3. **El calendario**: de qué día a qué día hay clase, los festivos y los exámenes.

Si falta algo se sigue con lo que hay, y al final dices qué queda por poner.

## 2. Enseña lo que has entendido, en un solo mensaje

Antes de escribir nada, dos tablas cortas: las **asignaturas** (cómo se evalúa cada una, sus mínimos y su examen) y el **horario**. Lo que no se
lea bien va con ❓ y tu propuesta. Comprueba tú, sin que te lo pidan:

- que los pesos de cada asignatura sumen 100;
- que no haya dos clases a la vez;
- que el día de la semana de cada examen cuadre con su fecha.

Un solo «¿está bien así?», y a montarlo.

## 3. Montarlo

1. **Cada asignatura:** `ursa asignatura "Historia del Arte"`, siempre. Crea su carpeta y la apunta en los ajustes, para que se la reconozca en el
   calendario y en las tareas. No abre ni instala nada, y no pisa lo que ya haya.
2. **Su `README.md`:** profesorado, temario y la tabla **Notas**, con cada parte, su peso y su mínimo. De ahí sale «¿Qué nota necesito?».
   Las normas de la asignatura (asistencia, retrasos, qué se puede usar), en una línea cada una.
3. **Su mapa, `estudio.md`:** los temas, en ⬜. Los tipos de ejercicio llegan con las clases: no te los inventes.
4. **Las fechas,** a `00-general/RECORDATORIOS.md`, con su casilla `[ ]` delante. Un examen empieza por «Examen»: así sale la cuenta atrás.

`ursa` es la orden de UrsaOS y vive fuera de esta carpeta: lánzala sin buscarla antes, y si pide permiso, es normal. Si no está, sigue sin ella y
crea tú la carpeta de cada asignatura, con `apuntes/`, `material/`, `ejercicios/` y `examenes/`.

## 4. El horario, al Calendario

Si su centro da un enlace para suscribirse al horario, mejor eso: se pone al día solo. Si no, escribe `00-general/horario.md`:

```markdown
# Horario

**Clases:** del 2026-09-07 al 2026-12-18
**Sin clase:** 2026-10-12 · del 2026-12-07 al 2026-12-08

| Día | De | A | Qué | Aula |
|---|---|---|---|---|
| Lunes | 09:00 | 10:45 | Historia del Arte | 2.1 |
| 2027-01-12 | 16:00 | 18:00 | Examen de Historia del Arte | 3.1 |
```

Una fila con un día de la semana se repite hasta que acaban las clases; una con fecha pasa una sola vez. Y conviértelo:

`/usr/bin/python3 "${CLAUDE_SKILL_DIR}/horario.py" 00-general/horario.md`

Deja al lado `horario.ics`, dice qué día de la semana cae cada examen y avisa de lo que no cuadre. **Lo abre la persona** con doble clic. Cuando el Calendario pregunte dónde ponerlo, que
elija un calendario nuevo y lo llame **Clases**: si algo sale mal, se borra ese calendario y listo. Después, `ursa calendario "Clases" clase`.

## 5. Acabar

- Di en tres líneas qué queda montado, qué falta por poner y cuál es la primera fecha que llega.
- Si queda media hora, ofrece empezar por una asignatura: qué se hace la primera semana.
- Si no sabe por dónde se estudia cada cosa, está la skill `estudiar`; para los apuntes, `apuntes-de-clase`.

**Una asignatura suelta** es lo mismo, solo con ella. **Un cuatrimestre nuevo**, también: lo del anterior se queda donde está.
