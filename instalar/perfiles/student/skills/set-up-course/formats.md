# The study files UrsaOS understands

This is where the countdown, “The road to finals”, the reviews, the flashcards and the exam room come from. They’re ordinary Markdown: what matters is
keeping the table headings. Each subject is a folder:

```
<subject>/
  README.md        teachers, assessment, syllabus and marks
  study.md         the map: how each topic and each exercise type is going
  plan-final.md    the plan for an exam (one per exam)
  notes/           topic-1-….md · topic-2-….md · vocabulary.md · flashcards.md
  material/        slides and handouts, by topic
  exercises/       sheets and solutions
  exams/           past papers, and the mock exams
```

## The map: `study.md`

⬜ not seen yet · 🔴 doesn’t understand it · 🟡 understands it, but can’t do it yet · 🟢 can do it alone (twice in a row without help).

```markdown
# Optics — study map

## 🎯 Next exam: final (Tue 12 Jan)
- **What they ask for:** 2 h, by hand: three problems and ten multiple-choice questions.
- **Plan:** [plan-final.md](plan-final.md)

## How it’s going
- Drawing the rays before writing the formula helps.

## Topic 1 — Waves · 🟡
**Going well:** adding two waves in phase. **Hard:** the phase shift from the path (3 Dec: forgot the refractive index).

| Status | Exercise type | How often | Practise | Log |
|---|---|---|---|---|
| 🟡 | **Double-slit interference** | always comes up, 3 points | sheet 2, 1 to 4 | 3 Dec ❌ · 10 Dec ✅ |
| ⬜ | **Diffraction grating** | 5 out of 8 exams | sheet 3 | |
```

## The dates: `00-general/DEADLINES.md`

One row per thing, in order. The first column is the checkbox: `[ ]` to do, `[x]` done. If the title starts with “Exam”, the countdown appears.
With the name of the subject in it, UrsaOS knows which one it belongs to.

```markdown
| Status | Date | Time | What | Where | Reminder |
|---|---|---|---|---|---|
| [ ] | 2026-11-20 | 23:59 | Optics: assignment 1 | online | the day before |
| [ ] | 2027-01-12 | 16:00 | Exam: Optics final | room 3 | a week before |
```

## The plan for an exam: `plan-<exam>.md`

`**Exam:**` with the date as `YYYY-MM-DD` says whether the plan is still current. In the calendar, the first column is the day and the last one, the ✓.
The numbers in bold are the ones in “The blocks” table: there can be several in one row.

```markdown
# Plan — Optics final

**Exam:** 2027-01-12 · Tue 12 Jan, 16:00 · room 3 · 2 h

## ▶️ Today
**Block 1** · Sat 26 Dec, 11:00 · **Left over from before:** nothing

## Calendar
| Day | Time | Block | Length | ✓ |
|---|---|---|---|---|
| **Sat 26 Dec** | 11:00 | **1** · slits | 1 h 30 | |
| **Mon 28** | — | **2** · gratings · **3** · polarization | 2 h 30 | |
| **Sat 9 Jan** | 10:00 | Mock exam | 2 h | |
| **Tue 12 Jan** | 16:00 | 📝 **Exam** | | |

## The blocks
| # | Block | Type | Length |
|---|---|---|---|
| **1** | Double-slit interference | 🟡 | 1 h 30 |
| **2** | Diffraction grating | ⬜ | 1 h 30 |
| **3** | Polarization | 🟢 | 1 h |

### Block 1
- **By the end you can:** work out where each maximum falls, and why.
- **Theory:** notes, topic 1, § 2 · **Exercises:** sheet 2, 1 to 4 (solution: page 7)

## Mock exam
- 2 h, no notes: [the one that’s ready](exams/2027-01-09-mock-final/README.md)
```

## The mock exam: `exams/YYYY-MM-DD-mock-<exam>/`

`paper.pdf` (or `.md`), `solutions.pdf` (or `.md`) and a `README.md`. 🔒 **Before doing it, nothing inside gets opened or talked about.**

```markdown
# Mock exam for the Optics final
Out of 10 points. No notes and no calculator.
How to split the time: Test 20 · Problem 1 30 · Problem 2 30 · Problem 3 30 · Check 10.
```

## What you need to know: `## On one page`, in every `notes/topic-N-….md`

The app gathers it by topic and covers the answers so you can say them before you see them: the second column of a table and whatever follows something in bold.

```markdown
# Topic 1 — Waves

## On one page

| Formula | What it says |
|---|---|
| Δ = d·sin θ | the path difference between two slits |

- **Coherent**: light that keeps the same phase difference all the time
```

Anything made by hand (a sketch, a formula sheet) goes in `notes/` as a photo or a PDF, with a name that starts with `formulas-` or `sketch-`.

## The flashcards: `notes/flashcards.md`

```markdown
| Question | Answer |
|---|---|
| What happens to the fringes if you move the slits apart? | They get closer together: the spacing goes as 1/d |
```

## The vocabulary: `notes/vocabulary.md`

The words of the subject, or the ones in another language if they study in one.

```markdown
| Term | Meaning |
|---|---|
| diffraction grating | many equal slits, very close together |
```

## The marks, in the subject’s `README.md`

```markdown
## Marks

| Part | Weight | Mark | Minimum |
|---|---|---|---|
| Labs | 20% | 8.5 | |
| Final | 80% | | 4 |
```
