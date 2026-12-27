# I want to change…

What to touch for each thing. The app’s paths are inside `app/fuentes/`. File names, and the comments in the code, are in Spanish.

## Before you start

```bash
app/construir.sh --rapido              # builds the app without installing it, with its checks: half a minute
python3 pruebas/demo.py --view         # the real app with Ada’s data, a made-up person
python3 pruebas/demo.py --clicks       # the app, the panel and the calendar working together, with no window in sight
```

None of it reads your folders, touches your calendar or uses Claude. With UrsaOS running, a change in `panel/` or `automaticas/` is picked up by itself after a few seconds: it checks that
it starts and, if it doesn’t, carries on with what it had. For the app, `app/construir.sh --instalar` and open it again.

**Is it for everyone?** Then change the Spanish original, on the [`main`](https://github.com/juliangzmarcos/ursa-os) branch, which has the 1,400 tests: this edition is generated from it. [How to help](../CONTRIBUTING.md).

## How it looks

| I want… | Touch |
|---|---|
| To change a colour, a typeface or how round everything is | That world’s card, in `mundos/estilo.swift` |
| Another variant of a world (another ink, another neon) | A line in `variantes`, on its card |
| A different front page for a world | Its `…-hoy.swift`: `mundos/papel/papel-hoy.swift`, for example. It puts together the parts in `paginas/hoy/` |
| Different buttons, titles or progress bars in a world | Whatever changes, in its main file (`mundos/papel/papel.swift`). The list of what can be drawn is the `Mundo` protocol, in `mundos/mundo.swift` |
| What’s behind the end of the day, the study nook and the stars | That world’s `noche` and `cajaDeNoche`, in `mundos/noches.swift` |
| What you see in desk mode | That world’s `deLejos`, in its `…-lejos.swift`. What it says is the same for all of them: `mundos/de-lejos.swift` |
| Where the colours of a photo come from, in Film | `mundos/carrete/revelar.swift` (`tono` and `legibles`). They check themselves: if they can’t be read, they get darker or lighter |
| **A new world** | Its `case` and its card in `mundos/estilo.swift`, its folder and its line in `Mundos.todos`. That’s enough for it to work: whatever it doesn’t draw comes as standard. For the picture in Settings, `app/muestras.sh` |
| A widget | `piezas/widgets.swift` draws it; `app/widgets/pintor.swift` says which ones there are and how big |

## What the app shows

| I want… | Touch |
|---|---|
| A new card in “Today” | The data: a function in the right module of `panel/` and its line in `datos.todo()`. The drawing: `paginas/hoy/tarjetas.swift` and its place in `paginas/hoy/hoy.swift` |
| To change the order of what’s next | The rules: `por_reglas`, in `panel/momento.py`. What Claude is asked when you press “Reorder”: `automaticas/reordenar.py` |
| Another section in the menu | A `case` in `Modelo.Seccion` (`nucleo/modelo.swift`), its screen in `paginas/` and its line in `paginas/pantalla.swift` |
| Another button that opens Claude with a message | A line in `ACCIONES`, in `panel/acciones.py`: folder and message. The app asks for it by name; it never sends a command |
| The app to ask the panel for something else | A function and its line in `LEER` or `HACER`, in `panel/rutas.py`, saying whether it only works from this Mac |
| What “What don’t you get?” finds | `panel/duda.py`: how a note is split (`partir`), what each section is about (`trata_de`) and what counts more (`_puntua`). With your notes: `ursa question "…"` |
| What counts as a notice in the class WhatsApp | `nucleo/grupo.swift`: the dates, the rooms and the kinds are rules. What the Mac’s AI is asked, in `nucleo/ia-local.swift` |
| How often it looks at how much Claude is left | `CADA` in `panel/cupo.py`. `paginas/cupo.swift` draws it |
| Which news shows up | Your topics, in `ursaos.json` ([settings](SETTINGS.md)). The sources and how they score, in `panel/noticias.py` |

## The chat and Telegram

| I want… | Touch |
|---|---|
| Another command, like `/today` | Its answer in `automaticas/respuestas.py`; how it’s asked for, in `ATAJOS`, and to have it in the menu, in `MENU` (`automaticas/bot.py`) |
| How it talks, or what it knows about you when it answers | `INSTRUCCIONES` and `contexto`, in `automaticas/conversacion.py` |
| It to be able to propose another kind of change | `automaticas/cambios.py`: how it’s checked, what’s shown before the “Yes” and how it’s undone. All three, always |
| When it writes without being spoken to | `automaticas/propone.py` |

## What it does on its own

| I want… | Touch |
|---|---|
| To change a task’s time, or add another one | `PIEZAS`, in `automaticas/motor.py`. The switch in Settings shows up by itself |
| What the morning summary says | `automaticas/resumen.py` |
| What the Claude that runs the tasks can touch | `automaticas/lib.sh`. They only look and prepare: don’t take that away |

## The office

| I want… | Touch |
|---|---|
| A room, another name or a private folder | `areas`, in `ursaos.json` ([settings](SETTINGS.md)): not a single line of code |
| A new kind of room | A `case` with its colours and its furniture in `edificio/salas.swift`, and its name in `SALAS`, in `panel/config.py` |
| A piece of furniture | `edificio/muebles.swift`. It’s built with the boxes and tubes in `edificio/obra.swift` |
| What the bears do | `edificio/vida.swift` (who’s where) and `edificio/andares.swift` (how they move) |

## A profile or a skill

A skill is a text Claude follows when it applies: `SKILL.md`, inside a folder with its name. The header says when to use it, and it’s the only thing Claude
sees until it opens it.

| I want… | Touch |
|---|---|
| To change how it helps me study, review or code | Your copy, in the `.claude/skills/` of your studies folder, your organizer’s or your user folder. It’s yours: updating UrsaOS doesn’t overwrite it |
| A new skill just for me | Ask your organizer: “turn this into a skill” (`new-skill`) |
| A new skill for everyone | Its folder in `instalar/perfiles/PROFILE/skills/` and its line in `perfil.json` |
| **Another profile** (preparing for a public exam, teaching…) | Copy a folder from `instalar/perfiles/` and change `perfil.json`: name, phrase, areas, skills and first steps. It shows up by itself in the installer. What each field is, in `panel/perfiles.py` |
| The folders suggested to someone starting from scratch | `instalar/perfiles/areas.json` |

## Something’s not working

| What happens | Look at |
|---|---|
| I don’t know what’s failing | `python3 instalar/instalar.py --check`: it goes over everything and says what to do |
| The app says it can’t see the day | `panel/cache/servidor.log`, the last lines. To see it in the terminal: `python3 panel/datos.py` |
| One part comes out empty or with a warning | Each block goes its own way: its `error` is in `panel/cache/estado.json`, under the block’s name |
| A task hasn’t run | `python3 automaticas/motor.py --piezas` and `estado/automaticas.log` |
| The bot answers something odd | `python3 automaticas/bot.py --probar "/today"`: the same, without Telegram |
| I’ve changed `ursaos.json` and it takes no notice | `python3 panel/config.py`: it says what it understood and what it didn’t |
| The app closes | macOS Console → Crash Reports → UrsaOS. With that, [tell me](../CONTRIBUTING.md) |

## House rules

- **Nothing changes without a “Yes”.** Whatever gets written in someone’s calendar or files is shown first and can be undone.
- **Python, the one that comes with the Mac** (3.9), with nothing to install. Swift, without an Xcode project.
- **One piece of data, one place.** If something shows up on two screens, it’s worked out once in `panel/`.
- **If you fix something, leave the test that would have caught it.**
