---
name: antes-de-subir
description: Repasar lo cambiado antes de guardarlo o subirlo a git (claves y datos personales, restos, pruebas, y un mensaje que se entienda). Úsala cuando diga de hacer commit, subir, abrir un pull request, publicar un repositorio o «repásalo antes».
---

# Antes de subir

Por orden. Si algo del primer punto sale mal, se para ahí.

## 1. Lo que no puede salir

Mira lo que de verdad va dentro: `git status`, `git diff` y también **los ficheros nuevos**.

- Claves, tokens, contraseñas, `.env`, certificados.
- Datos de personas: correos, teléfonos, nombres, rutas con su usuario (`/Users/…`), capturas de pantalla con algo personal.
- Ficheros enormes, o que se generan solos.

**Si el repositorio se va a hacer público, mira también la historia** (`git log -p`): lo que se borró en un commit sigue en el anterior. Una clave
que ya se subió no se arregla borrándola: hay que cambiarla por otra.

## 2. Lo que sobra

Mensajes de depurar, código comentado, un fichero de pruebas suelto, cambios que no tienen que ver. Lo que sea de otra cosa, en su propio commit.

## 3. Que funcione

Pasa las pruebas y arráncalo. Di **qué has comprobado y qué no**. Si algo falla y ya fallaba antes, dilo también.

## 4. Leerlo como si fuera de otra persona

¿Qué lo rompe? Vacío, repetido, enorme, con tildes, sin conexión, dos veces a la vez, a medianoche. Lo que encuentres, de más a menos grave, con
fichero y línea y un caso concreto. Sin opiniones de estilo si no te las piden.

## 5. El mensaje

Una idea por commit. La primera línea dice **qué cambia para quien lo usa**; debajo, el porqué si no es evidente. «Arreglos varios» no ayuda a
nadie dentro de seis meses.

## 6. Subirlo, con su sí

Enseña antes el resumen: qué ficheros, a qué rama y a qué repositorio. Publicar, abrir el pull request o subir a `main` **lo confirma la persona**.
Nunca `--force` en una rama que use alguien más.
