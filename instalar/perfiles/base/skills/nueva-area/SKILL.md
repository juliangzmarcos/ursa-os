---
name: nueva-area
description: Montar una carpeta nueva para una parte de su vida (la música, una oposición, la casa, un negocio), con sus instrucciones y su habitación en la oficina de UrsaOS. Úsala cuando diga de crear un área, una carpeta o un agente nuevo, o cuando algo no tenga sitio en ninguna.
---

# Nueva área

## 1. ¿Hace falta?

`ursa quien "…"` dice si ya la lleva alguien. Un área es algo de lo que va a hablar muchas veces. Un proyecto suelto va dentro de proyectos, y una duda
de una tarde no necesita carpeta.

## 2. Cuatro cosas, con tu propuesta

1. **Cómo se llama** y su emoji.
2. **Para qué es,** en una línea. Es lo que lee UrsaOS para saber a quién mandar cada cosa.
3. **Con qué palabras hablaría de ella** («riego, tomates, semillas»).
4. **Quién la ve.** *Normal*. *Discreta*: se ve que existe, no lo que hay dentro (salud, familia). *Privada*: UrsaOS no la mira nunca, ni la busca, ni
   sale en Telegram. Si dudas, propón la que menos enseña.

## 3. Crearla

`ursa area "Huerto" "plantar, regar y qué toca cada mes" --emoji 🥕 --palabras "huerto, tomate, riego, semilla" --sala taller`

- Con `--carpeta personal/huerto` va dentro de otra. Con `--discreta` o `--privada`, lo de arriba.
- Salas que hay: biblioteca, gimnasio, enfermeria, banco, despacho, garaje, salon, taller y oficina.
- Crea la carpeta con su `CLAUDE.md` y estrena habitación en la oficina. No toca nada que ya exista.

## 4. Que sepa algo desde el primer día

Una entrevista corta, de tres o cuatro preguntas: qué quiere conseguir, qué ha probado ya, qué no soporta y con qué se empieza. Lo que conteste va a
su `CLAUDE.md`, en «Lo que conviene saber». Corto: lo que no cambie lo que haces, no lo pongas.

Si ahí se va a repetir siempre lo mismo, ofrece la skill `nueva-skill`.
