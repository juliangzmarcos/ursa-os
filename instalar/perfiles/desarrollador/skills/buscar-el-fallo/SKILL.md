---
name: buscar-el-fallo
description: Encontrar por qué algo falla y arreglarlo de raíz, con método (verlo fallar, acotarlo, una idea cada vez y una prueba que lo vigile). Úsala cuando algo dé un error, no haga nada, vaya lento, falle solo a veces o «antes iba».
---

# Buscar el fallo

**No se cambia nada hasta saber la causa.** Un arreglo a ciegas tapa el fallo y suele traer otro.

## 1. Verlo fallar

- El error entero, desde la primera línea. Casi siempre dice el fichero y la línea, y casi nunca se lee.
- La orden o los pasos exactos que lo provocan, y cuántas veces de cada diez.
- **Si no consigues repetirlo, no lo arregles todavía.** Busca qué cambia cuando falla: los datos, la hora, el orden, la máquina, la versión.

## 2. Acotarlo

Parte por la mitad: ¿el dato llega bien hasta aquí? Y otra vez, en la mitad mala. Si antes iba, `git bisect` hace justo eso con los commits.
Quédate con el caso más pequeño que sigue fallando: muchas veces, al hacerlo pequeño, se ve solo.

## 3. Una idea, una comprobación

Dilo antes de hacerlo: «Creo que es **esto**, porque he visto **aquello**. Si es así, al hacer **esto otro** saldrá **tal cosa**».

- ¿No sale? La idea está fuera. **Deshaz lo que hayas tocado** antes de probar otra, o no sabrás qué ha hecho cada cosa.
- Tres ideas fuera seguidas: para. Cuenta qué has descartado y con qué prueba, y mira lo que estabas dando por hecho.

## 4. Arreglar la causa

El arreglo va donde nace el fallo, no donde se nota. Ni un `try` que se lo calla, ni una espera «por si acaso», ni un número que ajusta el
resultado. Después busca con `grep` si lo mismo pasa en otro sitio.

## 5. Que no vuelva

Una prueba que **falla sin el arreglo y pasa con él**. Compruébalo de verdad en los dos sentidos y enseña las dos salidas.

## 6. Contarlo

Tres líneas: qué pasaba, por qué, y qué lo vigila ahora. Si era una trampa en la que se volvería a caer, una línea en el `CLAUDE.md` del proyecto.
Y si no has llegado a la causa, dilo tal cual: «lo he evitado, no lo he entendido» también es información.
