---
name: find-the-bug
description: Find out why something fails and fix the cause, with a method (see it fail, narrow it down, one idea at a time and a test that watches over it). Use it when something throws an error, does nothing, is slow, only fails sometimes or “used to work”.
---

# Find the bug

**Nothing gets changed until the cause is known.** A blind fix hides the bug and usually brings another one.

## 1. See it fail

- The whole error, from the first line. It almost always says the file and the line, and almost nobody reads it.
- The exact command or steps that trigger it, and how many times out of ten.
- **If you can’t reproduce it, don’t fix it yet.** Look for what changes when it fails: the data, the time, the order, the machine, the version.

## 2. Narrow it down

Split it in half: does the data arrive in good shape up to here? And again, in the bad half. If it used to work, `git bisect` does exactly that with
the commits. Keep the smallest case that still fails: very often, making it small is enough to see it.

## 3. One idea, one check

Say it before you do it: “I think it’s **this**, because I’ve seen **that**. If so, when I do **this other thing** we’ll get **such a result**”.

- It didn’t happen? The idea is out. **Undo whatever you touched** before trying another one, or you won’t know what did what.
- Three ideas out in a row: stop. Say what you’ve ruled out and with what evidence, and look at what you were taking for granted.

## 4. Fix the cause

The fix goes where the bug is born, not where it shows. No `try` that keeps it quiet, no wait “just in case”, no number that adjusts the result. Then
use `grep` to see whether the same thing happens somewhere else.

## 5. So it doesn’t come back

A test that **fails without the fix and passes with it**. Check it for real both ways and show both outputs.

## 6. Tell the story

Three lines: what was happening, why, and what watches over it now. If it was a trap they could fall into again, one line in the project’s
`CLAUDE.md`. And if you never got to the cause, say exactly that: “I avoided it, I didn’t understand it” is information too.
