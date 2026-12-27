---
name: before-you-push
description: Go over the changes before committing or pushing them (keys and personal data, leftovers, tests, and a message people can understand). Use it when they talk about committing, pushing, opening a pull request, publishing a repository or “check it first”.
---

# Before you push

In order. If anything in the first point goes wrong, stop there.

## 1. What must not get out

Look at what is really going in: `git status`, `git diff` and **the new files** too.

- Keys, tokens, passwords, `.env`, certificates.
- People’s data: emails, phone numbers, names, paths with their username (`/Users/…`), screenshots with something personal in them.
- Huge files, or files that generate themselves.

**If the repository is going public, look at the history too** (`git log -p`): what was deleted in one commit is still in the one before. A key
that has already been pushed isn’t fixed by deleting it: it has to be replaced with a new one.

## 2. What’s not needed

Debug messages, commented-out code, a stray test file, changes that have nothing to do with this. Anything about something else, in its own commit.

## 3. That it works

Run the tests and start it. Say **what you’ve checked and what you haven’t**. If something fails and it was already failing before, say that too.

## 4. Read it as if someone else had written it

What breaks it? Empty, repeated, huge, with accents, offline, twice at once, at midnight. Report what you find from most to least serious, with the
file, the line and a concrete case. No opinions on style unless they ask.

## 5. The message

One idea per commit. The first line says **what changes for whoever uses it**; below, the reason if it isn’t obvious. “Various fixes” helps
nobody in six months’ time.

## 6. Pushing it, once they say yes

Show the summary first: which files, to which branch and to which repository. Publishing, opening the pull request or pushing to `main` **is
confirmed by the person**. Never `--force` on a branch someone else uses.
