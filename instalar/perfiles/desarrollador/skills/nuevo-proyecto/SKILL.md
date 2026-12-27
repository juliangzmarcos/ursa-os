---
name: nuevo-proyecto
description: Empezar un proyecto de programación bien desde el primer día, o poner en orden uno que ya existe (qué hace, la carpeta, git, el README, un CLAUDE.md, una prueba y lo primero que se puede enseñar). Úsala cuando diga de empezar, crear, montar u ordenar un proyecto, una app, un script o una web.
---

# Nuevo proyecto

## 1. Cinco preguntas, en un solo mensaje

Numeradas y con la respuesta que propones, para que baste con un «sí a todo»:

1. **Qué hace**, en una frase que entienda alguien que no programa.
2. **Para quién**, y en qué se notará que funciona.
3. **La versión más pequeña que ya sirve para algo.** La que se acaba en un par de tardes. Lo demás va a «Algún día».
4. **Con qué.** Lo que ya sepa usar, más una cosa nueva como mucho. Di qué se gana y qué se pierde con tu propuesta.
5. **Si será público.** Cambia lo que se puede guardar en git desde el primer commit.

## 2. Montarlo

1. La carpeta, en minúsculas y con guiones, donde estén sus proyectos. Nunca en el Escritorio, en Documentos ni en una carpeta que se
   sincronice: git y las carpetas sincronizadas se llevan mal.
2. `git init` y un `.gitignore` de su lenguaje **antes** de que haya una clave. Las claves, en `.env`; en `.env.ejemplo`, solo los nombres.
3. **`README.md`:** la primera frase es lo que hace (UrsaOS la enseña en Proyectos). Debajo, cómo se pone en marcha con una sola orden.
4. **`CLAUDE.md`,** corto: cómo se arranca, cómo se prueba, qué no se toca y qué está ya decidido, con su porqué.
5. **Una prueba,** aunque solo compruebe que arranca, y la orden que las pasa todas.
6. **Arráncalo y enséñalo funcionando.** Entonces, el primer commit.

Nada de carpetas vacías «por si acaso», ni tres herramientas de estilo para doscientas líneas.

## 3. `PLAN.md`: por dónde se sigue

- **Ahora:** una sola cosa, que se pueda acabar en un rato.
- **Después:** tres como mucho.
- **Algún día:** todo lo demás. Aquí van las ideas que salen a mitad, para no perder el hilo.

Cada vez que se cierre el rato, «Ahora» queda escrito para quien vuelva dentro de dos semanas, que será la misma persona sin acordarse de nada.

## 4. Si ya existe

Mira antes de tocar: arráncalo, pasa sus pruebas y lee la historia de git. Di qué hay, qué falta de la lista de arriba y **en qué orden lo
pondrías**. Un cambio cada vez, cada uno en su commit, y sin reescribir lo que funciona.
