---
name: prepare-exam
description: Prepare for an exam in good time (what comes up, sharing out the days, a mock exam and plan-<exam>.md) and close it afterwards. Use it when they talk about preparing or planning an exam, or when they tell you how it went.
---

# Prepare for an exam

It’s done once per exam, with days to spare, and leaves a plan that the `study` skill then follows. **No studying happens here.** The formats are in
`00-general/formats.md`: “The road to finals” and the app’s exam room come from that plan.

## 1. What comes up

From most to least reliable: what the teacher has said, past papers (`exams/`), the exercise sheets and the syllabus. Make the table of **exercise types** in
`study.md`: how often each one comes up (“5 out of 8 exams”, “3 points”) and where to practise it.
Then ask how each one is going, numbered and with your suggestion: can they do it, do they understand it but can’t do it yet, or don’t they understand it?

## 2. How much time there really is

`ursa gap 90 <subject>` gives the next free slots in their calendar. Leave out sport and plans with people: they’re not gaps.
- Something in ⬜ or 🔴 takes 2 or 3 hours; in 🟡, one; in 🟢, a quarter of an hour. It always takes longer than it looks.
- **Order:** how often it comes up × how weak it is, and the basics before whatever builds on them.
- **The mock exam, 2 to 4 days before**, so there’s time to fix what goes wrong. **The day before, light.** And one day off in every four.
- **If it doesn’t all fit, say so** and suggest what to drop, numbered. Don’t hide it in an impossible plan.

## 3. The plan

`plan-<exam>.md`, with its calendar, its blocks (a goal you can check, theory and exercises, and where each solution is) and the mock exam. Show it before
calling it done. With their permission, the blocks go in the Calendar too, with the content in the title: “📚 Optics, block 1: slits”. And let UrsaOS know:
`ursa update "plan for the Optics final" "Calendar and plan-final.md"`.

## 4. The mock exam

If there’s a real past paper they haven’t seen, it’s that one, and it isn’t used for practice before. If not, put one together with the format, the length and
the points of the real one, and **check the solutions with code** if there are calculations. The paper and the solutions, in separate files.
🔒 **Until they do it, not a hint of what’s inside**: not in the plan, not in a summary, not out loud.

## 5. When the plan stops working

If they skipped a day or something takes twice as long, redo only what’s left, without any blame. The app can also find a slot for the blocks that fell
behind (“Left behind”), and the person confirms it.

## 6. After the exam

What came up (in `exams/`), what went well and what didn’t, and which type each mistake belongs to: its status goes down in the map. In the plan, at the top,
`> ✅ Exam done on <date>`. The mark, when it comes out, in the `README.md`. If it went badly, what changes for the next one, and that’s it.
