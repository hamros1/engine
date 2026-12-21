# Working on this repository

A rebuilt WoW 3.3.5a client and server in D, our own code from scratch, as the foundation of our own PvP game. When a question about rules has no other
answer, **the answer is what WoW does** (the user, 18 and 19 December 2026).
**The characters are our own, not WoW's.** [docs/DESIGN.md](docs/DESIGN.md) says which classes, specs, abilities and talents the user has agreed to. Build those and no others:
it is no permission to invent more. WoW's Rogue and Mage stay for testing the rules and are not developed further.
**Read [docs/STATUS.md](docs/STATUS.md) first**: where the work stands, what comes
next, and which subjects have not been researched yet. Then read "Continue here" in [docs/ROADMAP.md](docs/ROADMAP.md): the next batch, and how work is reviewed.
`AGENTS.md` and `CLAUDE.md` are the same text for different agents. Change both.

## What you may not decide

The user decides these. If a task needs one that is not written down as decided, **stop and ask**. Do not choose something for now, however small.

- A class, spec, ability, talent, map, mode or name that DESIGN.md does not list as agreed. "Provisional" and "trial" are no exception.
- **Numbers are different** (21 December 2026): when the user has agreed to what an ability does, choose its first numbers yourself, write "ours, not tested" beside them and list them when it is ready to play. Never change a number that the user has chosen.
- An option on a command line, a setting, a second way of starting or loading, or a copy of a table. There is one path for every mode, and what differs is in rows.
- A line in `tools/approved.txt`, a change to `tools`, or to this file. Never make a check pass by changing the check.
- What "Decided" in DESIGN.md says. Merging and pushing.

Work goes in **small batches**, each with one thing that can be felt in play. First send a short page and wait for the answer: what WoW does and where you read it, what changes, and **every new name, key, option,
table and exception**. Then build it, and the user plays as soon as it works. The full review comes before the merge. See "How a batch is done" in [docs/ROADMAP.md](docs/ROADMAP.md). One builder at a time.

## Before writing code

1. Read the document that owns the subject: [ARCHITECTURE.md](ARCHITECTURE.md) (modules, data, packets, UI), [GAMEPLAY.md](GAMEPLAY.md) (rules),
   [SERVER.md](SERVER.md), [LOOK.md](LOOK.md). The lists of prohibited patterns in them are binding.
2. Look the subject up in "Research" in STATUS.md. If it says *partly* or *no*, do that research first and write it down in `docs/audit/`, briefly. No new paper unless a rule needs one: an idea is a line in `docs/IDEAS.md`.
   Do not fill a gap from memory.
   For behaviour taken from WoW, also read the client's own function before writing ours, not only the audit. A number that is not from there says "ours" beside it.
   For WoW server behaviour, read how the emulators do it first, check it against WoW's own data, and note where they disagree. WoW's data wins: emulators can
   share the same mistakes.
3. If the code needs something the documents forbid or do not describe, change the document first and say so. Never work around it.

## Rules that are easy to break

- Content is data. No spell, class, map or coordinate in engine or `game` code. A new spell is rows; a new *kind* of effect is code, with a handler.
- No special case for one spell, unit, side or class. No rule may assume two units, two sides, or that a unit is a player.
- `game` is deterministic and imports only `core`. No clock, files, network or global random numbers.
- WoW 3.3.5a's numbers and names, in `data/baseline`, each spell with its WoW id in a comment. A number of our own is labelled as ours.
- `data/content_sets.txt` says which folders belong together. Only `assets/content.d` knows folders of `data`, and no code asks which set it is. A set's own file holds only what
  differs from the shared table. Every asset that is not WoW's is credited in `assets/CREDITS.md`.
- Nothing from earlier engine attempts. Emulators and the client decompilation may be read, never copied or translated.
- WoW's models, animations, maps, interface and sounds may stand in until we have our own. They are read from the developer's own 3.3.5a client,
  **never committed, packed or distributed**, and every one must be replaceable through a table. No AI-generated art without the user's approval.

## Checking

- While building: `source ~/dlang/dmd-2.114.0/activate`, then `dub --skip-registry=all test` in the modules you changed.
- Before anything is called done or merged: `tools/check.sh`, about half a minute. It must end with "all checks passed". Then one review by a session that has not seen the work.
- Compare with old recordings only when shared movement, messages or animation code has changed.
- Our own classes are only in the set `free`, and are tested there. `wow` keeps WoW's Rogue and Mage for testing the rules.
- `tools/checkdeps` also refuses folders of `data` in code, options and content that the user has not approved, and files that grow past 500 lines.
- Every rule gets a test with numbers worked out by hand. Test on the real rows in `data/`, not on invented ones.
- **Each ability has one strict test of its numbers.** Every other test reads speeds, costs, times and amounts from the rows, so that changing a number breaks one test and not twenty.
- At the end of each batch, update STATUS.md and ROADMAP.md in the same change. Each stays at about two pages: replace what is old, do not add a diary.
