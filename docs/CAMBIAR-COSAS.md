# Quiero cambiar…

Qué tocar para cada cosa, y con qué se comprueba. Las rutas de la app son dentro de `app/fuentes/`.

## Antes de empezar

```bash
python3 pruebas/todo.py rapidas     # las pruebas sin ventanas: unos segundos
python3 pruebas/todo.py             # todas, a la vez: un par de minutos
python3 pruebas/todo.py menus       # solo las que llevan «menus» en el nombre
```

Usan a Ada, una persona inventada: ni leen tus carpetas, ni tocan tu calendario, ni gastan Claude. Si algo falla, dicen qué y con qué orden se
repite. Con UrsaOS en marcha, un cambio en `panel/` o en `automaticas/` se nota solo a los pocos segundos: comprueba que arranca y, si no, sigue
con lo de antes. Para la app, `app/construir.sh --instalar` y volver a abrirla.

## Cómo se ve

| Quiero… | Toca |
|---|---|
| Cambiar un color, una letra o lo redondo que es todo | La ficha del mundo, en `mundos/estilo.swift`. `python3 pruebas/todo.py colores` dice si se lee y si se distingue con daltonismo |
| Otra variante de un mundo (otra tinta, otro neón) | Una línea en `variantes`, en su ficha |
| Que la portada de un mundo sea distinta | Su `…-hoy.swift`: `mundos/papel/papel-hoy.swift`, por ejemplo. Compone las partes de `paginas/hoy/` |
| Que los botones, los títulos o los avances de un mundo sean distintos | Lo que cambie, en su fichero principal (`mundos/papel/papel.swift`). La lista de lo que se puede dibujar es el protocolo `Mundo`, en `mundos/mundo.swift` |
| Lo que hay detrás del cierre del día, el rincón de estudio y las estrellas | `noche` y `cajaDeNoche` de ese mundo, en `mundos/noches.swift` |
| Lo que se ve en el modo mesa | `deLejos` de ese mundo, en su `…-lejos.swift`. Qué se dice (la hora, lo de ahora, lo que viene) es igual para todos: `mundos/de-lejos.swift` |
| De dónde salen los colores de una foto, en Carrete | `mundos/carrete/revelar.swift` (`tono` y `legibles`). Se comprueban solos: si no se leen, se oscurecen o se aclaran |
| **Un mundo nuevo** | Su `case` y su ficha en `mundos/estilo.swift`, su carpeta y su línea en `Mundos.todos`. Con eso ya funciona: lo que no dibuje sale de serie. Para la foto de Ajustes, `app/muestras.sh` |
| Un widget | `piezas/widgets.swift` lo dibuja; `app/widgets/pintor.swift` dice cuáles hay y de qué tamaño |

## Lo que sale en la app

| Quiero… | Toca |
|---|---|
| Una tarjeta nueva en «Hoy» | El dato: una función en el módulo de `panel/` que toque y su línea en `datos.todo()`. El dibujo: `paginas/hoy/tarjetas.swift` y su sitio en `paginas/hoy/hoy.swift` |
| Cambiar el orden de lo que toca hoy | Las reglas: `por_reglas`, en `panel/momento.py`. Lo que se le pide a Claude al pulsar «Reordenar»: `automaticas/reordenar.py` |
| Otra parte en el menú | Un `case` en `Modelo.Seccion` (`nucleo/modelo.swift`), su pantalla en `paginas/` y su línea en `paginas/pantalla.swift` |
| Otro botón que abra Claude con un mensaje | Una línea en `ACCIONES`, en `panel/acciones.py`: carpeta y mensaje. La app pide el nombre; nunca manda un comando |
| Que la app le pida otra cosa al panel | Una función y su línea en `LEER` o `HACER`, en `panel/rutas.py`, diciendo si solo vale desde este Mac |
| Qué encuentra «¿Qué no te sale?» | `panel/duda.py`: cómo se parte un apunte (`partir`), de qué trata cada apartado (`trata_de`) y qué cuenta más (`_puntua`). Con tus apuntes: `ursa duda "…"` |
| Qué cuenta como un recado en el WhatsApp de clase | `nucleo/grupo.swift`: las fechas, las aulas y los tipos son reglas. Lo que se le pide a la IA del Mac, en `nucleo/ia-local.swift` |
| Cada cuánto se mira lo que queda de Claude | `CADA` en `panel/cupo.py`. Lo pinta `paginas/cupo.swift` |
| Qué se cuenta en «Lo nuevo» al estrenar una versión | `mac/novedades.swift`: `grandes` (con dibujo) y `pequenas` |
| Qué noticias salen | Tus temas, en `ursaos.json` ([ajustes](AJUSTES.md)). Las fuentes y cómo puntúan, en `panel/noticias.py` |

## El chat y Telegram

