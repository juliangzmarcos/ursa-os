<div align="center">

# 🐻 UrsaOS

**Tu día, tus carpetas y Claude Code, en una app para el Mac.**

Cada carpeta de tu vida es una habitación de una oficina, y en cada una hay un oso que lleva eso.

[**Vídeo, 42 s**](https://juliangzmarcos.github.io/ursa-os/#video) · [**Verla en el navegador**](https://juliangzmarcos.github.io/ursa-os/) · [Instalar](#instalar) · [Cómo está hecha](#cómo-está-hecho) · [Privacidad](docs/PRIVACIDAD.md) · [Buzón de ideas](../../issues/new/choose) · [**English**](https://github.com/juliangzmarcos/ursa-os/tree/en)

[![Las pruebas](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml/badge.svg)](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml)

<img src="docs/fotos/oficina.gif" width="860" alt="La oficina de UrsaOS en marcha: se escribe «me duele el codo de escalar» y el oso organizador va andando hasta la habitación de Deporte">

<sub>Escribes lo que necesitas y el organizador va hasta quien lo lleva. Los datos son de Ada, una persona inventada.</sub>

</div>

## Qué es

Si usas [Claude Code](https://claude.com/claude-code) para algo más que programar, acabas con muchas carpetas: los estudios, el trabajo, la salud, las cuentas, cada proyecto. UrsaOS se pone **por encima de todas** y te contesta a tres preguntas:

- **¿Qué toca ahora?** Junta tu calendario, tus tareas y tus plazos, y te dice una cosa.
- **¿A quién se lo pido?** Escribes lo que necesitas y te dice qué oso lo lleva. Pulsas, y se abre Claude en esa carpeta.
- **¿Qué ha pasado?** Quién está trabajando, quién espera una respuesta tuya y qué has hecho hoy.

Y para lo rápido hay un chat (en la app y, si quieres, en Telegram) que habla con tu **organizador**: «pasa Física a las cinco», «recuérdame llamar mañana a las diez». Enseña el cambio y **no toca nada hasta que pulsas «Sí»**.

<a href="https://juliangzmarcos.github.io/ursa-os/#video"><img src="docs/fotos/video.webp" width="860" alt="Cinco momentos del vídeo: 47 cosas en la cabeza, el único mensaje que importa de un grupo, un plan que espera tu sí, una IA que no se acuerda de nada y el edificio donde cada cosa tiene su habitación. Pulsa para verlo"></a>

<sub>Cuatro líos de una tarde cualquiera y cómo se quitan de en medio, en 42 segundos. Se entiende también sin sonido.</sub>

<table>
<tr>
<td width="50%"><img src="docs/fotos/hoy.png" alt="La pantalla de Hoy, con lo que toca ahora y el día por orden"></td>
<td width="50%"><img src="docs/fotos/chat.png" alt="El chat con el organizador, con un cambio propuesto y sus botones"></td>
</tr>
<tr><td align="center"><b>Hoy</b>: una cosa cada vez</td><td align="center"><b>Claude</b>: propone, y tú dices que sí</td></tr>
</table>

### Siete mundos, no siete colores

Cada uno dibuja tu día a su manera, con sus letras, sus botones y su propia portada: un sendero en el **Bosque**, tu agenda en **Papel**, un edificio de noche en **Ciudad**, *La Gaceta* en **Periódico**, un panel de vuelos en **Salidas**, una terminal en **Consola** y tus propias fotos en **Carrete**, que coge los colores de la que elijas. Los widgets van a juego.

<img src="docs/fotos/mundos.png" width="860" alt="La misma pantalla de Hoy en los siete mundos: Bosque, Papel, Ciudad, Periódico, Consola, Salidas y Carrete">

<img src="docs/fotos/navidad.png" width="860" alt="La oficina en Navidad, en Bosque: nieva sobre el edificio, hay luces de colores y los osos llevan gorro">

<sub>La misma oficina, en Bosque y en diciembre. Se hace de noche cuando toca, y cada época del año trae lo suyo.</sub>

<table>
<tr>
<td width="50%"><img src="docs/fotos/mesa.png" alt="El modo mesa en Salidas: el reloj de un aeropuerto, con lo de ahora y lo que viene"></td>
<td width="50%"><img src="docs/fotos/duda.png" alt="Buscar en los apuntes, en Periódico: la duda escrita con palabras normales y el apartado donde está, con la línea marcada"></td>
</tr>
<tr><td align="center"><b>Modo mesa</b>: el Mac, de reloj, mientras estudias en papel</td><td align="center"><b>¿Qué no te sale?</b>: lo escribes con tus palabras y te lleva al apunte</td></tr>
</table>

<img src="docs/fotos/widgets.png" width="860" alt="Los widgets: tu día, la cuenta atrás de los exámenes y la semana de estudio, para el escritorio y para la pantalla de bloqueo">

### Y en el iPhone

El día, la semana, el chat con tu organizador, el camino hasta los exámenes y el repaso, en el bolsillo. **Habla con tu Mac sin servidores ni VPN**: se dejan sobres cifrados en tu iCloud Drive, y la clave pasa de uno a otro con un código en la pantalla. [Cómo va](docs/COMO-FUNCIONA.md#el-iphone).

<img src="docs/fotos/iphone.png" width="860" alt="La app del iPhone en cuatro mundos: Hoy en Bosque, de noche; la semana en Papel; el camino hasta los finales en Carrete, y el panel de vuelos de Salidas">

## Para quién es

Al instalarlo dices para qué lo quieres, y Claude llega sabiendo lo que hace falta. Son **skills**: instrucciones en texto que sigue cuando toca y que cambias a tu gusto.

| 📚 Si estudias | 🛠️ Si programas |
|---|---|
| **Montar el curso**: con una foto del horario y las guías salen las asignaturas, las notas, los exámenes y el horario en tu Calendario | **Nuevo proyecto**: carpeta, git, README y la versión más pequeña que ya sirve |
| **Apuntes de clase**, con su material y lo que apuntaste | **Buscar el fallo**, con método, y una prueba para que no vuelva |
| **Estudiar**: ratos cortos, ejercicios y sin releer. No te da la solución a la primera | **Antes de subir**: claves olvidadas, restos, pruebas y un mensaje que se entienda |
| **Preparar un examen**: qué cae, el reparto de los días y un simulacro con reloj | **Entender el código**, también el que ha escrito una IA, hasta que sepas contarlo |
| **Hacer un trabajo**, de leer el enunciado a repasarlo con la rúbrica | **Contar el proyecto**: README, portafolio y CV, sin inventar nada |

Y a todo el mundo: **Organizar**, **El cierre del día**, **Nueva área** y **Nueva skill**.

<details>
<summary><b>¿Solo quieres las skills?</b> Valen sin la app, y también en Windows y Linux.</summary>

```
/plugin marketplace add juliangzmarcos/ursa-os
/plugin install estudiante@ursaos
/plugin install desarrollador@ursaos
```

Se escribe dentro de Claude Code.
</details>

## En qué se basa

1. **Tus carpetas mandan.** No hay base de datos ni nube. Lo que ves sale de ficheros de texto que puedes abrir, y del Calendario y los Recordatorios de Apple.
2. **Mirar no cuesta.** El panel, la oficina, los avisos, el resumen de la mañana y las noticias se calculan en tu Mac, sin gastar nada de Claude. Solo se gasta cuando hablas con él, y de noche si enciendes sus tareas.
3. **Nada cambia sin tu «Sí».** Claude propone; lo que escribe en tu calendario es código normal, que comprueba la propuesta y se puede deshacer.
4. **Lo privado se queda dentro.** Una carpeta marcada como privada ni se mira, ni sale en el buscador, ni en Telegram.
5. **Ayudar sin agobiar.** Pocos avisos, sin recuentos de lo que no hiciste.

## Probarlo sin instalar nada

**¿No tienes un Mac, o no quieres descargar nada?** [Date un paseo por la app](https://juliangzmarcos.github.io/ursa-os/) en el navegador, también en Windows o en el móvil: son fotos de verdad, en los siete mundos.

**En un Mac**, descárgalo (`git clone https://github.com/juliangzmarcos/ursa-os.git ~/ursa-os`) y haz doble clic en `probar.command`. Se abre la app de verdad con los datos de **Ada**, una estudiante inventada: toca la oficina, arrastra algo en Semana, dile «Buscarle sitio» a lo que se le quedó atrás. No lee tu calendario ni tus carpetas y no necesita Claude. Al cerrarla no queda nada, solo la app ya construida dentro de la carpeta de la descarga.

## Instalar

**Necesitas** un Mac con chip de Apple y macOS 26 o posterior, y [Claude Code](https://claude.com/claude-code) con un plan de pago (Pro o más: con el gratuito no entra). Lo demás lo comprueba el instalador, y si falta algo te dice cómo se pone. No hace falta Xcode ni cuenta de desarrollador.

### Con una línea (5 minutos)

En la Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/juliangzmarcos/ursa-os/main/instalar.sh | sh
```

Baja UrsaOS a `~/ursa-os` y abre una página en tu navegador que te pregunta quién eres, para qué lo quieres, si **empiezas una carpeta nueva o usas una que ya tienes**, y qué habitaciones quieres en la oficina. Antes de tocar nada ves la lista de lo que se va a crear. **Nunca cambia ni borra un fichero tuyo.** La app se construye en tu Mac, en unos minutos; al abrirla, macOS te preguntará si «python3» puede ver tu calendario: es UrsaOS.

<img src="docs/fotos/instalar.png" width="860" alt="El instalador: un oso avanza por un sendero hasta su casa mientras eliges para qué lo quieres y se construye tu oficina, piso a piso">

¿Prefieres ver antes qué hace esa línea? Son [46 líneas](instalar.sh). O bájalo tú con `git clone` y haz doble clic en `instalar.command`: es lo mismo. Mejor así que con «Download ZIP», porque macOS bloquea los programas que llegan en un ZIP y sin git no se puede poner al día.

### Que lo instale tu IA

Copia el texto de [INSTALAR-CON-IA.md](INSTALAR-CON-IA.md) en Claude Code o en Codex. Te hará las mismas preguntas y te enseñará la misma lista.

### En el iPhone

Conéctalo con el cable y haz doble clic en `app/iphone/instalar.command`. Aquí sí hace falta Xcode (gratis, en la App Store) y tu cuenta de Apple; con la gratuita hay que renovarla cada 7 días, con el mismo doble clic. Después, en el Mac, Ajustes → iPhone te da el código para enlazarlos.

### Ponerlo al día

En la app, menú Ayuda → «Poner UrsaOS al día…», o doble clic en `actualizar.command`. Trae lo nuevo y construye la app otra vez si ha cambiado; si la tienes abierta, te lo dice y se reabre con un botón. Tus ajustes y tus carpetas no se tocan.

### Quitarlo

```bash
python3 instalar/instalar.py --quitar
```

Lo para todo y la app va a la Papelera. Para apagarlo solo un rato, ⌘Q. Tus carpetas se quedan como están.

## Qué incluye

| | |
|---|---|
| 🏢 **La oficina** | Un edificio cortado por la mitad, con una habitación por carpeta. Los osos teclean, suben en ascensor, levantan la pata si tienen algo que preguntarte, aunque estén a medias de otra cosa, o duermen. |
| ☀️ **Hoy** | Lo de ahora, el día por orden, el tiempo y lo que vence. Con widgets y aviso antes de cada cosa. |
| 💬 **Claude** | Una sola conversación con tu organizador, en la app y en Telegram. También por voz. |
| 🌙 **El cierre del día** | Dos minutos por la noche: lo que has hecho y mañana ya preparado. Sin gastar nada, y sin contar lo que no hiciste. |
| 🗣️ **Practicar inglés** | En el chat: te contesta en inglés y te enseña cómo se dice lo que has escrito mal. Tus fallos salen luego en tarjetas. |
| ✨ **Lo que Claude sabe de ti** | Lo que recuerda de cada carpeta y lo que sabe hacer en ella, dibujado como constelaciones. |
| 🪫 **Cuánto te queda de Claude** | En la barra de arriba, y a qué hora se renueva. Mirarlo no gasta. Y si se acaba, o no hay internet, contesta la IA que trae tu Mac (si tiene Apple Intelligence): sabe menos, y te lo dice. |
| 🔁 **Lo que se quedó atrás** | ¿No pudiste con un rato de estudio? Le busca hueco antes del examen, sin llenarte los días, y tú dices que sí. |
| ⌨️ **La orden `ursa`** | Para el Claude de cualquier carpeta, o para ti en la terminal: `ursa hoy`, `ursa examen óptica`, `ursa hueco 90`. Así tus carpetas saben qué toca y se avisan entre ellas. |
| 🎓 **Estudios** | Cuenta atrás de los exámenes, el camino hasta cada uno, «¿qué nota necesito?» y tarjetas de repaso que vuelven antes cuanto más cerca está el examen. Si no estudias, no sale. |
| 📐 **Lo que hay que saberse** | Las fórmulas y los pasos de cada tema, sacados del resumen de tus apuntes. Se tapan las respuestas para decirlo antes de mirar. |
| 🔎 **¿Qué no te sale?** | Escribes la duda con tus palabras y te lleva al apartado de tus apuntes donde está. Solo busca: no se inventa una respuesta. |
| 📣 **El WhatsApp de clase** | Sueltas el chat que exporta WhatsApp y salen solo los recados: aulas, fechas y entregas. Lo lee la IA de tu Mac, y los mensajes ni se envían ni se guardan. |
| 🕰️ **Modo mesa** | El Mac a pantalla completa mientras estudias o trabajas en papel: la hora, lo que queda y lo que viene. ⇧⌘M |
| 📋 **Lo que has hecho** | Un parte de hoy, de ayer o de la semana, listo para copiar en un correo o en una reunión. Y los domingos, cómo ha ido la semana. |
| 🕶️ **Modo discreto** | Para enseñar la pantalla en clase o en una reunión: tapa lo personal y deja lo demás. ⇧⌘D |
| 📰 **El oso de las noticias** | Titulares públicos elegidos por tus temas, con el porqué. Sin IA: no gasta nada. |
| 🛠️ **Proyectos** | Cómo va cada carpeta con git y dónde lo dejaste. |
| 📮 **El buzón** | Ayuda → «Mandar una idea o un fallo…»: una idea o un fallo, y te prepara la nota para mandarla aquí. |

## ¿En qué se diferencia?

Hay proyectos muy buenos cerca de este. Los miré en diciembre de 2026, y según lo que busques te puede ir mejor otro:

| Si buscas… | Mira | UrsaOS, en cambio |
|---|---|---|
| Un sistema entero para tu vida con IA: objetivos, memoria, más de veinte habilidades | [LifeOS (antes PAI)](https://github.com/danielmiessler/LifeOS) | Es más pequeño: te dice qué toca y a quién pedírselo. Lo que sabe Claude de cada tema lo pones tú en tu carpeta |
| Un cuaderno en Markdown con revisión diaria y semanal | [lifeos-template](https://github.com/seandavi/lifeos-template) | Tiene app, calendario y avisos. No te impone una forma de tomar notas |
| Un asistente que lea tu correo y tus mensajes | [LifeOS de nbramia](https://github.com/nbramia/LifeOS) | No los lee por ti. Mira tu calendario, tus tareas y tus ficheros; un chat, solo si lo sueltas tú |
| Ver a tus agentes de programación en una oficina | [Pixel Agents](https://github.com/pablodelucca/pixel-agents), [Claude Office](https://github.com/paulrobello/claude-office) | Sus habitaciones son partes de tu vida, no terminales. Para vigilar muchos agentes a la vez, los otros son mejores |
| Que el calendario se reorganice solo | Motion | Propone y espera tu «Sí». Es gratis y no guarda nada en un servidor |

Lo que no tienes en UrsaOS y en otros sí: Windows y Linux, equipos, móvil sin el Mac encendido, y una comunidad grande detrás.

## Cómo está hecho

- **Python sin dependencias** para lo que lee, calcula y cambia: el que trae el Mac, y nada que instalar. **SwiftUI** para la app, compilada sin proyecto de Xcode.
- **La IA propone y el código decide.** Claude contesta con texto; un cambio en el calendario lo comprueba y lo escribe código normal, y se deshace. Cuando reordena tu día, devuelve solo los números de tus tareas: [no puede inventarse ninguna](automaticas/reordenar.py).
- **Más de 1.000 comprobaciones** automáticas, con una persona inventada. Entre ellas, unas que abren la app y pulsan cada botón, y otras que miran que los colores de los siete mundos se lean y se distingan con daltonismo.
- **El Mac y el iPhone se escriben cartas.** Sin servidor de por medio: cada uno deja en tu iCloud Drive sobres cifrados (AES-256) que solo sabe abrir el otro. [Así va](app/fuentes/nucleo/cartero.swift).
- **Lo que no se ve no gasta.** Un oso animado con la ventana tapada se comía un procesador entero. Ahora todo lo que se mueve pasa por [una sola pieza](app/fuentes/piezas/en-marcha.swift), que lo para cuando no lo miras.
- **Pensado para que lo cambies.** Un mundo, un perfil, una habitación o una orden del chat nueva son una carpeta o una línea: [Quiero cambiar…](docs/CAMBIAR-COSAS.md)
- **Hecho usando IA.** Yo decido qué hace, cómo se ve y qué no debe hacer nunca, y lo uso cada día; ella escribe el código.

El recorrido entero, con el diagrama: [Cómo funciona](docs/COMO-FUNCIONA.md).

## Estado

Nació como la herramienta de una persona y se ha abierto para que la use más gente. Funciona cada día en un Mac; en el tuyo puede salir algo que no he visto. Si pasa, [cuéntamelo](../../issues/new/choose). Está en español y [en inglés](https://github.com/juliangzmarcos/ursa-os/tree/en), y necesita un Mac; la del iPhone va con él. Lo que viene (Windows, bajarse la del iPhone sin Xcode): [hoja de ruta](docs/HOJA-DE-RUTA.md).

El historial empieza en la 3.1: lo de antes lo hice con mis datos de verdad dentro, y esos no se publican. A partir de aquí, cada cambio se ve.

¿Quieres echar una mano? Empieza por [CONTRIBUIR.md](CONTRIBUIR.md).

## Quién lo hace

Soy **Julián González Marcos** y estudio primero del Grado en Inteligencia Artificial en la UC3M. Empecé UrsaOS en septiembre de 2026 para organizarme la carrera y todo lo demás, y lo uso cada día. Si te interesa, hablamos en [LinkedIn](https://www.linkedin.com/in/juliangonzalezmarcos).


---

UrsaOS es un proyecto personal y no es de Anthropic. Claude y Claude Code son suyos.
