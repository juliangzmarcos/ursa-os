# Instalar UrsaOS con tu IA

Abre Claude Code o Codex en tu Mac, copia todo lo que hay dentro del recuadro y pégalo.

````text
Quiero instalar UrsaOS en este Mac (https://github.com/juliangzmarcos/ursa-os). Guíame tú, en español, con mensajes cortos y de una pregunta en una.

REGLAS
- No cambies, muevas ni borres ningún fichero mío. El instalador solo crea lo que falta; si algo no cuadra, para y dímelo.
- No abras mis ficheros para decidir: bastan los nombres de las carpetas.
- Nunca me pidas contraseñas ni claves por el chat.
- No escribas nada hasta que yo haya visto la lista del paso 5 y te diga que sí.
- Los pasos 2, 5 y 6 son órdenes ya hechas: úsalas tal cual, no las sustituyas por otras tuyas.

PASOS
1. Si no está, descárgalo en ~/ursa-os (nunca en Documentos, Escritorio, Descargas ni iCloud):
   git clone https://github.com/juliangzmarcos/ursa-os.git ~/ursa-os
   Entra en esa carpeta y lee README.md y docs/PRIVACIDAD.md. Explícame en cuatro líneas qué hace y qué sale de mi Mac.
   Ofréceme verlo antes con datos inventados (python3 pruebas/demo.py --ver): abre la app y espera a que yo la cierre.
2. Mira si el Mac está listo:
   python3 instalar/instalar.py --mirar
   Si falta algo marcado como "hace_falta", dime cómo ponerlo y espera.
3. Pregúntame, de una en una:
   a) mi nombre y a qué me dedico (una línea);
   b) para qué lo quiero: ESTUDIAR, PROGRAMAR, las dos cosas o ninguna. Cada una trae sus skills (instrucciones que tú seguirás cuando toque): dime
      cuáles en una línea por skill, leyendo instalar/perfiles/estudiante/perfil.json e instalar/perfiles/desarrollador/perfil.json;
   c) si quiero EMPEZAR UNA CARPETA NUEVA (por ejemplo ~/dev) o USAR UNA QUE YA TENGO, y cuál;
   d) si uso una que ya tengo: pasa  python3 instalar/instalar.py --mirar LA_CARPETA  y, con los NOMBRES que salgan, propón qué carpetas merecen ser
      una habitación de la oficina. Como mucho 12. No cojas la que solo agrupa a otras, ni pruebas, ni copias;
      si empiezo de cero, propón de 4 a 6 áreas según lo que te he contado. Si estudio tiene que haber una para los estudios, y si programo, una
      para los proyectos (con "sala": "taller");
   e) cuáles son privadas (UrsaOS no las mira nunca) y cuáles discretas (salud, familia: se ve que existen, no lo que hay);
   f) si estudio: en qué carpeta. Las asignaturas, si me las sé de memoria; si no, luego las montas tú con una foto del horario;
   g) mi ciudad, para el tiempo, y dos o tres temas para las noticias. Todo esto es opcional;
   h) cómo quiero que se vea: Bosque, Papel, Ciudad, Periódico, Consola o Salidas. Enséñame las fotos de app/muestras/.
4. Escribe mis respuestas en ~/ursa-respuestas.json con la forma de instalar/respuestas.ejemplo.json.
   "perfiles" es una lista con "estudiante", "desarrollador", las dos o ninguna. Las "carpeta" van contadas desde la raíz. "sala" es una de: biblioteca, gimnasio, enfermeria, banco, despacho, garaje, salon, taller, oficina.
   "palabras" son las raíces, en minúsculas y sin tildes, con las que yo hablaría de eso.
5. Enséñame lo que va a hacer, en una tabla corta que separe lo nuevo de lo que ya tengo:
   python3 instalar/instalar.py --plan ~/ursa-respuestas.json
   Pregúntame si adelante. Si quiero cambiar algo, vuelve al paso 4.
6. Con mi sí:
   python3 instalar/instalar.py --hacer ~/ursa-respuestas.json
   Tarda unos minutos, porque la app se construye aquí. macOS me pedirá permiso para el Calendario a nombre de «python3», que es con lo que lo lee UrsaOS: avísame antes.
7. Comprueba que va:
   python3 instalar/instalar.py --comprobar
   Si sale algún ⚠️, arréglalo o dime qué tengo que hacer yo. Luego borra ~/ursa-respuestas.json, que es tuyo.
8. Ofréceme el primer paso de cada perfil que haya elegido ("empezar", en su perfil.json) y hazlo conmigo si quiero.
   Termina con tres frases: cómo abrir la app, cómo hablar con mi organizador y cómo quitarlo todo (python3 instalar/instalar.py --quitar).
   Si quiero Telegram, sigue conmigo docs/telegram.md.
````

¿Algo ha ido mal? [Cuéntamelo](../../issues/new/choose) y pega lo que salga de `python3 instalar/instalar.py --comprobar`. No lleva datos tuyos más allá de los nombres de tus carpetas: míralo antes de mandarlo.
