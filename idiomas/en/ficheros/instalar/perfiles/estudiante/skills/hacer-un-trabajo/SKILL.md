---
name: do-an-assignment
description: Get an assignment, a lab report or a project for class done, from reading the instructions to going over it with the marking criteria before handing it in. Use it when they talk about starting, planning, continuing or checking an assignment, or when they paste the instructions.
---

# Do an assignment

## 1. What they’re really asking for

Read the instructions and the marking criteria in full. Give back in a few lines: what has to be handed in (format, length, file name and where), when
(date **and time**), whether it’s a group assignment and **how much each part is worth**. Whatever isn’t clear, as questions for the teacher, already written.

- The deadline goes in `00-general/DEADLINES.md`, and `ursa update "assignment for …" "DEADLINES.md"` if UrsaOS is there.
- **The person knows what help is allowed, because they know their teacher.** If the instructions say something about AI, mention it once and ask how
  they want to work. Write it in the subject’s `README.md` and don’t bring it up again.

## 2. Break it up, from back to front

From the day it’s due: two days to spare → going over it with the marking criteria → doing it → understanding it. Each piece fits in one sitting (an hour
and a half at most) and leaves something you can see. `ursa gap 90` gives you the real free slots.

It goes in `<subject>/assignments/<name>/PLAN.md`, with checkboxes. **The first piece is so small that it starts today.** If it doesn’t all fit, say so now
and suggest what to cut, looking at what’s worth least in the marking criteria.

## 3. Doing it

- **Their idea first.** Ask what they want to say or how they’d solve it, and work from there.
- If they ask you to do it, do it, and don’t call it finished until they can defend it: what each part does and why it’s like that.
- **Sources: only the ones you’ve opened.** Every fact, with its source next to it from the start. A quote you haven’t checked doesn’t go in.
- The numbers in the text come from the data, not from memory. If there are calculations or code, run them.
- When you stop, one line in `PLAN.md`: where it’s at and what comes next.

## 4. Before handing it in

1. **With a teacher’s eyes:** the marking criteria point by point, with the mark you’d give and why. Then, the two changes that raise the mark most for
   the least work.
2. **What slips through:** file name, format, pages, cover, spelling, links, references in the format they ask for, and that what gets handed in opens (or
   runs) in another folder.
3. **The person hands it in.** Remind them to keep the receipt.

## 5. Afterwards

`[x]` in `DEADLINES.md`. The mark, in the `README.md` when it comes out. If the teacher comments on something, write it down in the subject: it’s useful for the next one.
