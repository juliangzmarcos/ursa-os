<div align="center">

# 🐻 UrsaOS

**Your day, your folders and Claude Code, in one Mac app.**

Every folder of your life is a room in an office, and in each one there’s a bear who looks after it.

[**See it in your browser**](https://juliangzmarcos.github.io/ursa-os/en/) · [Install](#install) · [How it’s built](#how-its-built) · [Privacy](docs/PRIVACY.md) · [Ideas and bugs](../../issues/new/choose) · [Español](https://github.com/juliangzmarcos/ursa-os)

[![Tests](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml/badge.svg)](https://github.com/juliangzmarcos/ursa-os/actions/workflows/pruebas.yml)

<img src="docs/fotos/oficina.gif" width="860" alt="The UrsaOS office at work: someone types “my elbow hurts from climbing” and the organizer bear walks all the way to the Sport room">

<sub>You type what you need and the organizer goes to whoever looks after it. The data is Ada’s, a made-up person.</sub>

</div>

## What it is

If you use [Claude Code](https://claude.com/claude-code) for more than programming, you end up with a lot of folders: studies, work, health, money, each project. UrsaOS sits **on top of all of them** and answers three questions:

- **What now?** It brings together your calendar, your tasks and your deadlines, and tells you one thing.
- **Who do I ask?** You type what you need and it tells you which bear looks after it. One click, and Claude opens in that folder.
- **What’s been going on?** Who’s working, who’s waiting for an answer from you and what you’ve done today.

And for the quick things there’s a chat (in the app and, if you like, on Telegram) that talks to your **organizer**: “move Physics to five”, “remind me to call tomorrow at ten”. It shows you the change and **touches nothing until you press “Yes”**.

<table>
<tr>
<td width="50%"><img src="docs/fotos/hoy.png" alt="The Today screen, with what’s next and the day in order"></td>
<td width="50%"><img src="docs/fotos/chat.png" alt="The chat with the organizer, with a proposed change and its buttons"></td>
</tr>
<tr><td align="center"><b>Today</b>: one thing at a time</td><td align="center"><b>Claude</b>: it proposes, and you say yes</td></tr>
</table>

### Seven worlds, not seven colours

Each one draws your day in its own way, with its own type, buttons and front page: a trail through the **Forest**, your planner on **Paper**, a building at night in the **City**, the front page of a **Newspaper**, a flight board in **Departures**, a terminal in **Console** and your own photos in **Film**, which takes its colours from the one you choose. The widgets match.

<img src="docs/fotos/mundos.png" width="860" alt="The same Today screen in the seven worlds: Forest, Paper, City, Newspaper, Console, Departures and Film">

<table>
<tr>
<td width="50%"><img src="docs/fotos/mesa.png" alt="Desk mode in Departures: an airport clock, with what’s on now and what’s coming"></td>
<td width="50%"><img src="docs/fotos/duda.png" alt="Searching your notes, in Newspaper: the question in plain words and the section that has it, with the line highlighted"></td>
</tr>
<tr><td align="center"><b>Desk mode</b>: the Mac as a clock while you study on paper</td><td align="center"><b>What don’t you get?</b>: say it in your own words and it takes you to the right note</td></tr>
</table>

<img src="docs/fotos/widgets.png" width="860" alt="The widgets: your day, the exam countdown and the week’s studying, for the desktop and the Lock Screen">

### And on your iPhone

Your day, your week, the chat with your organizer, the way to your exams and your reviews, in your pocket. **It talks to your Mac with no servers and no VPN**: they leave each other encrypted envelopes in your iCloud Drive, and the key goes from one to the other with a code on the screen. [How it works](docs/HOW-IT-WORKS.md#the-iphone).

<img src="docs/fotos/iphone.png" width="860" alt="The iPhone app in four worlds: Today in Forest, at sunset; next week in Paper; the way to the finals in Film, and the Departures board">

## Who it’s for

When you install it you say what you want it for, and Claude turns up already knowing what’s needed. They’re **skills**: instructions in plain text that it follows when they apply and that you can change however you like.

| 📚 If you study | 🛠️ If you code |
|---|---|
| **Set up the course**: from a photo of your timetable and the course guides come the subjects, the marks, the exams and the timetable in your Calendar | **New project**: folder, git, README and the smallest version that’s already useful |
| **Class notes**, with their material and what you wrote down | **Find the bug**, methodically, and a test so it doesn’t come back |
| **Study**: short stretches, exercises and no re-reading. It won’t hand you the answer straight away | **Before you push**: forgotten keys, leftovers, tests and a message people can understand |
| **Prepare an exam**: what comes up, how to split the days and a timed mock | **Understand the code**, including code an AI wrote, until you can explain it |
| **Do an assignment**, from reading the brief to checking it against the rubric | **Present the project**: README, portfolio and CV, without making anything up |

And for everyone: **Organize**, **End of the day**, **New area** and **New skill**.

<details>
<summary><b>Only want the skills?</b> They work without the app, and on Windows and Linux too.</summary>

```
/plugin marketplace add juliangzmarcos/ursa-os#en
/plugin install student@ursaos
/plugin install developer@ursaos
```

You type it inside Claude Code.
</details>

## What it’s based on

1. **Your folders are in charge.** There’s no database and no cloud. What you see comes from text files you can open, and from Apple’s Calendar and Reminders.
2. **Looking is free.** The panel, the office, the alerts, the morning summary and the news are worked out on your Mac, without using any Claude. You only use it when you talk to it, and at night if you switch its tasks on.
3. **Nothing changes without your “Yes”.** Claude proposes; what writes in your calendar is ordinary code, which checks the proposal and can be undone.
4. **Private things stay in.** A folder marked as private isn’t looked at, doesn’t show up in the search, and never reaches Telegram.
5. **Helping without nagging.** Few alerts, and no tally of what you didn’t do.

## Try it without installing anything

**No Mac, or you’d rather not download anything?** [Take a walk through the app](https://juliangzmarcos.github.io/ursa-os/en/) in your browser, on Windows or on your phone too: they’re real screenshots, in all seven worlds.

**On a Mac**, download it (`git clone --branch en https://github.com/juliangzmarcos/ursa-os.git ~/ursa-os`) and double-click `try-it.command`. The real app opens with the data of **Ada**, a made-up student: click around the office, drag something in Week, press “Find it a slot” for what she left behind. It doesn’t read your calendar or your folders and it doesn’t need Claude. When you close it nothing is left, only the app already built inside the download folder.

## Install

**You need** a Mac with Apple silicon and macOS 26 or later, and [Claude Code](https://claude.com/claude-code) on a paid plan (Pro or above: the free one doesn’t include it). The installer checks the rest, and if something’s missing it tells you how to get it. You don’t need Xcode or a developer account.

### With one line (5 minutes)

In Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/juliangzmarcos/ursa-os/en/install.sh | sh
```

It downloads UrsaOS to `~/ursa-os` and opens a page in your browser that asks who you are, what you want it for, whether you’re **starting a new folder or using one you already have**, and which rooms you want in the office. Before touching anything you see the list of what will be created. **It never changes or deletes a file of yours.** The app is built on your Mac, in a few minutes; when it opens, macOS will ask whether “python3” may see your calendar: that’s UrsaOS.

<img src="docs/fotos/instalar.png" width="860" alt="The installer: a bear walks along a trail towards home while you choose what you want it for and your office gets built, floor by floor">

Want to see what that line does first? It’s [short](install.sh). Or download it yourself with `git clone --branch en` and double-click `install.command`: it’s the same thing. Better that way than with “Download ZIP”, because macOS blocks programs that arrive in a ZIP, and without git it can’t be updated.

### Let your AI install it

Paste the text of [INSTALL-WITH-AI.md](INSTALL-WITH-AI.md) into Claude Code or Codex. It will ask you the same questions and show you the same list.

### On the iPhone

Connect it with the cable and double-click `app/iphone/install.command`. This one does need Xcode (free, on the App Store) and your Apple account; with a free one you have to renew it every 7 days, with the same double click. Then, on the Mac, Settings → iPhone gives you the code to link them.

### Update it

In the app, Help menu → “Update UrsaOS…”, or double-click `update.command`. It brings what’s new and builds the app again if it has changed; if you have it open, it tells you, and one button reopens it. Your settings and your folders aren’t touched.

### Remove it

```bash
python3 instalar/instalar.py --uninstall
```

It stops everything and the app goes to the Trash. To switch it off just for a while, ⌘Q. Your folders stay as they are.

## What’s inside

| | |
|---|---|
| 🏢 **The office** | A building cut in half, with a room for each folder. The bears type, take the lift, raise a paw if they have something to ask you, even halfway through something else, or sleep. |
| ☀️ **Today** | What’s on now, the day in order, the weather and what’s due. With widgets, and an alert before each thing. |
| 💬 **Claude** | A single conversation with your organizer, in the app and on Telegram. By voice too. |
| 🌙 **End of the day** | Two minutes at night: what you’ve done, and tomorrow already prepared. It uses nothing, and it doesn’t count what you didn’t do. |
| ✨ **What Claude knows about you** | What it remembers about each folder and what it can do there, drawn as constellations. |
| 🪫 **How much Claude you have left** | In the top bar, and what time it renews. Looking is free. And if it runs out, or you’re offline, the AI built into your Mac answers (if it has Apple Intelligence): it knows less, and it tells you so. |
| 🔁 **Left behind** | Couldn’t manage a study session? It finds it a slot before the exam, without filling up your days, and you say yes. |
| ⌨️ **The `ursa` command** | For the Claude of any folder, or for you in the terminal: `ursa today`, `ursa exam optics`, `ursa gap 90`. That’s how your folders know what’s next and tell each other things. |
| 🎓 **Studies** | The exam countdown, the way to each one, “what mark do I need?” and flashcards that come back sooner the closer the exam is. If you don’t study, it isn’t there. |
| 📐 **What you need to know** | The formulas and the steps of each topic, taken from your notes’ summary. The answers are covered so you can say them before looking. |
| 🔎 **What don’t you get?** | You write your question in your own words and it takes you to the section of your notes that has it. It only searches: it doesn’t make up an answer. |
| 📣 **The class WhatsApp** | You drop in the chat WhatsApp exports and only the notices come out: rooms, dates and assignments. Your Mac’s own AI reads it, and the messages are neither sent nor saved. |
| 🕰️ **Desk mode** | The Mac full screen while you study or work on paper: the time, what’s left and what’s next. ⇧⌘M |
| 📋 **What you’ve done** | A report of today, yesterday or the week, ready to paste into an email or a meeting. And on Sundays, how the week went. |
| 🕶️ **Private mode** | For showing your screen in class or in a meeting: it hides the personal things and leaves the rest. ⇧⌘D |
| 📰 **The news bear** | Public headlines chosen by your topics, with the reason. No AI: it uses nothing. |
| 🛠️ **Projects** | How each git folder is doing and where you left off. |
| 📮 **The suggestion box** | Help → “Send an idea or a bug…”: it gets the note ready for you to send it here. |

## How is it different?

There are very good projects near this one. I looked at them in December 2026, and depending on what you’re after another one may suit you better:

| If you want… | Look at | UrsaOS, on the other hand |
|---|---|---|
| A whole system for your life with AI: goals, memory, more than twenty skills | [LifeOS (formerly PAI)](https://github.com/danielmiessler/LifeOS) | Is smaller: it tells you what’s next and who to ask. What Claude knows about each subject is up to you, in your folder |
| A Markdown notebook with a daily and weekly review | [lifeos-template](https://github.com/seandavi/lifeos-template) | Has an app, a calendar and alerts. It doesn’t impose a way of taking notes |
| An assistant that reads your email and your messages | [LifeOS by nbramia](https://github.com/nbramia/LifeOS) | Doesn’t read them for you. It looks at your calendar, your tasks and your files; a chat, only if you drop it in |
| Watching your coding agents in an office | [Pixel Agents](https://github.com/pablodelucca/pixel-agents), [Claude Office](https://github.com/paulrobello/claude-office) | Its rooms are parts of your life, not terminals. For keeping an eye on many agents at once, the others are better |
| A calendar that rearranges itself | Motion | Proposes and waits for your “Yes”. It’s free and keeps nothing on a server |

What others have and UrsaOS doesn’t: Windows and Linux, teams, a phone app that works with the Mac switched off, and a big community behind it.

## How it’s built

- **Python with no dependencies** for whatever reads, works things out and makes changes: the one that comes with the Mac, and nothing to install. **SwiftUI** for the app, compiled without an Xcode project.
- **The AI proposes and the code decides.** Claude answers with text; a calendar change is checked and written by ordinary code, and can be undone. When it reorders your day, it only returns the numbers of your tasks: [it can’t make one up](automaticas/reordenar.py).
- **More than 1,000 automated checks**, with a made-up person. Some of them open the app and click every button, and others check that the colours of the seven worlds can be read and told apart with colour blindness.
- **The Mac and the iPhone write to each other.** No server in between: each one leaves encrypted envelopes (AES-256) in your iCloud Drive that only the other can open. [Here’s how](app/fuentes/nucleo/cartero.swift).
- **What nobody sees costs nothing.** An animated bear with its window covered was eating a whole processor core. Now everything that moves goes through [a single piece](app/fuentes/piezas/en-marcha.swift), which stops it when you aren’t looking.
- **Made for you to change.** A new world, profile, room or chat command is a folder or a line: [I want to change…](docs/CHANGING-THINGS.md)
- **Built using AI.** I decide what it does, how it looks and what it must never do, and I use it every day; the AI writes the code.

The whole tour, with the diagram: [How it works](docs/HOW-IT-WORKS.md).

**About this edition.** UrsaOS is written in Spanish, and so are the comments in the code and the names of its files. This branch is generated from it with [a small translator and a catalogue](https://github.com/juliangzmarcos/ursa-os/tree/main/idiomas) that only touches what a person reads, so both editions always do the same. The tests run on the original.

## Where it stands

It started as one person’s tool and has been opened up so more people can use it. It works every day on one Mac; on yours, something I haven’t seen may come up. If it does, [tell me](../../issues/new/choose). It needs a Mac; the iPhone app goes with it. What’s coming (Windows, getting the iPhone app without Xcode): [roadmap](docs/ROADMAP.md).

The history starts at 3.1: before that I worked with my real data inside, and that isn’t published. From here on, you can see every change.

Want to lend a hand? Start with [CONTRIBUTING.md](CONTRIBUTING.md).

## Who makes it

I’m **Julián González Marcos** and I’m in the first year of the Artificial Intelligence degree at UC3M (Madrid). I started UrsaOS in September 2026 to organize my degree and everything else, and I use it every day. If you’re interested, let’s talk on [LinkedIn](https://www.linkedin.com/in/juliangonzalezmarcos).


---

UrsaOS is a personal project and isn’t made by Anthropic. Claude and Claude Code are theirs.
