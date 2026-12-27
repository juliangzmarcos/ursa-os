---
name: nueva-skill
description: Convertir algo que se repite (una forma de hacer, un formato, unos pasos) en una skill, para no volver a explicarlo. Úsala cuando diga «siempre te tengo que explicar», «hazlo como la otra vez» o «guárdate esto», o cuando pida crear o cambiar una skill.
---

# Nueva skill

Una skill es una hoja de instrucciones que Claude abre solo cuando toca. Merece la pena cuando algo se ha explicado ya dos veces.

## 1. Saca la receta de lo que ya ha pasado

Mejor de esta conversación que de la nada: qué pidió, **qué corrigió** y cómo quedó cuando quedó bien. Las correcciones son la parte que más vale.
Enséñasela en cinco líneas y que diga si falta algo.

## 2. Dónde va

- En `.claude/skills/<nombre>/SKILL.md` de la carpeta donde se usa.
- Si sirve en todos sus proyectos, en `~/.claude/skills/<nombre>/SKILL.md`. Un proyecto con su propio git no ve las de la carpeta de arriba.

## 3. Cómo se escribe

```markdown
---
name: acta-de-reunion
description: Pasar a limpio las notas de una reunión, con lo decidido y quién hace qué. Úsala cuando diga de hacer un acta o pase notas de una reunión.
---

# El acta de una reunión
…los pasos, en orden; lo que nunca se hace; y un ejemplo de cómo queda bien.
```

- **La `description` decide si salta.** Es lo único que Claude ve hasta que la abre: qué hace y cuándo, con las palabras que usaría la persona.
- Menos de sesenta líneas. Di el porqué de cada regla rara: así acierta también en el caso que no está escrito.
- Lo que cambia cada vez (fechas, nombres, notas) no va aquí: va en un fichero, y la skill dice cuál.
- Si una parte es siempre una cuenta igual, mejor un programa pequeño al lado que pedírsela de cabeza.

## 4. Pruébala

En una conversación nueva, en esa carpeta y con una frase normal, sin nombrarla. ¿Ha saltado? ¿Ha hecho lo que tocaba? Si no, casi siempre es la
`description`. Y a partir de ahí, cuando algo no salga como quiere, **se cambia la skill**, no solo la respuesta.
