# Los ficheros de estudio que UrsaOS entiende

De aquí salen la cuenta atrás, «El camino hasta los finales», los repasos, las tarjetas y la sala de examen. Son Markdown normal: lo que
importa es respetar las cabeceras de las tablas. Cada asignatura es una carpeta:

```
<asignatura>/
  README.md        profesorado, evaluación, temario y notas
  estudio.md       el mapa: cómo llevas cada tema y cada tipo de ejercicio
  plan-final.md    el plan de un examen (uno por examen)
  apuntes/         tema-1-….md · tema-2-….md · vocabulario.md · tarjetas.md
  material/        diapositivas y enunciados, por tema
  ejercicios/      hojas y soluciones
  examenes/        de otros años, y los simulacros
```

## El mapa: `estudio.md`

⬜ sin ver · 🔴 no lo entiende · 🟡 lo entiende, pero no le sale · 🟢 le sale solo (dos veces seguidas sin ayuda).

```markdown
# Óptica — mapa de estudio

## 🎯 Próximo examen: final (mar 12 ene)
- **Qué piden:** 2 h, a mano: tres problemas y diez preguntas tipo test.
- **Plan:** [plan-final.md](plan-final.md)

## Cómo la llevas
- Dibujar los rayos antes de escribir la fórmula le ayuda.

## Tema 1 — Ondas · 🟡
**Ya lleva bien:** sumar dos ondas en fase. **Le cuesta:** el desfase por camino (3 dic: olvidó el índice de refracción).

| Estado | Tipo de ejercicio | Cuánto cae | Practicar | Registro |
|---|---|---|---|---|
| 🟡 | **Interferencia de dos rendijas** | sale siempre, 3 puntos | hoja 2, 1 a 4 | 3 dic ❌ · 10 dic ✅ |
| ⬜ | **Red de difracción** | 5 de 8 exámenes | hoja 3 | |
```

## Las fechas: `00-general/RECORDATORIOS.md`

Una fila por cosa, en orden. La primera columna es la casilla: `[ ]` pendiente, `[x]` hecha. Si el título empieza por «Examen», sale la cuenta atrás.
Con el nombre de la asignatura, se sabe de cuál es.

```markdown
| Estado | Fecha | Hora | Qué | Dónde | Aviso |
|---|---|---|---|---|---|
| [ ] | 2026-11-20 | 23:59 | Entrega 1 de Óptica | campus | el día antes |
| [ ] | 2027-01-12 | 16:00 | Examen final de Óptica | aula 3 | una semana antes |
```

## El plan de un examen: `plan-<examen>.md`

`**Examen:**` con la fecha en `AAAA-MM-DD` dice si el plan sigue vigente. En el calendario, la primera columna es el día y la última, el ✓.
Los números en negrita son los de la tabla «Los bloques»: puede haber varios en una fila.

```markdown
# Plan — final de Óptica

**Examen:** 2027-01-12 · mar 12 ene, 16:00 · aula 3 · 2 h

## ▶️ Hoy toca
**Bloque 1** · sáb 26 dic, 11:00 · **Pendiente de antes:** nada

## Calendario
| Día | Hora | Bloque | Tiempo | ✓ |
|---|---|---|---|---|
| **Sáb 26 dic** | 11:00 | **1** · rendijas | 1 h 30 | |
| **Lun 28** | — | **2** · redes · **3** · polarización | 2 h 30 | |
| **Sáb 9 ene** | 10:00 | Simulacro | 2 h | |
| **Mar 12 ene** | 16:00 | 📝 **Examen** | | |

## Los bloques
| # | Bloque | Tipo | Tiempo |
|---|---|---|---|
| **1** | Interferencia de dos rendijas | 🟡 | 1 h 30 |
| **2** | Red de difracción | ⬜ | 1 h 30 |
| **3** | Polarización | 🟢 | 1 h |

### Bloque 1
- **Para acabar sabiendo:** calcular dónde cae cada máximo, y por qué.
- **Teoría:** apuntes, tema 1, § 2 · **Ejercicios:** hoja 2, 1 a 4 (solución: página 7)

## Simulacro
- 2 h, sin apuntes: [el que está preparado](examenes/2027-01-09-simulacro-final/LEEME.md)
```

## El simulacro: `examenes/AAAA-MM-DD-simulacro-<examen>/`

`enunciado.pdf` (o `.md`), `soluciones.pdf` (o `.md`) y un `LEEME.md`. 🔒 **Antes de hacerlo no se abre ni se comenta nada de dentro.**

```markdown
# Simulacro del final de Óptica
Sobre 10 puntos. Sin apuntes ni calculadora.
Reparto del tiempo: Test 20 · Problema 1 30 · Problema 2 30 · Problema 3 30 · Repaso 10.
```

## Lo que hay que saberse: `## En una hoja`, en cada `apuntes/tema-N-….md`

La app lo junta por temas y tapa las respuestas para decirlas antes de verlas: la segunda columna de una tabla y lo que va detrás de una negrita.

```markdown
# Tema 1 — Ondas

## En una hoja

| Fórmula | Qué dice |
|---|---|
| Δ = d·sen θ | la diferencia de camino entre dos rendijas |

- **Coherente**: luz que mantiene el mismo desfase todo el rato
```

Lo que haga a mano (un esquema, su formulario) se deja en `apuntes/` como foto o PDF, con un nombre que empiece por `formulario-` o `esquema-`.

## Las tarjetas: `apuntes/tarjetas.md`

```markdown
| Pregunta | Respuesta |
|---|---|
| ¿Qué pasa con las franjas si separas las rendijas? | Se juntan: la separación entre franjas va como 1/d |
```

## El vocabulario: `apuntes/vocabulario.md`

Solo si se estudia en otro idioma.

```markdown
| English | Español |
|---|---|
| diffraction grating | red de difracción |
```

## Las notas, en el `README.md` de la asignatura

```markdown
## Notas

| Parte | Peso | Nota | Mínimo |
|---|---|---|---|
| Prácticas | 20 % | 8,5 | |
| Final | 80 % | | 4 |
```
