# Tema 2 — Redes de difracción

## En una hoja

| Fórmula | Qué dice |
|---|---|
| d·sen θ = m·λ | Dónde cae cada máximo |
| R = m·N | Lo que separa dos colores: orden por rendijas |

- **Orden**: cuántas longitudes de onda de diferencia hay

## 1. Qué es una red (*diffraction grating*)

Muchísimas rendijas iguales y muy juntas: cientos por milímetro. Los máximos caen en los mismos ángulos que con dos,
pero son **mucho más finos**, y por eso sirve para separar colores.

- La `d` sale de las líneas por milímetro: con 500, `d = 1/500 mm = 2 µm`.
- El orden no puede ser el que quieras: `sen θ` no pasa de 1, así que `m ≤ d/λ`.

## 2. Separar dos colores: el poder de resolución (*resolving power*)

`R = λ/Δλ = m·N`, con `N` las rendijas iluminadas. Las dos líneas del sodio (589,0 y 589,6 nm) piden `R ≈ 982`: en el
primer orden hacen falta unas mil rendijas; en el segundo, la mitad.

## 3. En qué se diferencia de una sola rendija

Una rendija de ancho `a` tiene **mínimos** donde `a·sen θ = m·λ`. La red tiene ahí, con su `d`, **máximos**. La fórmula
es igual y dice lo contrario: es el fallo de siempre.

## 4. Un problema de redes, paso a paso

El enunciado casi siempre da las líneas por milímetro y el color, y pide un ángulo.

**Primero**, la separación: `d = 1/N`, con las líneas por metro. Con 600 por milímetro, 1,67 µm.

**Segundo**, el orden. Si no dice nada, el primero.

**Tercero**, el seno: `sen θ = m·λ/d`. Para 500 nm:

| Orden | sen θ | θ |
|---|---|---|
| 1 | 0,30 | 17,5° |
| 2 | 0,60 | 36,9° |
| 3 | 0,90 | 64,2° |

**Cuarto**, lo que se olvida: mirar si ese orden existe. El cuarto pediría un seno de 1,2, y no lo hay.

**Quinto**, la pantalla: a una distancia `L`, la mancha cae en `L·tan θ`. Con ángulos tan grandes no vale cambiar la tangente por el seno.
