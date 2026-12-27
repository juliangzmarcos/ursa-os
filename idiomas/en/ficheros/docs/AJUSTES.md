# The settings: `ursaos.json`

The installer writes it in the UrsaOS folder. It’s text: you can change it by hand and the panel restarts by itself. If something can’t be understood, the usual value is used and you’re told. To see how it turned out:

```bash
python3 panel/config.py
```

A whole example: [`ursaos.example.json`](../ursaos.example.json). The names of the fields are in Spanish, as in the original; next to each one is what it means.

## Your areas

```json
{
 "nombre": "garden",
 "letrero": "The garden",
 "emoji": "🥕",
 "carpeta": "personal/garden",
 "para": "what to plant and when to water",
 "palabras": "garden|tomato|water|sow",
 "sala": "taller",
 "privacidad": "normal",
 "ejemplos": ["What should I plant this month?"]
}
```

| Field | What it is |
|---|---|
| `nombre`, `letrero` | Its short name, and the one on the door |
| `carpeta` | The folder, starting from `raiz`. It can’t go outside it |
| `para` | What it’s for |
| `palabras` | How you’d talk about it, in lower case. That’s how it knows who to ask for each thing |
| `sala` | The room: `biblioteca` (library), `gimnasio` (gym), `enfermeria` (infirmary), `banco` (bank), `despacho` (study), `garaje` (garage), `salon` (living room), `taller` (workshop) or `oficina` (office). Empty: from its name |
| `privacidad` | `normal`, `discreta` (discreet) or `privada` (private): [what they mean](PRIVACY.md#the-areas) |
| `telegram` | `false`: that area is never mentioned on Telegram |

The app’s world and colour don’t go here: you choose them in Settings (⌘,).

**Without touching the file:** `ursa area "The garden" "what to plant" --emoji 🥕`, `ursa subject "Art History"` and `ursa calendar "Classes" class` do the same from Terminal, keeping a copy and without overwriting anything. They’re what Claude uses when you ask it to “open a folder for the garden”.

## Everything else

| Field | What it is |
|---|---|
| `nombre`, `sobre` | Who you are and what you do. It’s what Claude knows about you |
| `raiz` | The folder that contains everything |
| `perfiles` | What you use it for: `student`, `developer`, both or neither. Your skills and your first steps come from here. To add another one: `python3 instalar/instalar.py --skills developer` |
| `instalado` | When you installed it. The first steps show up in “Today” for two weeks |
| `estudios`, `cuatrimestre`, `asignaturas` | Your studies’ folder, the term’s folder and your subjects. With `estudios` empty, everything about studying disappears. Each subject: `["folder", "Name", ["words"]]` |
| `colores` | Which colour each subject gets: their folders, in the order of the five colours of each world. Empty, the order of `asignaturas` |
| `correo` | For the email task: `cual` (what to call it), `busca` (what matters to you, in your own words) and `urgente_de` (`uni.edu`: only mail from there can be urgent) |
| `calendarios` | What each of your calendars is: `clase` (classes), `uni`, `personal`, `familia` (family) or `festivo` (holidays). Classes are never moved |
| `calendarios_cambiar` | Where it can add and move things, always with your “Yes” |
| `listas` | Which Reminders lists it can add to |
| `tiempo` | City, latitude and longitude. Use the centre of the city, not your home |
| `noticias.temas` | `["topic", "emoji", points, "words|separated", "why you see it"]` |
| `noticias.fuentes` | More sites: `["Name", "https://…/rss", true]`; `true` if it’s about your topics and `false` if it’s general |
| `delicado` | Words that never go out on Telegram, as a regular expression |
| `campus` | What your online campus is called, if you’ve taught Claude to look at it (a skill called `inventario`). Without this, its button isn’t there |
| `clases` | Class notes with one button: `{"transcriptor": "folder", "orden": "program", "sin_audio": "file"}`. The folder has `recordings`, `transcripts` and `processed` inside; the program is given a recording and leaves its `.json` (Whisper’s format) in `transcripts`. It needs `ffmpeg` |
| `transcriptor`, `pista_voz` | For [voice messages](telegram.md#voice-messages) |
