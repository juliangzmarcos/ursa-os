---
name: new-project
description: Start a coding project the right way from day one, or put an existing one in order (what it does, the folder, git, the README, a CLAUDE.md, a test and the first thing worth showing). Use it when they talk about starting, creating, setting up or tidying a project, an app, a script or a website.
---

# New project

## 1. Five questions, in a single message

Numbered and with the answer you suggest, so that “yes to everything” is enough:

1. **What it does**, in one sentence that someone who doesn’t code would understand.
2. **Who it’s for**, and how you’ll be able to tell it works.
3. **The smallest version that’s already useful.** The one that takes a couple of afternoons. Everything else goes to “Someday”.
4. **With what.** What they already know, plus one new thing at most. Say what they gain and what they lose with your suggestion.
5. **Whether it will be public.** It changes what can go into git from the very first commit.

## 2. Setting it up

1. The folder, in lowercase and with hyphens, where their projects live. Never on the Desktop, in Documents or in a folder that syncs: git and synced
   folders don’t get along.
2. `git init` and a `.gitignore` for its language **before** there’s any key. Keys go in `.env`; in `.env.example`, only the names.
3. **`README.md`:** the first sentence is what it does (UrsaOS shows it in Projects). Below, how to get it running with a single command.
4. **`CLAUDE.md`,** short: how to start it, how to test it, what not to touch and what’s already decided, with the reason.
5. **A test,** even if it only checks that it starts, and the command that runs them all.
6. **Start it and show it working.** Then, the first commit.

No empty folders “just in case”, and no three style tools for two hundred lines.

## 3. `PLAN.md`: where to pick it up

- **Now:** one single thing that can be finished in one sitting.
- **Next:** three at most.
- **Someday:** everything else. The ideas that come up halfway go here, so nobody loses the thread.

Every time they stop, “Now” is written for whoever comes back in two weeks, which will be the same person not remembering a thing.

## 4. If it already exists

Look before you touch: start it, run its tests and read the git history. Say what’s there, what’s missing from the list above and **in what order
you’d add it**. One change at a time, each in its own commit, and without rewriting what works.
