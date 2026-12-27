# Lending a hand

Thanks for being here 🐻 There are three ways, from less to more:

1. **Tell me something.** A bug, an idea or what you think of it: [the suggestion box](../../issues/new/choose), in any language. From the app, Help → “Send an idea or a bug…” fills it in almost by itself.
2. **Improve a text or translate.** The English texts are in [a catalogue](https://github.com/juliangzmarcos/ursa-os/tree/main/idiomas/en), one under the other: the Spanish one and its translation. Another language is another folder like that one.
3. **Change the code.** For something big, open an idea first and we’ll talk about it.

## This branch is generated

UrsaOS is written in Spanish, on the [`main`](https://github.com/juliangzmarcos/ursa-os) branch, and this one comes out of it. So changes go to `main`:

```bash
git clone https://github.com/juliangzmarcos/ursa-os.git && cd ursa-os
app/construir.sh --rapido              # the app, without installing it, with its checks (half a minute)
python3 pruebas/todo.py rapidas        # the panel, the bot and the installer (a few seconds)
python3 pruebas/todo.py                # everything, including the tests that open the app and click every button (a couple of minutes)
python3 idiomas/traducir.py ../ursa-en # this edition, from what you’ve changed
```

If you change something a person reads, `python3 idiomas/traducir.py --faltan` says which texts still need their English. Pull requests in English are welcome.

The tests use Ada, a made-up person (`pruebas/ursaos.json`): they don’t read your folders or your calendar, and they don’t call Claude.

## Where everything is

| Folder | What’s in it |
|---|---|
| `panel/` | Python with no dependencies. `config.py` is the settings and `nucleo.py`, what everything uses. Each subject in its module: `agenda.py`, `estudios.py` (studies), `vida.py` (life), `momento.py` (what’s next and in which order)… `datos.py` puts them together, `rutas.py` says what can be asked for and `servidor.py` serves it |
| `app/` | The app, in SwiftUI, compiled with `swiftc`: no Xcode project. In `fuentes/`: `nucleo/` (the data), `piezas/` (parts), `paginas/` (pages), `mundos/` (how it looks) and `edificio/` (the office) |
| `automaticas/` | The engine that switches everything on (`motor.py`), the chat and the bot (`bot.py`, `conversacion.py`, `respuestas.py`), what it does at its time, and the calendar changes (`cambios.py`) |
| `ursa` | The terminal command (`panel/orden.py`) |
| `instalar/` | The installer: `mirar.py` only reads, `poner.py` only creates and `ampliar.py` adds something later. In `perfiles/`, who it’s for, with their skills |
| `pruebas/` | All of the above, with made-up data |

## What isn’t up for discussion

- **Nothing changes without a “Yes”.** Whatever it writes in the calendar or in someone’s file, it shows first.
- **The installer doesn’t touch what’s already there.** There are tests for that: don’t soften them.
- **Private things stay out.** A private folder isn’t opened, not even to count its files.
- **Looking is free.** If something needs Claude, it’s because the person asked for it.
- **No dependencies** in Python: it has to run with the one that comes with the Mac (3.9).
- Short messages, in plain words and without telling anyone off.

**What do I touch to…?** A world, a card, a profile, a chat command, a room: it’s all in [I want to change…](docs/CHANGING-THINGS.md).
