# 🐻 UrsaOS

**Your day, your folders and Claude Code, in one Mac app.** *(The interface is in Spanish for now.)*

[**Video, 42 s**](https://juliangzmarcos.github.io/ursa-os/#video) · [**See it in your browser**](https://juliangzmarcos.github.io/ursa-os/) · [Install](#install) · [How it's built](#how-its-built) · [Español](README.md)

[![Tests](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml/badge.svg)](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml)

If you use [Claude Code](https://claude.com/claude-code) for more than programming, you end up with many folders: studies, work, health, money, each project. UrsaOS sits on top of all of them. Each folder is a room in an office, with a bear in charge of it.

<img src="docs/fotos/oficina.gif" width="860" alt="The UrsaOS office: someone types that their elbow hurts from climbing, and the organizer bear walks to the Sports room">

- **What now?** It merges your Apple Calendar, tasks and deadlines, and tells you one thing.
- **Who do I ask?** Type what you need; it points you to the right folder and opens Claude Code there.
- **A quick chat** with your organizer, in the app or on Telegram. It proposes changes to your calendar and **touches nothing until you press “Sí”**.

- **Your folders talk to each other.** Claude, from any folder, can run `ursa hoy`, `ursa examen` or `ursa hueco 90` to know what's next, and tell the organizer what it moved.
- **Also new:** a two-minute end-of-day page, English practice in the chat (your mistakes become flashcards), the formulas of each topic with the answers covered, what Claude remembers about you drawn as constellations, how much Claude quota you have left (checking is free), and your Mac's own AI as a backup when it runs out.
- **For studying:** type what you don't get in your own words and it opens the exact section of your notes; drop an exported class WhatsApp chat and only the notices come out, read on your Mac; and a full-screen desk clock while you work on paper.
- **Seven worlds, not seven colours.** Each one draws your day its own way: a trail through a **Forest**, a **Paper** planner, a **City** building at night, a **Newspaper** front page, an airport **Departures** board, a **Console**, or your own photos on a **Film roll** that lends the app its colours.
- **It comes knowing things.** Say whether you study or code, and Claude gets matching skills: set up a term from a photo of your timetable, study without being handed the answer, find a bug methodically, check before you push… They're plain text, and they also work on their own, on any system: `/plugin marketplace add juliangzmarcos/ursa-os`. *(In Spanish.)*

<img src="docs/fotos/mundos.png" width="860" alt="The same screen in the seven worlds">

- **On your iPhone too.** Your day, your week, the chat and your flashcards. It talks to your Mac with no server and no VPN: both leave encrypted envelopes in your own iCloud Drive. For now you build it with Xcode (`app/iphone/instalar.command`).

<img src="docs/fotos/iphone.png" width="860" alt="The iPhone app in four of the worlds">

**Principles:** plain text files, no database and no cloud · looking is free (no tokens spent on the dashboard, alerts, morning summary or news) · nothing changes without your yes · private folders stay private.

## Try it without installing

No Mac? [Take a walk through the app](https://juliangzmarcos.github.io/ursa-os/) in any browser, phones included: real screenshots, in all seven worlds.

Download it and double-click `probar.command`: the real app opens with the data of Ada, an invented student. It doesn't read your calendar or folders and doesn't need Claude. When you close it, nothing is left behind except the app built inside the download.

## Install

You need an Apple silicon Mac with macOS 26 or later, and Claude Code on a paid plan. The installer checks the rest and tells you how to get what's missing. Full Xcode is not required.

```bash
curl -fsSL https://raw.githubusercontent.com/juliangzmarcos/ursa-os/main/instalar.sh | sh
```

It downloads UrsaOS to `~/ursa-os` and opens a page that asks whether to start a new folder or use one you already have, shows you the full list of what it will create, and never changes or deletes your files. The app is built on your Mac, in a few minutes; when it opens, macOS asks whether “python3” may see your calendar: that's UrsaOS. To update, double-click `actualizar.command`. To uninstall: `python3 instalar/instalar.py --quitar`.

Prefer your AI to do it? Paste [INSTALAR-CON-IA.md](INSTALAR-CON-IA.md) into Claude Code or Codex.

## How it's built

Dependency-free Python (the one that ships with macOS) reads, computes and applies changes; the app is SwiftUI, compiled with `swiftc`. **The AI proposes and plain code decides:** Claude only returns text, and every calendar change is validated, needs your yes and can be undone. More than 1,000 automated checks run against an invented user, including some that open the app and click every button. The iPhone and the Mac need no server: they leave each other [AES-256 envelopes](app/fuentes/nucleo/cartero.swift) in your iCloud Drive. And every animation goes through [one component](app/fuentes/piezas/en-marcha.swift) that stops it when nobody is looking, because a covered window used to burn a whole CPU core.

**Built using AI.** I decide what the app does, how it looks and what it must never do, and I use it every day; the AI writes the code. The history starts at 3.1 because earlier commits had my real data in them; from here on, every change is public.

## How is it different?

- [LifeOS (formerly PAI)](https://github.com/danielmiessler/LifeOS) is a much larger system: goals, memory, 20+ skills. UrsaOS only tells you what's next and who to ask.
- [Pixel Agents](https://github.com/pablodelucca/pixel-agents) and [Claude Office](https://github.com/paulrobello/claude-office) show your coding agents at work. Here the rooms are parts of your life, not terminals.
- Motion rearranges your calendar for you. UrsaOS proposes and waits for your yes.

**Who makes it:** I'm Julián González Marcos, a first-year Artificial Intelligence student at UC3M (Madrid). I started UrsaOS in September 2026 to organise my degree and everything around it, and I use it every day. Let's talk on [LinkedIn](https://www.linkedin.com/in/juliangonzalezmarcos).


Ideas and bugs, in any language: [open an issue](../../issues/new/choose). UrsaOS is a personal project, not affiliated with Anthropic.
