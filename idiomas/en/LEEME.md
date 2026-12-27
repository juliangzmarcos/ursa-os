# La edición en inglés

UrsaOS se escribe en español, y lo inglés **sale de ahí**: `python3 idiomas/traducir.py CARPETA` hace el árbol entero. Solo cambia lo que lee una persona; el código, los comentarios
y los nombres de los ficheros se quedan igual. Al subir algo a `main`, GitHub rehace la rama `en`.

| Fichero | Qué es |
|---|---|
| `textos/*.txt` | Por fichero, cada texto y debajo, con una tabulación, el suyo. `=` es que se queda igual. Con `»` delante es un trozo de código, comillas incluidas |
| `ficheros/` | Los que se traducen enteros (guías, skills, plantillas, los datos de Ada), con la misma ruta que el original |
| `nombres.json` | Lo que cambia de nombre: lo que se abre con doble clic, las guías, los mundos y las skills |
| `huellas.json` | De qué versión del original salió cada fichero entero. Lo pone `--huellas`, después de repasarlo |

**Has cambiado un texto:** `python3 idiomas/traducir.py --faltan` dice cuáles no tienen traducción y qué ficheros enteros han cambiado desde que se tradujeron.

**Otro idioma:** otra carpeta como esta. Lo delicado no son las frases, son las expresiones que entienden lo que escribe la persona («mañana a las cinco»): sus comprobaciones
están en `ficheros/app/fuentes/pruebas/pruebas.swift`.

## Cómo se dice

Sin tecnicismos, corto y sin reñir, como en español. Inglés neutro, con fechas a la británica («Mon 28 Dec»), 24 horas y la semana desde el lunes. Comillas “ ” y apóstrofo ’.

| | | | |
|---|---|---|---|
| Hoy · Today | Semana · Week | Plazos · Deadlines | Repaso · Review |
| Avisos · Alerts | Oficina · Office | Organizador · Organizer | Capturas · quick notes |
| Cierre del día · End of the day | Modo mesa · Desk mode | Modo discreto · Private mode | área discreta · Discreet |
| simulacro · mock exam | bloque · block | hueco · slot (libre: free) | recolocar · reschedule |
| apuntes · notes | tarjetas · flashcards | cuatri · term | recuperación · resit |
| cupo · quota | buzón · suggestion box | promesa · promise | se quedó atrás · left behind |

Los mundos: Forest, Paper, City, Newspaper, Console, Departures y Film. Las claves de los ficheros de datos (`nombre`, `carpeta`, `sala`…) no se traducen: las lee el programa.
