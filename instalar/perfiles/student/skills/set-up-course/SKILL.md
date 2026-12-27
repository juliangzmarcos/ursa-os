---
name: set-up-course
description: Set up the year or the term from a photo of the timetable, the course guides and the exam calendar, or add a single subject. It creates the folders, the assessment, the dates and the timetable for the Calendar. Use it at the start of a term, when they share a timetable or a course guide, or when they talk about adding a subject.
---

# Set up the course

A photo of the timetable, the course guides and the exam calendar are all UrsaOS needs. **Five minutes from the person; the rest is up to you.** The file
formats are in `00-general/formats.md`; if it isn’t there, copy it from `${CLAUDE_SKILL_DIR}/formats.md`.

## 1. What you need

First check whether it’s already in the folder. Ask for what’s missing all at once. A photo, a screenshot, a PDF or dictating it will do:

1. **The timetable.**
2. **The course guide** for each subject, or at least how it’s assessed.
3. **The calendar**: the days classes start and end, the holidays and the exams.

If something is missing, carry on with what you have, and at the end say what’s left to add.

## 2. Show what you’ve understood, in a single message

Before writing anything, two short tables: the **subjects** (how each one is assessed, its minimums and its exam) and the **timetable**. Whatever is hard to
read gets a ❓ and your suggestion. Check for yourself, without being asked:

- that the weights of each subject add up to 100;
- that no two classes are at the same time;
- that the day of the week of each exam matches its date.

A single “does this look right?”, and set it up.

## 3. Setting it up

1. **Each subject:** `ursa subject "Art History"`, always. It creates its folder and adds it to the settings, so it’s recognized in the calendar and in the
   tasks. It doesn’t open or install anything, and it doesn’t overwrite what’s already there.
2. **Its `README.md`:** teachers, syllabus and the **Marks** table, with each part, its weight and its minimum. That’s where “What mark do I need?” comes
   from. The subject’s rules (attendance, late work, what you can use), one line each.
3. **Its map, `study.md`:** the topics, as ⬜. The exercise types come with the classes: don’t make them up.
4. **The dates,** in `00-general/DEADLINES.md`, with their `[ ]` checkbox in front. An exam starts with “Exam”: that’s how the countdown appears.

`ursa` is UrsaOS’s command and it lives outside this folder: run it without looking for it first, and if it asks for permission, that’s normal. If it isn’t
there, carry on without it and create each subject’s folder yourself, with `notes/`, `material/`, `exercises/` and `exams/`.

## 4. The timetable, into the Calendar

If their school gives a link to subscribe to the timetable, use that: it updates itself. If not, write `00-general/timetable.md`:

```markdown
# Timetable

**Classes:** from 2026-09-07 to 2026-12-18
**No classes:** 2026-10-12 · from 2026-12-07 to 2026-12-08

| Day | From | To | What | Room |
|---|---|---|---|---|
| Monday | 09:00 | 10:45 | Art History | 2.1 |
| 2027-01-12 | 16:00 | 18:00 | Exam: Art History | 3.1 |
```

A row with a day of the week repeats until classes end; one with a date happens only once. Then convert it:

`/usr/bin/python3 "${CLAUDE_SKILL_DIR}/timetable.py" 00-general/timetable.md`

It leaves `timetable.ics` next to it, says which day of the week each exam falls on and warns about anything that doesn’t add up. **The person opens it**
with a double click. When the Calendar asks where to put it, they should pick a new calendar and call it **Classes**: if anything goes wrong, delete that
calendar and that’s it. Then, `ursa calendar "Classes" class`.

## 5. Finishing

- Say in three lines what’s set up, what’s left to add and which date comes first.
- If there’s half an hour left, offer to start with one subject: what to do in the first week.
- If they don’t know how to go about studying each thing, there’s the `study` skill; for the notes, `class-notes`.

**A single subject** is the same thing, just with that one. **A new term**, too: the previous one stays where it is.
