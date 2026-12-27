# Hoja de ruta

Sin fechas: es un proyecto personal. Lo que más se pida en [el buzón](../../../issues/new/choose) va antes.

## Ahora
- Que se instale bien en Macs distintos al mío.
- Pulir la oficina y el chat.
- **Versiones para distintas personas.** Hoy hay dos perfiles, estudiar y programar. Un perfil es [una carpeta](CAMBIAR-COSAS.md#un-perfil-o-una-skill) con sus áreas, sus skills y sus primeros pasos: opositar, dar clase, llevar un negocio… Si haces el tuyo, [mándalo](../CONTRIBUIR.md).

## Después

### El iPhone, para descargar
La app de iPhone ya funciona y habla con tu Mac desde cualquier sitio, sin VPN ni servidores: se dejan [sobres cifrados](PRIVACIDAD.md#el-iphone) en tu iCloud Drive. Hoy hay que construirla con Xcode y tu cuenta de Apple (`app/iphone/instalar.command`), y con la gratis se renueva cada 7 días.

Lo que falta es que se pueda **descargar**. Dos caminos:

| | Con tu Mac (lo de ahora) | Cuentas de UrsaOS |
|---|---|---|
| Cómo | Por tu iCloud | Un servidor guarda lo justo y hace de cartero |
| A favor | Nada tuyo pasa por nadie más. Sin mantener nada | Descargar y entrar. Va con el Mac apagado |
| En contra | Para mover o preguntar algo, el Mac encendido | Hay que guardar datos ajenos bien: copias, leyes, dinero |

Si algún día hay cuentas, serán **opcionales** y con los mismos sobres: el servidor los guardaría sin poder abrirlos. En los dos casos, publicarla pide la cuenta de desarrollador de Apple (99 $ al año).

### Windows y Linux
Lo que ya vale tal cual es el motor: `config.py`, el cálculo del día, los planes, las noticias y las preguntas son Python sin dependencias. Lo que está atado al Mac, y por qué cambiarlo:

| Pieza | Hoy | En Windows |
|---|---|---|
| Calendario y recordatorios | EventKit, con `osascript` | Un calendario estándar (CalDAV o `.ics`), que además sirve para Google y Outlook |
| Arrancar solo | La app, al iniciar sesión (`automaticas/motor.py` hace el resto) | El Programador de tareas; el motor es Python y casi todo vale |
| Guardar claves | Llavero | Administrador de credenciales |
| La app | SwiftUI | Por hacer. El panel ya contesta a todo lo que pide la del Mac (`panel/rutas.py`): haría falta otra cara |
| Avisos | La app | Los de Windows |

El primer paso, útil también en el Mac, es que el calendario sea una pieza que se cambia: quien la programe no debería tocar nada más.

### Otros
- Más idiomas. Ya está en inglés; otro es [una carpeta con sus textos](../idiomas/en/LEEME.md).
- Que el chat pueda usar otra IA que no sea Claude.

## Lo que no
- Leer correos o mensajes por ti sin que lo pidas.
- Rachas, puntos y recuentos de lo que no hiciste.
- Publicidad, o estadísticas de uso escondidas.