| Quiero… | Toca |
|---|---|
| Otra orden, como `/hoy` | Su respuesta en `automaticas/respuestas.py`; cómo se pide, en `ATAJOS`, y que salga en el menú, en `MENU` (`automaticas/bot.py`) |
| Cómo habla, o qué sabe de ti al contestar | `INSTRUCCIONES` y `contexto`, en `automaticas/conversacion.py` |
| Que pueda proponer otro tipo de cambio | `automaticas/cambios.py`: cómo se comprueba, qué se enseña antes del «Sí» y cómo se deshace. Las tres cosas, siempre |
| Cuándo escribe sin que le hablen | `automaticas/propone.py` |

## Lo que hace por su cuenta

| Quiero… | Toca |
|---|---|
| Cambiar la hora de una tarea, o añadir otra | `PIEZAS`, en `automaticas/motor.py`. El interruptor de Ajustes sale solo |
| Qué lleva el resumen de la mañana | `automaticas/resumen.py` |
| Qué puede tocar el Claude de las tareas | `automaticas/lib.sh`. Solo miran y preparan: no se lo quites |

## La oficina

| Quiero… | Toca |
|---|---|
| Una habitación, otro nombre o que una carpeta sea privada | `areas`, en `ursaos.json` ([ajustes](AJUSTES.md)): ni una línea de código |
| Un tipo de habitación nuevo | Un `case` con sus colores y sus muebles en `edificio/salas.swift`, y su nombre en `SALAS`, en `panel/config.py` |
| Un mueble | `edificio/muebles.swift`. Se construye con las cajas y los tubos de `edificio/obra.swift` |
| Qué hacen los osos | `edificio/vida.swift` (quién está dónde) y `edificio/andares.swift` (cómo se mueven) |

## Un perfil o una skill

Una skill es un texto que Claude sigue cuando toca: `SKILL.md`, dentro de una carpeta con su nombre. La cabecera dice cuándo usarla, y es lo único que
ve hasta que la abre.

| Quiero… | Toca |
|---|---|
| Cambiar cómo me ayuda a estudiar, a repasar o a programar | Tu copia, en `.claude/skills/` de tu carpeta de estudios, de la del organizador o de la tuya de usuario. Es tuya: al poner UrsaOS al día no se pisa |
| Una skill nueva solo para mí | Pídesela a tu organizador: «convierte esto en una skill» (`nueva-skill`) |
| Una skill nueva para todos | Su carpeta en `instalar/perfiles/PERFIL/skills/` y su línea en `perfil.json` |
| **Otro perfil** (opositar, dar clase…) | Copia una carpeta de `instalar/perfiles/` y cambia `perfil.json`: nombre, frase, áreas, skills y primeros pasos. Sale solo en el instalador. Qué es cada campo, en `panel/perfiles.py` |
| Las carpetas que se proponen a quien empieza de cero | `instalar/perfiles/areas.json` |

`python3 pruebas/todo.py perfiles` comprueba que la cabecera se entiende, que no citan nada que no exista y que llegan a su sitio.

## El inglés

| Quiero… | Toca |
|---|---|
| Cambiar un texto que ya tiene traducción | El texto, y el suyo en `idiomas/en/textos/`. `python3 idiomas/traducir.py --faltan` dice cuáles faltan |
| Ver la edición inglesa | `python3 idiomas/traducir.py CARPETA`, y ahí dentro, como siempre. La rama `en` la rehace GitHub |
| Otro idioma | Otra carpeta como `idiomas/en`: [cómo se hace](../idiomas/en/LEEME.md) |

## Algo no va

| Pasa que… | Mira |
|---|---|
| No sé qué falla | `python3 instalar/instalar.py --comprobar`: lo repasa todo y dice qué hacer |
| La app dice que no puede ver el día | `panel/cache/servidor.log`, las últimas líneas. Para verlo en la terminal: `python3 panel/datos.py` |
| Un trozo sale vacío o con un aviso | Cada bloque va por su lado: su `error` está en `panel/cache/estado.json`, con el nombre del bloque |
| Una tarea no ha corrido | `python3 automaticas/motor.py --piezas` y `estado/automaticas.log` |
| El bot contesta raro | `python3 automaticas/bot.py --probar "/hoy"`: lo mismo, sin Telegram |
| He tocado `ursaos.json` y no hace caso | `python3 panel/config.py`: dice qué ha entendido y qué no |
| La app se cierra | Consola de macOS → Informes de errores → UrsaOS. Con eso, [cuéntamelo](../CONTRIBUIR.md) |

## Reglas de la casa

- **Nada cambia sin un «Sí».** Lo que se escriba en un calendario o en un fichero de la persona, se enseña antes y se puede deshacer.
- **Python, con el que trae el Mac** (3.9) y sin instalar nada. Swift, sin proyecto de Xcode.
- **Un dato, en un sitio.** Si algo sale en dos pantallas, se calcula una vez en `panel/`.
- **Si arreglas algo, deja la prueba que lo habría visto.** Un `pruebas/test_*.py` nuevo se encuentra solo; una de ratón, una línea en `RATON`, en `pruebas/todo.py`.
- Los nombres, en español, en minúsculas y diciendo qué es. La primera línea de cada fichero cuenta qué lleva.
