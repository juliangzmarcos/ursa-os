# Cómo funciona UrsaOS

El diagrama entero está en [`ursaos.drawio`](ursaos.drawio) (se abre en [draw.io](https://app.diagrams.net)). Tiene cinco páginas: cómo encaja todo, qué pasa al instalarlo, qué pasa cuando pides un cambio, cómo una carpeta se convierte en una habitación y qué se toca para cambiarlo.

![Cómo encaja todo](fotos/diagrama.png)

## La idea

Claude Code trabaja **dentro de una carpeta**: lee su `CLAUDE.md` y sabe de lo que hay ahí. Eso es estupendo para un proyecto y se queda corto para una vida, que tiene diez carpetas. UrsaOS añade tres cosas por encima:

- **un organizador**, que es una carpeta más, pero conoce a las demás;
- **un panel**, que lee lo de todas y calcula qué toca;
- **una cara**: la app, y el bot de Telegram si lo quieres.

## Las piezas

| Pieza | Qué es | ¿Gasta Claude? |
|---|---|---|
| **Tus carpetas** | Ficheros de texto: `TAREAS.md`, `CAPTURA.md`, los plazos, un `CLAUDE.md` por área | No |
| **Las skills** (`instalar/perfiles/`) | Lo que Claude sabe hacer en ellas: montar el curso, preparar un examen, empezar un proyecto… Son textos que al instalar se copian a tus carpetas, y desde ahí son tuyos | Solo al usarlas |
| **El panel** (`panel/`) | Un programa pequeño que la app enciende y apaga con ella. Lee tus ficheros, el Calendario y las sesiones de Claude Code, y deja el resultado en `panel/cache/estado.json`. Solo escucha en tu Mac (`127.0.0.1:8765`) | No |
| **La app** (`app/`) | Lee ese fichero y lo dibuja en el mundo que elijas (`app/fuentes/mundos/`). Si el panel se para, enseña lo último que supo | No |
| **El chat** (`automaticas/bot.py`) | Tu organizador, para lo corto. Le llegan tu día y lo último que habéis hablado; no tiene herramientas: solo contesta y propone | Sí, un poco por mensaje |
| **Las sesiones** | Al pulsar un oso se abre Claude Code en esa carpeta, con tu frase escrita y sin enviar | Sí, como siempre |
| **Las noticias** (`panel/noticias.py`) | Baja titulares públicos cada 4 horas y los puntúa por palabras | No |
| **El resumen de la mañana** | El mismo cálculo del panel, mandado por Telegram | No |
| **El motor** (`automaticas/motor.py`) | Lo que la app arranca al abrirse: tiene en marcha el panel y el bot, y lanza cada tarea a su hora. Con ⌘Q se apaga todo | No |

## Lo que hace por su cuenta

Cada cosa tiene su interruptor en la app, en Ajustes → «Lo que hace por su cuenta». Recién instalado solo está encendido el panel.

| Qué | Cuándo | ¿Gasta Claude? |
|---|---|---|
| **Telegram** | Siempre: contesta cuando le escribes. [Cómo se pone](telegram.md) | Un poco por mensaje |
| **Resumen de la mañana** | Antes de salir de casa, por Telegram | No |
| **Ordenar mañana** | A las 22:30, para que te levantes con el día hecho | Un mensaje |
| **Correo** | A las 9:05, 15:30 y 20:00. Lee el Gmail que tengas conectado en Claude y avisa solo si hay algo que importe | Tres mensajes al día |
| **Comprobar que todo va** | A las 9:15. También avisa tres días antes de que Claude Code pida entrar otra vez | No |

Todas **miran y preparan**: el Claude del correo solo tiene las herramientas de leer, y las de enviar, borrar o etiquetar van prohibidas una a una (`automaticas/lib.sh`). Si a su hora el Mac dormía o la app estaba cerrada, se hacen al volver.

## Qué pasa cuando pides un cambio

> «pasa Física a las cinco»

1. La app (o Telegram) se lo da al chat con tu día: qué tienes, a qué hora y en qué calendario.
2. Claude contesta con una frase y una **propuesta** en un formato fijo: mover esto, a esta hora.
3. **Código normal** (`automaticas/cambios.py`) la comprueba: que eso exista, que esté en un calendario donde has dejado apuntar, que no sea una clase ni un examen, y si choca con algo.
4. Tú ves «Física: hoy, 16:00 → hoy, 17:00» y dos botones.
5. Con tu «Sí» se escribe en el Calendario, se apunta en `organizador/novedades.md` y aparece **Deshacer**.

Claude nunca toca el calendario directamente. Si se equivoca, lo peor que pasa es que ves una propuesta rara y dices que no.

## Qué toca ahora, y quién lo decide

Encima de la lista pone quién la ha ordenado. Manda el primero de estos que haya (`panel/momento.py`, `hoy_por_orden`):

1. **Tú**, en el cierre del día de anoche.
2. **Claude**, si has pulsado «Reordenar» después. Tiene en cuenta la hora que es, lo que ya has hecho y lo que ha salido nuevo. Gasta un mensaje
   corto, y con «Deshacer» vuelves a lo de antes.
3. **Claude, anoche**, si tienes puesto algo que deje preparado `estado/borrador-AAAA-MM-DD.json`. No viene con la instalación.
4. **Unas reglas**, si no hay nada de eso: los exámenes en tres días o menos, lo que vence hasta pasado mañana, tus tareas de hoy, repasar para
   el examen más cercano, y los apuntes atrasados. Cinco cosas como mucho, no cuesta nada y, si no te convence, cambias una regla.

Lo que salga nuevo para hoy, o un bloque de estudio que muevas a hoy, entra solo al final con la etiqueta «Nuevo» (`panel/nuevo.py`).

Al reordenar, Claude tampoco escribe la lista: recibe cada cosa con un número y devuelve los números en orden (`automaticas/reordenar.py`). Así no
puede inventarse una tarea ni perder una tuya, y si dice una hora que no estaba en tus datos, esa frase no se enseña.

## Tus carpetas se hablan

Claude solo ve la carpeta donde se abre. Para que sepa lo demás tiene una orden, `ursa`, que lee lo que el panel ya calculó:

| En la terminal | Para qué |
|---|---|
| `ursa hoy` | Qué toca y en qué orden |
| `ursa examen óptica` | Cuánto queda, el bloque que toca y lo que se te atasca |
| `ursa hueco 90` | Los próximos ratos libres de hora y media |
| `ursa duda "cuándo se anula la luz"` | En qué apartado de los apuntes está, con la línea del fichero. Con «en óptica» al final, mira primero ahí |
| `ursa cupo` | Cuánto queda de Claude y a qué hora se renueva. Mirarlo no gasta |
| `ursa parte semana` | Lo que has hecho, listo para un correo o una reunión |
| `ursa hecho óptica 2` | El ✓ del bloque 2, en su plan |
| `ursa novedad "qué" "dónde"` | Una línea para el organizador, que la recoge luego |
| `ursa asignatura "Historia del Arte"` | Su carpeta, y que la app la reconozca. También hay `ursa area` y `ursa calendario` |

El instalador lo cuenta en el `CLAUDE.md` de tus carpetas. De un área privada no sale nada, ni con la orden.

## Los estudios

Cada asignatura es una carpeta con texto dentro: `README.md` (profesorado, temario y las notas, con sus pesos y mínimos), `estudio.md` (cómo llevas cada tema), `vocabulario.md` y, cuando se acerca un examen, `plan-final.md` (los ratos, con su ✓). Lo escribe Claude con sus skills o lo escribes tú, y la app lo dibuja: el camino, la cuenta atrás, las fórmulas y las tarjetas. Cómo te entra mejor un tema se apunta en `00-general/como-estudio.md`, y manda sobre lo que diga la skill. Un examen o un plazo es de una asignatura si la nombra o si sale de su carpeta; si nombra dos, manda la primera.

## Lo que se quedó atrás

Si hay un simulacro preparado (`examenes/AAAA-MM-DD-simulacro-final/`, con `enunciado.pdf` y `soluciones.pdf`), se hace en la **sala de examen** de la app: el tiempo que diga el plan, sin pausas, y las soluciones cerradas hasta entregar. Lo busca `panel/simulacros.py`, que solo mira los nombres de los ficheros.

Un rato de estudio que pasó sin hacerse sale en Hoy, sin reproches y como mucho una vez al día por Telegram. «Buscarle sitio» lo calcula `automaticas/recolocar.py`, sin gastar Claude, con estas reglas:

- solo huecos libres de tu calendario, y nunca después del examen ni el mismo día;
- antes del siguiente bloque de esa asignatura, porque van en orden;
- como mucho cinco horas de estudio al día, y nada en los días que has marcado «sin estudiar»;
- si no cabe, te lo dice en vez de apretarlo.

Lo que sale es una propuesta como las demás: con tu «Sí» se mueve y se puede deshacer.

## Buscar en tus apuntes

`panel/duda.py` parte cada apunte por sus apartados y busca en cuál está lo que has escrito. Cuenta más una palabra rara que una que sale en todos, y más
si está en el título. Delante va el apartado que trata justo de eso, porque se titula así o porque lo define; los ejercicios van detrás, salvo que pidas uno.
Si dices la asignatura («…en óptica»), mira primero ahí. Tu `vocabulario.md` le dice cómo se llama cada cosa en inglés, y la IA del Mac, si la hay, le pone el nombre técnico a lo que tú has
dicho de otra manera. **No contesta**: enseña el apartado, con la línea marcada y las soluciones tapadas. Si no lo encuentra, lo dice.

Se probó a que contestara la IA del Mac con el apunte delante y se salía de lo que ponía. Por eso no lo hace. Quien sí explica es tu Claude: en tu
carpeta de estudios, si le llega una duda suelta la busca antes con `ursa duda`, y así usa la notación de tu profesor. Contesta con lo que más te
ayude en ese momento y, si es de las que se olvidan, te dice qué apuntar. Se lo dice el `CLAUDE.md` de esa carpeta, que lee siempre: con una duda
suelta no llega a abrir la skill `estudiar`.

## Los recados del WhatsApp de clase

La app abre el chat exportado y solo lee lo que ha llegado desde la última vez. Unas reglas apartan los mensajes que pueden llevar un aviso; la IA del Mac
dice si lo es y lo resume; y la fecha, la hora y el aula **las sacan las reglas**, del mensaje: a la IA se le escapaban o se las inventaba. Si tu calendario
dice otra cosa, avisa. «Apuntar» se lo pasa al organizador, marcado como sin confirmar.

## Los apuntes de una clase
`panel/clases.py` cruza tu calendario con Notas de Voz: una grabación es de la clase que más pisa. Si hay dos a la vez, pregunta. Con un botón copia el audio (el original no se toca), lo pasa a texto en tu Mac y mira cómo ha salido; las fotos van a su clase por la hora en que las hiciste. Hasta ahí, ni un token. Después abre Claude con todo delante.

## El iPhone
El panel solo escucha dentro del Mac, y sigue así. El teléfono le escribe por tu iCloud Drive: deja una carta cifrada, la app del Mac la abre, se la lee al panel y deja la respuesta. Lo último queda siempre en `estado.sobre`, y por eso se ve algo aunque el Mac duerma.

Una carta tarda unos quince segundos en ir y volver. Por eso lo que solo se mira (la semana, el mes, las tarjetas, las hojas, el test) viaja ya contestado en otro sobre, `adelanto.sobre` (`panel/adelanto.py`), y sale al momento. Marcar y apuntar tampoco esperan: si el Mac está cerrado, le llega al abrirlo. Preguntarle a Claude o mover algo sí necesita el Mac encendido. Los detalles, en [Privacidad](PRIVACIDAD.md#el-iphone).

## Cuando Claude no puede

Sin cupo, sin internet o sin sesión, `automaticas/claude.py` no devuelve solo un error: dice cuál. Con eso la app le hace la misma pregunta a la IA que trae el Mac (`app/fuentes/nucleo/ia-local.swift`), con lo de estos tres días y tus plazos. Sale marcado como suyo, no puede proponer cambios y no entra en la conversación guardada.

Una tarea que pilla a Claude sin cupo no insiste: apunta la hora a la que vuelve y el motor la repite entonces, si aún merece la pena.

## Una sola conversación

Lo que hablas en el móvil y lo que hablas en la sesión del Mac es con el mismo organizador:

- al chat le llega lo último de la sesión del Mac;
- a la sesión le llega lo del chat con tu siguiente mensaje, una sola vez, por un *hook* de Claude Code (`organizador/.claude/settings.json`).

No se vuelve a abrir la sesión larga en cada mensaje, que es lo que saldría caro.

## Cómo se arma la oficina

Cada habitación sale de una entrada de `areas` en [`ursaos.json`](AJUSTES.md): su carpeta, su nombre, su sala y su privacidad. El instalador las propone mirando los **nombres** de tus carpetas: con reglas sencillas (`salud` → enfermería, discreta) o, si quieres, preguntándole a Claude, a quien solo le llega la lista de nombres. Lo que conteste se comprueba: no puede inventarse carpetas ni hacer menos privada una que lo era.

Quién teclea y quién duerme sale de las sesiones de Claude Code que hay en tu Mac. De las áreas discretas se ve que hay alguien, pero no de qué habláis. De las privadas, nada.

## Que no se rompa

- **Cada bloque, por su lado.** Si falla el calendario, el resto del panel sigue y ese hueco dice qué le pasa.
- **Escrituras enteras o nada.** Los ficheros se escriben aparte y se cambian de golpe; antes de tocar un plan tuyo se guarda una copia.
- **Se cuida solo.** El panel y el bot se reinician al cambiar su código o tus ajustes, y vuelven si se caen.
- **Pruebas.** Más de 1.400: unas 460 del panel, el bot y el instalador; más de 450 de la app, que se pasan cada vez que se construye; y otras 500 que abren la app y pulsan sus botones con el ratón. Todas juntas, poco más de dos minutos: `python3 pruebas/todo.py`.
- **¿Va todo bien?** `python3 instalar/instalar.py --comprobar`.
