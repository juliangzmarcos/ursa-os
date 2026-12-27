# How UrsaOS works

The whole diagram is in [`ursaos.drawio`](ursaos.drawio) (it opens in [draw.io](https://app.diagrams.net)), with its labels still in Spanish. It has five pages: how everything fits together, what happens when you install it, what happens when you ask for a change, how a folder becomes a room, and what to touch to change it.

## The idea

Claude Code works **inside a folder**: it reads its `CLAUDE.md` and knows about what’s there. That’s great for a project and falls short for a life, which has ten folders. UrsaOS adds three things on top:

- **an organizer**, which is just another folder, but knows the others;
- **a panel**, which reads what’s in all of them and works out what’s next;
- **a face**: the app, and the Telegram bot if you want it.

## The pieces

| Piece | What it is | Does it use Claude? |
|---|---|---|
| **Your folders** | Text files: `TASKS.md`, `CAPTURE.md`, the deadlines, a `CLAUDE.md` per area | No |
| **The skills** (`instalar/perfiles/`) | What Claude can do in them: set up the course, prepare an exam, start a project… They’re texts that get copied into your folders when you install, and from then on they’re yours | Only when you use them |
| **The panel** (`panel/`) | A small program the app switches on and off with itself. It reads your files, the Calendar and the Claude Code sessions, and leaves the result in `panel/cache/estado.json`. It only listens on your Mac (`127.0.0.1:8765`) | No |
| **The app** (`app/`) | Reads that file and draws it in the world you choose (`app/fuentes/mundos/`). If the panel stops, it shows the last thing it knew | No |
| **The chat** (`automaticas/bot.py`) | Your organizer, for the short things. It gets your day and the last things you said to each other; it has no tools: it only answers and proposes | Yes, a little per message |
| **The sessions** | When you click a bear, Claude Code opens in that folder, with your sentence written and not sent | Yes, as usual |
| **The news** (`panel/noticias.py`) | Downloads public headlines every 4 hours and scores them by words | No |
| **The morning summary** | The same sums as the panel, sent by Telegram | No |
| **The engine** (`automaticas/motor.py`) | What the app starts when it opens: it keeps the panel and the bot running, and launches each task at its time. ⌘Q switches everything off | No |

## What it does on its own

Each thing has its switch in the app, in Settings → “What it does on its own”. Freshly installed, only the panel is on.

| What | When | Does it use Claude? |
|---|---|---|
| **Telegram** | Always: it answers when you write to it. [How to set it up](telegram.md) | A little per message |
| **Morning summary** | Before you leave home, by Telegram | No |
| **Put tomorrow in order** | At 22:30, so you wake up with the day ready | One message |
| **Email** | At 9:05, 15:30 and 20:00. It reads the Gmail you’ve connected to Claude and only tells you if there’s something that matters | Three messages a day |
| **Check that everything works** | At 9:15. It also warns you three days before Claude Code asks you to log in again | No |

They all **look and prepare**: the Claude that reads your email only has the reading tools, and the ones for sending, deleting or labelling are forbidden one by one (`automaticas/lib.sh`). If the Mac was asleep or the app closed at that time, they’re done when you’re back.

## What happens when you ask for a change

> “move Physics to five”

1. The app (or Telegram) gives it to the chat along with your day: what you have, at what time and in which calendar.
2. Claude answers with a sentence and a **proposal** in a fixed format: move this, to this time.
3. **Ordinary code** (`automaticas/cambios.py`) checks it: that it exists, that it’s in a calendar where you’ve allowed writing, that it isn’t a class or an exam, and whether it clashes with something.
4. You see “Physics: today, 16:00 → today, 17:00” and two buttons.
5. With your “Yes” it’s written in the Calendar, noted in `organizer/updates.md`, and **Undo** appears.

Claude never touches the calendar directly. If it gets it wrong, the worst that happens is that you see an odd proposal and say no.

## What’s next, and who decides

Above the list it says who put it in order. The first of these that exists wins (`panel/momento.py`, `hoy_por_orden`):

1. **You**, at the end of the day last night.
2. **Claude**, if you’ve pressed “Reorder” since. It takes into account the time, what you’ve already done and what’s come up. It uses one short
   message, and “Undo” takes you back to how it was.
3. **Claude, last night**, if “Put tomorrow in order” is on: it leaves it in `estado/borrador-YYYY-MM-DD.json`.
4. **A few rules**, if there’s none of that: exams in three days or less, what’s due up to the day after tomorrow, your tasks for today, reviewing for
   the nearest exam, and the notes you’re behind on. Five things at most, it costs nothing and, if you don’t like it, you change a rule.

Anything new for today, or a study block you move to today, goes in at the end by itself with the label “New” (`panel/nuevo.py`).

When reordering, Claude doesn’t write the list either: it gets each thing with a number and returns the numbers in order (`automaticas/reordenar.py`). So it can’t
make up a task or lose one of yours, and if it mentions a time that wasn’t in your data, that sentence isn’t shown.

## Your folders talk to each other

Claude only sees the folder it’s opened in. To know about the rest it has a command, `ursa`, which reads what the panel has already worked out:

| In the terminal | What for |
|---|---|
| `ursa today` | What’s next and in which order |
| `ursa exam optics` | How long is left, the next block and what you keep missing |
| `ursa gap 90` | The next free slots of an hour and a half |
| `ursa question "when does light cancel out"` | Which section of your notes has it, with the line of the file. With “in optics” at the end, it looks there first |
| `ursa quota` | How much Claude is left and when it renews. Looking is free |
| `ursa report week` | What you’ve done, ready for an email or a meeting |
| `ursa done optics 2` | The ✓ of block 2, in its plan |
| `ursa update "what" "where"` | A line for the organizer, who picks it up later |
| `ursa subject "Art History"` | Its folder, and the app recognizes it. There’s also `ursa area` and `ursa calendar` |

The installer explains it in the `CLAUDE.md` of your folders. Nothing comes out of a private area, not even with the command.

## Studying

Each subject is a folder with text inside: `README.md` (teachers, syllabus and the marks, with their weights and minimums), `study.md` (how you’re doing in each topic), `vocabulary.md` and, when an exam is getting close, `plan-final.md` (the sessions, with their ✓). Claude writes it with its skills or you write it yourself, and the app draws it: the way there, the countdown, the formulas and the flashcards. How a topic sinks in best for you goes in `00-general/how-i-study.md`, and it overrides what the skill says. An exam or a deadline belongs to a subject if it names it or comes from its folder; if it names two, the first one wins.

## Left behind

If there’s a mock exam ready (`exams/YYYY-MM-DD-mock-final/`, with `paper.pdf` and `solutions.pdf`), you do it in the app’s **exam room**: the time the plan says, no breaks, and the solutions closed until you hand it in. `panel/simulacros.py` finds it, and it only looks at the names of the files.

A study session that went by without being done shows up in Today, with no reproach, and at most once a day by Telegram. “Find it a slot” is worked out by `automaticas/recolocar.py`, without using Claude, with these rules:

- only free slots in your calendar, and never after the exam or on the same day;
- before that subject’s next block, because they go in order;
- at most five hours of studying a day, and nothing on days you’ve marked “no study”;
- if it doesn’t fit, it tells you instead of squeezing it in.

What comes out is a proposal like any other: with your “Yes” it’s moved, and it can be undone.

## Searching your notes

`panel/duda.py` splits each note into its sections and looks for the one that has what you wrote. A rare word counts more than one that’s everywhere, and more
if it’s in the heading. First comes the section that’s precisely about that, because of its heading or because it defines it; exercises come later, unless you ask for one.
If you say the subject (“…in optics”), it looks there first. Your `vocabulary.md` tells it other names for each thing, and the Mac’s AI, if there is one, gives the technical name for what you’ve
said some other way. **It doesn’t answer**: it shows the section, with the line highlighted and the solutions covered. If it can’t find it, it says so.

We tried having the Mac’s AI answer with the note in front of it, and it strayed from what was written. That’s why it doesn’t. The one who does explain is your Claude: in your
studies folder, if you ask it a loose question it looks for it first with `ursa question`, and so uses your teacher’s notation. It answers with whatever helps you
most at that moment and, if it’s the kind of thing you forget, tells you what to write down. The `CLAUDE.md` of that folder tells it so.

## The notices in the class WhatsApp

The app opens the exported chat and only reads what’s arrived since last time. A few rules set aside the messages that may contain a notice; the Mac’s AI
says whether it is one and sums it up; and the date, the time and the room **are taken by the rules**, from the message: the AI missed them or made them up. If your calendar
says otherwise, it warns you. “Note it” passes it on to the organizer, marked as unconfirmed.

## The notes from a class
`panel/clases.py` matches your calendar with Voice Memos: a recording belongs to the class it overlaps most. If there are two at once, it asks. One button copies the audio (the original isn’t touched), turns it into text on your Mac and checks how it came out; the photos go to their class by the time you took them. Up to there, not a single token. Then it opens Claude with everything in front of it.

## The iPhone
The panel only listens inside the Mac, and it stays that way. The phone writes to it through your iCloud Drive: it leaves an encrypted letter, the Mac app opens it, reads it to the panel and leaves the answer. The latest is always kept in `estado.sobre`, and that’s why you can see something even if the Mac is asleep.

A letter takes about fifteen seconds to go and come back. That’s why whatever you only look at (the week, the month, the flashcards, the sheets, the test) travels already answered in another envelope, `adelanto.sobre` (`panel/adelanto.py`), and shows up instantly. Ticking and noting things down don’t wait either: if the Mac is closed, it gets them when you open it. Asking Claude something or moving something does need the Mac on. The details, in [Privacy](PRIVACY.md#the-iphone).

## When Claude can’t

With no quota, no internet or no session, `automaticas/claude.py` doesn’t just return an error: it says which one. With that, the app asks the same question to the AI that comes with the Mac (`app/fuentes/nucleo/ia-local.swift`), with these three days and your deadlines. The answer is marked as its own, it can’t propose changes and it doesn’t go into the saved conversation.

A task that finds Claude out of quota doesn’t insist: it notes down when it’s back and the engine runs it again then, if it’s still worth it.

## A single conversation

What you say on your phone and what you say in the session on the Mac is with the same organizer:

- the chat gets the latest from the Mac session;
- the session gets what was said in the chat with your next message, just once, through a Claude Code *hook* (`organizer/.claude/settings.json`).

The long session isn’t reopened with every message, which is what would be expensive.

## How the office is put together

Each room comes from an entry in `areas` in [`ursaos.json`](SETTINGS.md): its folder, its name, its room and its privacy. The installer suggests them by looking at the **names** of your folders: with simple rules (`health` → infirmary, discreet) or, if you like, by asking Claude, which only gets the list of names. Whatever it answers is checked: it can’t make up folders or make one less private than it was.

Who’s typing and who’s asleep comes from the Claude Code sessions on your Mac. For discreet areas you can see there’s someone, but not what you’re talking about. For private ones, nothing.

## So that it doesn’t break

- **Each block on its own.** If the calendar fails, the rest of the panel carries on and that gap says what’s wrong.
- **Whole writes or none.** Files are written on the side and swapped in one go; before touching a plan of yours, a copy is kept.
- **It looks after itself.** The panel and the bot restart when their code or your settings change, and come back if they crash.
- **Tests.** More than 1,400, on the Spanish original this edition is generated from: the panel, the bot and the installer; the app, every time it’s built; and some that open the app and click its buttons with the mouse.
- **Is everything all right?** `python3 instalar/instalar.py --check`.
