# Los ajustes: `ursaos.json`

Lo escribe el instalador en la carpeta de UrsaOS. Es texto: puedes cambiarlo a mano y el panel se reinicia solo. Si algo no se entiende, se usa lo de siempre y se avisa. Para ver cómo ha quedado:

```bash
python3 panel/config.py
```

Un ejemplo entero: [`ursaos.ejemplo.json`](../ursaos.ejemplo.json).

## Tus áreas

```json
{
 "nombre": "huerto",
 "letrero": "El huerto",
 "emoji": "🥕",
 "carpeta": "personal/huerto",
 "para": "qué plantar y cuándo regar",
 "palabras": "huerto|tomate|regar|sembrar",
 "sala": "taller",
 "privacidad": "normal",
 "ejemplos": ["¿Qué planto este mes?"]
}
```

| Campo | Qué es |
|---|---|
| `carpeta` | Contando desde `raiz`. No puede salirse de ella |
| `palabras` | Cómo hablarías de eso, en minúsculas y sin tildes. Con esto se sabe a quién pedirle cada cosa |
| `sala` | `biblioteca`, `gimnasio`, `enfermeria`, `banco`, `despacho`, `garaje`, `salon`, `taller` u `oficina`. Vacía: según su nombre |
| `privacidad` | `normal`, `discreta` o `privada` ([qué significa](PRIVACIDAD.md#las-áreas)) |
| `telegram` | `false`: esa área no se nombra en Telegram |

El mundo y el color de la app no van aquí: se eligen en Ajustes (⌘,).

**Sin tocar el fichero:** `ursa area "El huerto" "qué plantar" --emoji 🥕`, `ursa asignatura "Historia del Arte"` y `ursa calendario "Clases" clase` hacen lo mismo desde la Terminal, con copia y sin pisar nada. Son lo que usa Claude cuando le pides «ábreme una carpeta para el huerto».

## Lo demás

| Campo | Qué es |
|---|---|
| `nombre`, `sobre` | Quién eres y a qué te dedicas. Es lo que Claude sabe de ti |
| `raiz` | La carpeta que lo contiene todo |
| `perfiles` | Para qué lo usas: `estudiante`, `desarrollador`, los dos o ninguno. De ahí salen tus skills y tus primeros pasos. Para añadir otro: `python3 instalar/instalar.py --skills desarrollador` |
| `instalado` | Cuándo lo pusiste. Los primeros pasos salen en «Hoy» durante quince días |
| `estudios`, `cuatrimestre`, `asignaturas` | Con `estudios` vacío, todo lo de estudiar desaparece. Cada asignatura: `["carpeta", "Nombre", ["palabras"]]` |
| `colores` | De qué color va cada asignatura: sus carpetas, por orden de los cinco colores de cada mundo. Vacío, el orden de `asignaturas` |
| `correo` | Para la tarea del correo: `cual` (cómo llamarlo), `busca` (lo que te importa, con tus palabras) y `urgente_de` (`uni.es`: solo lo de ahí puede ser urgente) |
| `calendarios` | Qué es cada calendario tuyo: `clase`, `uni`, `personal`, `familia` o `festivo`. Las clases no se mueven nunca |
| `calendarios_cambiar` | Dónde puede apuntar y mover, siempre con tu «Sí» |
| `listas` | En qué listas de Recordatorios puede apuntar |
| `tiempo` | Ciudad, latitud y longitud. Usa el centro de la ciudad, no tu casa |
| `noticias.temas` | `["tema", "emoji", puntos, "palabras|separadas", "por qué te sale"]` |
| `noticias.fuentes` | Más webs: `["Nombre", "https://…/rss", true]`; `true` si va de tus temas y `false` si es general |
| `ingles` | Tu nivel de inglés (`B1-B2`), para practicarlo en el chat de la app. Vacío: no sale el botón |
| `delicado` | Palabras que nunca salen por Telegram, como expresión regular |
| `campus` | Cómo se llama tu campus virtual, si le has enseñado a Claude a mirarlo (una skill `inventario`). Sin esto, no sale su botón |
| `clases` | Apuntes de clase con un botón: `{"transcriptor": "carpeta", "orden": "programa", "sin_audio": "fichero"}`. La carpeta lleva dentro `audios`, `transcripciones` y `procesado`; el programa recibe un audio y deja su `.json` (formato de Whisper) en `transcripciones`. Hace falta `ffmpeg` |
| `transcriptor`, `pista_voz` | Para las [notas de voz](telegram.md#notas-de-voz) |
