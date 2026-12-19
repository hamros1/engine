# Working on this repository

Our PvP game in D. **From Step 4b, [docs/DESIGN.md](docs/DESIGN.md) comes first.** WoW 3.3.5a remains the reference for the baseline and its tools.
**Read [docs/STATUS.md](docs/STATUS.md) first**: where the work stands, what comes
next, and which subjects have not been researched yet. Then read "Continue here" in [docs/ROADMAP.md](docs/ROADMAP.md): the next task, and how work is reviewed.
`AGENTS.md` and `CLAUDE.md` are the same text for different agents. Change both.

## Before writing code

1. Read the document that owns the subject: [ARCHITECTURE.md](ARCHITECTURE.md) (modules, data, packets, UI), [GAMEPLAY.md](GAMEPLAY.md) (rules),
   [SERVER.md](SERVER.md), [LOOK.md](LOOK.md). The lists of prohibited patterns in them are binding.
2. Look the subject up in "Research" in STATUS.md. If it says *partly* or *no*, do that research first and write it down in `docs/audit/`.
   Do not fill a gap from memory.
   For behaviour taken from WoW, also read the client's own function before writing ours, not only the audit. A number that is not from there says "ours" beside it.
   For WoW server behaviour, read how the emulators do it first, check it against WoW's own data, and note where they disagree. WoW's data wins: emulators can
   share the same mistakes.
3. If the code needs something the documents forbid or do not describe, change the document first and say so. Never work around it.

## Rules that are easy to break

- Content is data. No spell, class, map or coordinate in engine or `game` code. A new spell is rows; a new *kind* of effect is code, with a handler.
- No special case for one spell, unit, side or class. No rule may assume two units, two sides, or that a unit is a player.
- `game` is deterministic and imports only `core`. No clock, files, network or global random numbers.
- Keep WoW 3.3.5a's numbers and names in `data/baseline`, each spell with its WoW id in a comment. Our heroes and maps live separately in data/trial. Label our numbers as ours. Credit every asset in assets/CREDITS.md.
- Nothing from earlier engine attempts. Emulators and the client decompilation may be read, never copied or translated.
- WoW's models, animations, maps, interface and sounds may stand in until we have our own. They are read from the developer's own 3.3.5a client,
  **never committed, packed or distributed**, and every one must be replaceable through a table. No generated art.

## Checking

- `source ~/dlang/dmd-2.114.0/activate`, then `tools/check.sh`. It must end with "all checks passed" before anything is called done.
- Every rule gets a test with numbers worked out by hand. Test on the real rows in `data/`, not on invented ones.
- At the end of each piece of work, update STATUS.md in the same change.
