# Working on this repository

A game engine and a WoW-like PvP game in D, from scratch. **Read [docs/STATUS.md](docs/STATUS.md) first**: where the work stands, what comes
next, and which subjects have not been researched yet.

## Before writing code

1. Read the document that owns the subject: [ARCHITECTURE.md](ARCHITECTURE.md) (modules, data, packets, UI), [GAMEPLAY.md](GAMEPLAY.md) (rules),
   [SERVER.md](SERVER.md), [LOOK.md](LOOK.md). The lists of prohibited patterns in them are binding.
2. Look the subject up in "Research" in STATUS.md. If it says *partly* or *no*, do that research first and write it down in `docs/audit/`.
   Do not fill a gap from memory.
3. If the code needs something the documents forbid or do not describe, change the document first and say so. Never work around it.

## Rules that are easy to break

- Content is data. No spell, class, map or coordinate in engine or `game` code. A new spell is rows; a new *kind* of effect is code, with a handler.
- No special case for one spell, unit, side or class. No rule may assume two units, two sides, or that a unit is a player.
- `game` is deterministic and imports only `core`. No clock, files, network or global random numbers.
- WoW 3.3.5a's numbers and names for now, in `data/baseline`, each spell with its WoW id in a comment. A number of our own is labelled as ours.
- Nothing from earlier engine attempts. Emulators and the client decompilation may be read, never copied or translated.
- Graphics stay neutral (LOOK.md) until the fight is fun. No generated art, no effects.

## Checking

- `source ~/dlang/dmd-2.114.0/activate`, then `tools/check.sh`. It must end with "all checks passed" before anything is called done.
- Every rule gets a test with numbers worked out by hand. Test on the real rows in `data/`, not on invented ones.
- At the end of each piece of work, update STATUS.md in the same change.
