---
name: new-skill
description: Turn something they repeat (a way of doing things, a format, a few steps) into a skill, so it never has to be explained again. Use it when they say “I always have to explain this”, “do it like last time” or “remember this”, or when they ask to create or change a skill.
---

# New skill

A skill is a sheet of instructions that Claude opens by itself when it’s needed. It’s worth it once something has been explained twice.

## 1. Take the recipe from what has already happened

Better from this conversation than from nothing: what they asked for, **what they corrected** and how it looked when it came out right. The
corrections are the most valuable part. Show it to them in five lines and let them say if something is missing.

## 2. Where it goes

- In `.claude/skills/<name>/SKILL.md`, in the folder where it’s used.
- If it’s useful in all their projects, in `~/.claude/skills/<name>/SKILL.md`. A project with its own git doesn’t see the ones in the folder above.

## 3. How to write it

```markdown
---
name: meeting-notes
description: Write up the notes from a meeting, with what was decided and who does what. Use it when they ask for minutes or paste notes from a meeting.
---

# Notes from a meeting
…the steps, in order; what must never be done; and an example of what a good one looks like.
```

- **The `description` decides whether it kicks in.** It’s all Claude sees until it opens the skill: what it does and when, in the words the person would use.
- Under sixty lines. Give the reason behind every odd rule: that way it also gets the unwritten cases right.
- Anything that changes every time (dates, names, marks) doesn’t go here: it goes in a file, and the skill says which one.
- If one part is always the same calculation, a small program next to it beats doing it in your head.

## 4. Try it

In a new conversation, in that folder and with a normal sentence, without naming it. Did it kick in? Did it do the right thing? If not, it’s
almost always the `description`. And from then on, when something doesn’t come out the way they want, **change the skill**, not just the answer.
