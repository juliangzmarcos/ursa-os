---
name: new-area
description: Set up a new folder for a part of their life (music, a certification, the house, a business), with its instructions and its own room in the UrsaOS office. Use it when they talk about creating an area, a folder or a new agent, or when something doesn’t belong anywhere.
---

# New area

## 1. Is it needed?

`ursa who "…"` says whether someone already looks after it. An area is something they’ll talk about many times. A one-off project goes inside
projects, and a question for one afternoon doesn’t need a folder.

## 2. Four things, with your suggestion

1. **What it’s called** and its emoji.
2. **What it’s for,** in one line. It’s what UrsaOS reads to know who each thing goes to.
3. **Which words they’d use to talk about it** (“watering, tomatoes, seeds”).
4. **Who can see it.** *Normal*. *Discreet*: you can see it’s there, not what’s in it (health, family). *Private*: UrsaOS never looks at it, never
   searches it, and it never shows up on Telegram. If in doubt, suggest the one that shows the least.

## 3. Create it

`ursa area "Garden" "planting, watering and what to do each month" --emoji 🥕 --words "garden, tomato, watering, seeds" --room workshop`

- With `--folder personal/garden` it goes inside another one. With `--discreet` or `--private`, as above.
- Rooms available: library, gym, infirmary, bank, study, garage, living-room, workshop and office.
- It creates the folder with its `CLAUDE.md` and opens a new room in the office. It doesn’t touch anything that already exists.

## 4. So it knows something from day one

A short interview, three or four questions: what they want to achieve, what they’ve already tried, what they can’t stand and where to start. The
answers go in its `CLAUDE.md`, under “Good to know”. Keep it short: if it doesn’t change what you do, leave it out.

If the same thing is going to come up there again and again, offer the `new-skill` skill.
