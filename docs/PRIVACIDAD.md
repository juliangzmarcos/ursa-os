# Privacidad y seguridad

UrsaOS ve cosas muy tuyas: tu calendario, tus tareas y con quién hablas de qué. Esto es lo que hace con ellas.

## Qué sale de tu Mac, y adónde

| Cuándo | Adónde | Qué va |
|---|---|---|
| Hablas en el chat o abres una sesión | **Anthropic**, con tu cuenta de Claude Code | Tu mensaje, tu día (eventos, tareas y plazos) y lo último que habéis hablado. Nunca lo de áreas privadas |
| Pulsas «Reordenar» en Hoy | Anthropic | Tu calendario de hoy y de mañana, la lista de hoy, tus exámenes y los minutos que llevas estudiados. Nunca lo de áreas privadas |
| Pulsas «Que lo mire Claude» al instalar | Anthropic | Los nombres de tus carpetas. Nada de lo que hay dentro |
| Tienes el bot puesto | **Telegram** | Lo que le escribes, lo que te contesta y el resumen de la mañana |
| Sale el tiempo | Open-Meteo | Las coordenadas del centro de tu ciudad, si la pusiste |
| Cada 4 horas | Las webs de noticias | Nada tuyo: se baja su portada pública, y se elige en tu Mac |
| Enlazas tu iPhone | **Tu iCloud Drive** | Tu día y lo que pides desde el teléfono, en sobres cifrados que solo abren tu Mac y tu iPhone |
| Mandas algo al buzón | GitHub, en tu navegador | Lo que escribes. Lo ves y lo cambias antes de enviarlo |

Y ya. **No hay servidor de UrsaOS, ni cuentas, ni estadísticas de uso.** Quien lo hace no se entera de que lo usas.

## Las áreas

- **Normal**: se ve todo.
- **Discreta** (salud, familia): se ve que existe y si hay alguien trabajando. Ni títulos ni contenido.
- **Privada** (diario, cuentas): UrsaOS no abre esa carpeta. No sale en el buscador, ni en el chat, ni en Telegram, y el Claude de las tareas automáticas
  tiene prohibido leerla. Con tu diario hay dos excepciones. En el cierre del día, la línea que escribas en «Algo bueno de hoy» se guarda en él, y para eso
  mira el fichero de ese día. Y para el plan y el resumen de la mañana se fija en si hay fichero de la víspera, sin abrirlo.

En `delicado` puedes poner además palabras que no quieres ver nunca en Telegram, estén donde estén.

## Enseñar la pantalla

El **modo discreto** (⇧⌘D, o en el menú Ver) deja a la vista lo de estudiar y tus proyectos, y tapa lo demás: lo personal del calendario y de las listas, las notas y de qué hablas con Claude. Vale también para los widgets y para el buscador. Un aviso arriba dice que está puesto.

«Lo que has hecho» no se manda a ningún sitio: se copia, y tú decides dónde pegarlo. Lo de áreas discretas y privadas no entra.

## Cómo está protegido

- El panel solo escucha en `127.0.0.1` y comprueba con qué nombre le llaman, para que una web abierta en tu navegador no pueda usarlo.
- Su clave, que cambia cada vez que arranca, solo se la da a los programas de tu usuario. En un Mac con varias sesiones abiertas, otra persona no puede pedirla.
- Los botones solo pueden hacer lo de una lista cerrada. No hay ninguno que ejecute lo que le manden.
- «Lo que Claude sabe de ti» lee la memoria que Claude Code ya guarda de cada carpeta (`~/.claude/projects`) y sus skills. Solo la enseña en tu
  Mac, y se salta las áreas discretas y las privadas.
- Si Claude no puede contestar, lo hace la IA de tu Mac (Apple Intelligence). Funciona dentro del Mac: esa pregunta no sale de él.
- El **WhatsApp de clase** lo sueltas tú, en un fichero. Se lee en tu Mac, con su IA, y se olvida: se guardan los recados que han salido (qué, cuándo y
  dónde) y hasta qué hora se leyó, para no repetir. Ni los mensajes ni quién los escribió.
- **Buscar en tus apuntes** se hace en tu Mac. Las palabras que añade las pone su IA; nada sale de él hasta que pulsas «Que me lo explique Claude».
- **Tus fotos**, en Carrete: se guarda una copia más pequeña, sin el sitio, la fecha ni el móvil con que la hiciste. Solo sale del Mac si la compartes tú,
  o si enlazas tu iPhone: entonces le llega la que tengas puesta, en su sobre cifrado.
- Notas de Voz solo se mira si pulsas «Dejar que mire» y se lo permites a macOS. Solo se copia el audio de la clase que preparas.
- El Claude del chat **no tiene herramientas**: ni lee ficheros, ni navega, ni ejecuta. Propone, y tú decides.
- Los titulares son textos de fuera, así que no se le pasan a Claude: nadie puede colarle una orden en una noticia.
- Para avisarte antes de que caduque tu sesión, le pregunta a Claude Code la fecha. Tu correo, que viene en esa misma respuesta, ni se guarda ni se enseña.
- La clave del bot de Telegram vive en el Llavero de macOS, no en un fichero. El bot solo contesta a tu chat.
- La app se construye en tu Mac con el código que estás viendo. No se descarga ningún programa ya hecho.

## El iPhone

Apagado hasta que lo enciendes en Ajustes → iPhone. Entonces el Mac y el teléfono se dejan sobres en `iCloud Drive/UrsaOS`:

- Van cifrados con **AES-256-GCM** y una clave que se crea en tu Mac y pasa al iPhone por un código en la pantalla. No viaja por internet. Apple guarda los sobres y no puede abrirlos; sí ve que existen, cuándo cambian y cuánto ocupan.
- Cada petición vale una sola vez y caduca: diez minutos, o siete días si es algo que puede esperar a que abras el Mac (lo que apuntas, un ✓, el test o una foto).
- Desde el teléfono solo se puede pedir lo de una lista cerrada. No está leer ficheros del Mac ni buscar en ellos.
- De las áreas privadas y del diario no sale nada, ni cifrado.
- La clave queda en un fichero que solo puede leer tu usuario del Mac y en el llavero del iPhone. ¿Has perdido el teléfono? «Desenlazar» borra la clave y los sobres: el teléfono conserva lo último que vio, pero ya no puede pedir nada.

## Lo que no hace

- Salvo lo del iPhone, no cifra nada por su cuenta: tus ficheros están como están en tu Mac. Ten puesto FileVault.
- No te protege de quien ya pueda entrar en tu sesión del Mac.

## ¿Has visto un problema de seguridad?

No lo pongas en el buzón público: usa **Security → Report a vulnerability** en GitHub.
